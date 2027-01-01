import ServiceManagement

struct HelperService: Sendable {
    var state: @Sendable () -> HelperRegistration.State
    var register: @Sendable () throws -> Void
    var unregister: @Sendable () async throws -> Void
}

extension HelperService {
    init(plist: String) {
        self.init(
            state: {
                switch SMAppService.agent(plistName: plist).status {
                case .enabled: .enabled
                case .requiresApproval: .refused
                default: .absent
                }
            },
            register: { try SMAppService.agent(plistName: plist).register() },
            unregister: { try await SMAppService.agent(plistName: plist).unregister() }
        )
    }
}
