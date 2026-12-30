import Foundation
import os
@testable import SakinaKit
import Testing

@Suite(.serialized)
struct RecordingSizeTests {
    private let address = URL(string: "https://example.org/027.mp3")!

    private func size(_ answer: @escaping StubProtocol.Answer) async -> Int? {
        StubProtocol.answer.withLock { $0 = answer }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return await RecordingSize.read(at: address, in: URLSession(configuration: configuration))
    }

    @Test func readsTheSizeWithoutTheFile() async {
        let size = await size { request in
            request.httpMethod == "HEAD" ? (200, ["Content-Length": "20015252"]) : (500, [:])
        }
        #expect(size == 20_015_252)
    }

    @Test(arguments: [(404, ["Content-Length": "12"]), (200, [:]), (200, ["Content-Length": "0"])])
    func anAnswerWithoutTheFileHasNoSize(status: Int, headers: [String: String]) async {
        #expect(await size { _ in (status, headers) } == nil)
    }

    @Test func aServerThatDoesNotAnswerHasNoSize() async {
        #expect(await size { _ in nil } == nil)
    }
}

private final class StubProtocol: URLProtocol {
    typealias Answer = @Sendable (URLRequest) -> (status: Int, headers: [String: String])?

    static let answer = OSAllocatedUnfairLock<Answer>(initialState: { _ in nil })

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let answer = Self.answer.withLock({ $0 })(request),
              let response = HTTPURLResponse(
                  url: url, statusCode: answer.status, httpVersion: nil, headerFields: answer.headers
              )
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
