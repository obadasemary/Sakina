import Testing
@testable import ReopenKit

@Suite("Registration of the helper")
struct HelperRegistrationTests {
    @Test func turningTheSettingOnRegistersTheHelper() {
        #expect(HelperRegistration.step(isOn: true, state: .absent, registered: nil, build: "301") == .register)
    }

    @Test func aRegisteredHelperOfThisBuildIsLeftAlone() {
        #expect(HelperRegistration.step(isOn: true, state: .enabled, registered: "301", build: "301") == .nothing)
    }

    @Test(arguments: [nil, "300", "302"])
    func anotherBuildRegistersTheHelperAgain(registered: String?) {
        #expect(HelperRegistration.step(isOn: true, state: .enabled, registered: registered, build: "301") == .registerAgain)
    }

    @Test(arguments: [nil, "300", "301"])
    func aHelperTheUserTurnedOffStaysOff(registered: String?) {
        #expect(HelperRegistration.step(isOn: true, state: .refused, registered: registered, build: "301") == .nothing)
    }

    @Test func aMissingRegistrationIsMadeAgain() {
        #expect(HelperRegistration.step(isOn: true, state: .absent, registered: "301", build: "301") == .register)
    }

    @Test func turningTheSettingOffRemovesTheHelper() {
        #expect(HelperRegistration.step(isOn: false, state: .enabled, registered: "301", build: "301") == .remove)
        #expect(HelperRegistration.step(isOn: false, state: .refused, registered: "301", build: "301") == .remove)
        #expect(HelperRegistration.step(isOn: false, state: .absent, registered: nil, build: "301") == .nothing)
    }
}
