enum HelperRegistration {
    enum State: Sendable {
        case absent, enabled, refused
    }

    enum Step: Sendable {
        case nothing, register, check, remove
    }

    static func step(isOn: Bool, state: State) -> Step {
        guard isOn else { return state == .absent ? .nothing : .remove }
        return switch state {
        case .absent: .register
        case .enabled: .check
        case .refused: .nothing
        }
    }
}
