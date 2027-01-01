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

    private let center = NotificationCenter()
    private let mac = OSAllocatedUnfairLock(initialState: Mac())
    private var hello: HelperHello { HelperHello(appIdentifier: "app", center: center) }

    private func installer(
        registering: @escaping @Sendable (inout Mac) throws -> Void = { $0.running = "301"; $0.state = .enabled }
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
                    if let running { hello.send(build: running) }
                },
                unregister: { [mac] in
                    mac.withLock { $0.state = .absent; $0.running = nil; $0.removals += 1 }
                }
            ),
            hello: hello, build: "301", patience: .milliseconds(100), pause: .milliseconds(1)
        )
    }

    private func answering() -> any NSObjectProtocol {
        hello.onQuestion { [mac, hello] in
            if let running = mac.withLock(\.running) { hello.send(build: running) }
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
        already(.enabled, running: "301")
        let answers = answering()
        defer { center.removeObserver(answers) }
        #expect(try await installer().update(isOn: true) == .running)
        #expect(mac.withLock(\.registrations) == 0)
    }

    @Test(arguments: [nil, "300"])
    func aHelperThatIsSilentOrOldIsRegisteredAgain(running: String?) async throws {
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
            mac.running = "301"
            mac.state = .enabled
        }
        #expect(try await installer.update(isOn: true) == .running)
    }

    @Test func aBlockedHelperIsRegisteredAgain() async throws {
        let installer = installer { mac in
            mac.state = .enabled
            mac.running = mac.registrations == 2 ? "301" : nil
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

    @Test func turningTheSettingOffRemovesTheHelper() async throws {
        already(.enabled, running: "301")
        #expect(try await installer().update(isOn: false) == .off)
        #expect(mac.withLock(\.removals) == 1)
    }
}
