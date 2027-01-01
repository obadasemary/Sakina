import Foundation
import os
import Testing
@testable import ReopenKit

@Suite("Installing the helper")
struct HelperInstallerTests {
    private struct Mac {
        var state = HelperRegistration.State.absent
        var running: String?
        var registrations = 0
        var removals = 0
    }

    private static let app = URL(filePath: "/Applications/Example.app")
    private static let copy = URL(filePath: "/Downloads/Example.app")
    private static let identity = HelperHello.identity(build: "301", app: app)

    private let center = NotificationCenter()
    private let mac = OSAllocatedUnfairLock(initialState: Mac())
    private var hello: HelperHello { HelperHello(appIdentifier: "app", center: center) }

    private func installer(
        registering: @escaping @Sendable (inout Mac) throws -> Void = { $0.running = Self.identity; $0.state = .enabled }
    ) -> HelperInstaller {
        HelperInstaller(
            service: HelperService(
                state: { [mac] in mac.withLock(\.state) },
                register: { [mac, hello] in
                    let running = try mac.withLock { mac in
                        mac.registrations += 1
                        try registering(&mac)
                        return mac.running
                    }
                    if let running { hello.send(running) }
                },
                unregister: { [mac] in
                    mac.withLock { $0.state = .absent; $0.running = nil; $0.removals += 1 }
                }
            ),
            hello: hello, identity: Self.identity, patience: .milliseconds(100), pause: .milliseconds(1)
        )
    }

    private func answering() -> any NSObjectProtocol {
        hello.onQuestion { [mac, hello] in
            if let running = mac.withLock(\.running) { hello.send(running) }
        }
    }

    private func already(_ state: HelperRegistration.State, running: String?) {
        mac.withLock { $0.state = state; $0.running = running }
    }

    @Test func turningTheSettingOnStartsTheHelper() async throws {
        #expect(try await installer().update(isOn: true) == .running)
        #expect(mac.withLock(\.registrations) == 1)
    }

    @Test func aHelperOfThisBuildThatAnswersIsLeftAlone() async throws {
        already(.enabled, running: Self.identity)
        let answers = answering()
        defer { center.removeObserver(answers) }
        #expect(try await installer().update(isOn: true) == .running)
        #expect(mac.withLock(\.registrations) == 0)
    }

    @Test(arguments: [
        nil, HelperHello.identity(build: "300", app: app), HelperHello.identity(build: "301", app: copy)
    ])
    func aHelperThatIsSilentOldOrForAnotherCopyIsRegisteredAgain(running: String?) async throws {
        already(.enabled, running: running)
        let answers = answering()
        defer { center.removeObserver(answers) }
        #expect(try await installer().update(isOn: true) == .running)
        #expect(mac.withLock(\.removals) == 1)
        #expect(mac.withLock(\.registrations) == 1)
    }

    @Test func aFailedRegistrationIsTriedAgain() async throws {
        let installer = installer { mac in
            if mac.registrations < 3 { throw CocoaError(.featureUnsupported) }
            mac.running = Self.identity
            mac.state = .enabled
        }
        #expect(try await installer.update(isOn: true) == .running)
    }

    @Test func aBlockedHelperIsRegisteredAgain() async throws {
        let installer = installer { mac in
            mac.state = .enabled
            mac.running = mac.registrations == 2 ? Self.identity : nil
        }
        #expect(try await installer.update(isOn: true) == .running)
        #expect(mac.withLock(\.registrations) == 2)
    }

    @Test func itGivesUpAfterThreeTries() async {
        let installer = installer { $0.state = .enabled }
        await #expect(throws: HelperInstaller.NotStarted.self) { try await installer.update(isOn: true) }
        #expect(mac.withLock(\.registrations) == 3)
    }

    @Test func aHelperTheUserTurnedOffStaysOff() async throws {
        already(.refused, running: nil)
        #expect(try await installer().update(isOn: true) == .refused)
        #expect(mac.withLock(\.registrations) == 0)
    }

    @Test func aRefusalDuringRegistrationIsNotTriedAgain() async throws {
        let installer = installer { mac in
            mac.state = .refused
            throw CocoaError(.featureUnsupported)
        }
        #expect(try await installer.update(isOn: true) == .refused)
        #expect(mac.withLock(\.registrations) == 1)
    }

    @Test func aCancelledRegistrationStopsAtOnce() async {
        let installer = installer { $0.state = .enabled }
        let work = Task { try await installer.update(isOn: true) }
        while mac.withLock(\.registrations) == 0 { await Task.yield() }
        work.cancel()
        await #expect(throws: CancellationError.self) { try await work.value }
        #expect(mac.withLock(\.registrations) == 1)
    }

    @Test func turningTheSettingOffRemovesTheHelper() async throws {
        already(.enabled, running: Self.identity)
        #expect(try await installer().update(isOn: false) == .off)
        #expect(mac.withLock(\.removals) == 1)
    }
}
