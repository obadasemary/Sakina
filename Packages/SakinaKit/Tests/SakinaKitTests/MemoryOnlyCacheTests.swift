import Foundation
import SakinaKit
import Testing

struct MemoryOnlyCacheTests {
    @Test func theCacheHasNoDiskPart() {
        let cache = URLCache.memoryOnly(capacity: 1_000_000)
        #expect(cache.memoryCapacity == 1_000_000)
        #expect(cache.diskCapacity == 0)
    }

    @Test func aPictureIsServedFromMemory() throws {
        let cache = URLCache.memoryOnly(capacity: 50 * 1024 * 1024)
        let request = URLRequest(url: try #require(URL(string: "https://example.com/cover.jpg")))
        let response = try #require(HTTPURLResponse(
            url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Cache-Control": "max-age=600"]
        ))
        let picture = Data(repeating: 7, count: 1_000_000)
        cache.storeCachedResponse(CachedURLResponse(response: response, data: picture), for: request)
        #expect(cache.cachedResponse(for: request)?.data == picture)
        #expect(cache.currentDiskUsage == 0)
    }
}
