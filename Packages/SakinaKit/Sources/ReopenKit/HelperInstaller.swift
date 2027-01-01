import ServiceManagement

public struct HelperInstaller: Sendable {
    public struct NotStarted: Error {}

    private static let tries = 3

    private let plist: String
    private let build: String
    private let hello: HelperHello

    public init(appIdentifier: String, build: String) {
        plist = "\(appIdentifier).reopener.plist"
        self.build = build
        hello = HelperHello(appIdentifier: appIdentifier)
    }

    public func update(isOn: Bool, registered: String?) async throws -> String? {
        let helper = SMAppService.agent(plistName: plist)
        switch HelperRegistration.step(isOn: isOn, state: state(of: helper), registered: registered, build: build) {
        case .nothing:
            return registered
        case .remove:
            try await helper.unregister()
            return nil
        case .register, .registerAgain:
            return try await register(helper)
        }
    }

    private func register(_ helper: SMAppService) async throws -> String? {
        for _ in 0..<Self.tries {
            if state(of: helper) == .enabled { try await helper.unregister() }
            if try await hello.isHeard(from: build, within: .seconds(10), after: helper.register) { return build }
            if state(of: helper) == .refused { return nil }
        }
        throw NotStarted()
    }

    private func state(of helper: SMAppService) -> HelperRegistration.State {
        switch helper.status {
        case .enabled: .enabled
        case .requiresApproval: .refused
        default: .absent
        }
    }
}
