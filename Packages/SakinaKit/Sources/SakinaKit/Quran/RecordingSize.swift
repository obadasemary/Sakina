import Foundation

public enum RecordingSize {
    private static let longestWait: TimeInterval = 5

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = longestWait
        configuration.timeoutIntervalForResource = longestWait
        return URLSession(configuration: configuration)
    }()

    public static func read(at address: URL) async -> Int? {
        await read(at: address, in: session)
    }

    static func read(at address: URL, in session: URLSession) async -> Int? {
        var request = URLRequest(url: address)
        request.httpMethod = "HEAD"
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        guard let (_, response) = try? await session.data(for: request),
              let response = response as? HTTPURLResponse, response.statusCode == 200,
              let size = response.value(forHTTPHeaderField: "Content-Length").flatMap(Int.init), size > 0
        else { return nil }
        return size
    }
}
