import Testing
@testable import ReopenKit

@Suite("Registration of the helper")
struct HelperRegistrationTests {
    @Test(arguments: [
        (true, HelperRegistration.State.absent, HelperRegistration.Step.register),
        (true, .enabled, .check),
        (true, .refused, .nothing),
        (false, .absent, .nothing),
        (false, .enabled, .remove),
        (false, .refused, .remove)
    ])
    func theSettingDecides(isOn: Bool, state: HelperRegistration.State, step: HelperRegistration.Step) {
        #expect(HelperRegistration.step(isOn: isOn, state: state) == step)
    }
}
