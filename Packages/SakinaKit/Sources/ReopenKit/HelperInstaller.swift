import Foundation

public struct HelperInstaller: Sendable {
    public enum Outcome: Sendable {
        case off, running, refused
    }

    public struct NotStarted: Error {}

    private static let tries = 3

    private let service: HelperService
    private let hello: HelperHello
    private let identity: String
    private let patience: Duration
    private let pause: Duration

    public init(appIdentifier: String, build: String, app: URL) {
        self.init(
            service: HelperService(plist: "\(appIdentifier).reopener.plist"),
            hello: HelperHello(appIdentifier: appIdentifier),
            identity: HelperHello.identity(build: build, app: app), patience: .seconds(10), pause: .seconds(2)
        )
    }

    init(service: HelperService, hello: HelperHello, identity: String, patience: Duration, pause: Duration) {
        self.service = service
        self.hello = hello
        self.identity = identity
        self.patience = patience
        self.pause = pause
    }

    public func update(isOn: Bool) async throws -> Outcome {
        switch HelperRegistration.step(isOn: isOn, state: service.state()) {
        case .nothing:
            return isOn ? .refused : .off
        case .remove:
            try await service.unregister()
            return .off
        case .check:
            if try await hello.isHeard(from: identity, within: patience, after: hello.ask) { return .running }
            return try await register()
        case .register:
            return try await register()
        }
    }

    private func register() async throws -> Outcome {
        var problem: any Error = NotStarted()
        for attempt in 1...Self.tries {
            try Task.checkCancellation()
            do {
                if service.state() == .enabled { try await service.unregister() }
                if try await hello.isHeard(from: identity, within: patience, after: service.register) { return .running }
                problem = NotStarted()
            } catch {
                problem = error
            }
            if service.state() == .refused { return .refused }
            if attempt < Self.tries { try await Task.sleep(for: pause) }
        }
        throw problem
    }
}
