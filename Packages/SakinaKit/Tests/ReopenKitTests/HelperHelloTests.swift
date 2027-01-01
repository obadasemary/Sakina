import Foundation
import Testing
@testable import ReopenKit

@Suite("The helper says that it started")
struct HelperHelloTests {
    private let center = NotificationCenter()
    private var hello: HelperHello { HelperHello(appIdentifier: "app", center: center) }

    private func isHeard(from build: String, when action: @escaping () -> Void) async throws -> Bool {
        try await hello.isHeard(from: build, within: .milliseconds(200), after: action)
    }

    @Test func aStartIsHeard() async throws {
        #expect(try await isHeard(from: "301") { hello.send(build: "301") })
    }

    @Test func aStartOfAnotherBuildDoesNotCount() async throws {
        #expect(try await !isHeard(from: "301") { hello.send(build: "300") })
    }

    @Test func silenceIsNotAStart() async throws {
        #expect(try await !isHeard(from: "301") {})
    }

    @Test func aFailedRegistrationIsReported() async {
        await #expect(throws: CocoaError.self) {
            _ = try await hello.isHeard(from: "301", within: .seconds(60)) { throw CocoaError(.featureUnsupported) }
        }
    }
}
