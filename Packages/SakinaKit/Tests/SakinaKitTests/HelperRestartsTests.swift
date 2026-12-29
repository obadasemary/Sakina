import Testing
@testable import SakinaKit

struct HelperRestartsTests {
    @Test func pausesGrowAndThenEnd() {
        var restarts = HelperRestarts()
        let pauses = (0..<6).map { _ in restarts.pause(afterRunning: .zero) }
        #expect(pauses == [.seconds(1), .seconds(5), .seconds(30), .seconds(120), .seconds(300), nil])
        #expect(restarts.pause(afterRunning: .seconds(59)) == nil)
    }

    @Test func aSteadyRunStartsTheCountAgain() {
        var restarts = HelperRestarts()
        _ = restarts.pause(afterRunning: .zero)
        _ = restarts.pause(afterRunning: .zero)
        #expect(restarts.pause(afterRunning: .seconds(60)) == .seconds(1))
        #expect(restarts.pause(afterRunning: .zero) == .seconds(5))
    }
}
