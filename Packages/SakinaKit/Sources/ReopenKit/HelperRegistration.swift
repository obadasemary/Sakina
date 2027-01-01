public enum HelperRegistration {
    public enum State: Sendable {
        case absent, enabled, refused
    }

    public enum Step: Sendable {
        case nothing, register, registerAgain, remove
    }

    public static func step(isOn: Bool, state: State, registered: String?, build: String) -> Step {
        guard isOn else { return state == .absent ? .nothing : .remove }
        return switch state {
        case .absent: .register
        case .enabled: registered == build ? .nothing : .registerAgain
        case .refused: .nothing
        }
    }
}
