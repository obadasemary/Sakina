import Foundation

extension URLCache {
    public static func memoryOnly(capacity: Int) -> URLCache {
        URLCache(memoryCapacity: capacity, diskCapacity: 0)
    }
}
