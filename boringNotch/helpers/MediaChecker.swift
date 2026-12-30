//
//  MediaChecker.swift
//  boringNotch
//
//  Created by Alexander on 2025-07-26.
//

import Foundation

final class MediaChecker: Sendable {

    enum MediaCheckerError: Error {
        case missingResources
        case processExecutionFailed
        case timeout
    }

    private static let unavailableStatus: Int32 = 1
    private static let registrationTime: Duration = .seconds(1)

    func checkDeprecationStatus() async throws -> Bool {
        try await Task.detached(priority: .userInitiated) {
            guard let scriptURL = Bundle.main.url(forResource: "mediaremote-adapter", withExtension: "pl"),
                  let testClientURL = Bundle.main.url(forResource: "MediaRemoteAdapterTestClient", withExtension: nil),
                  let frameworkPath = Bundle.main.privateFrameworksPath?.appending("/MediaRemoteAdapter.framework")
            else {
                throw MediaCheckerError.missingResources
            }

            let arguments = [scriptURL.path, frameworkPath, testClientURL.path, "test"]
            guard try await Self.status(of: arguments) == Self.unavailableStatus else { return false }

            let player = Process()
            let playerInput = Pipe()
            player.executableURL = testClientURL
            player.standardInput = playerInput
            player.standardOutput = FileHandle.nullDevice
            do {
                try player.run()
            } catch {
                throw MediaCheckerError.processExecutionFailed
            }
            defer {
                player.terminate()
                try? playerInput.fileHandleForWriting.close()
            }
            try await Task.sleep(for: Self.registrationTime)
            return try await Self.status(of: arguments) == Self.unavailableStatus
        }.value
    }

    private static func status(of arguments: [String]) async throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = arguments

        do {
            try process.run()
        } catch {
            throw MediaCheckerError.processExecutionFailed
        }

        return try await withThrowingTaskGroup(of: Int32?.self) { group in
            group.addTask {
                process.waitUntilExit()
                return process.terminationStatus
            }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                if process.isRunning {
                    process.terminate()
                }
                return nil
            }
            defer { group.cancelAll() }
            guard let status = try await group.next() ?? nil else { throw MediaCheckerError.timeout }
            return status
        }
    }
}
