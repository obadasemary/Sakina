import ReopenKit
import Testing

struct LoginSessionTests {
    @Test func theSessionIsKnownAndStaysTheSame() throws {
        let session = try #require(LoginSession.identifier)
        #expect(session.split(separator: "/").count == 2)
        #expect(LoginSession.identifier == session)
    }
}
