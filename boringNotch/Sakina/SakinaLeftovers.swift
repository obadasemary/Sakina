import Foundation
import SakinaKit

enum SakinaLeftovers {
    static let files = LeftoverFiles(
        home: URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true),
        caches: .cachesDirectory,
        scratch: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
        bundleIdentifier: bundleIdentifier
    )
    private static let sharedCacheCapacity = 4 * 1024 * 1024

    static func prepare() {
        URLCache.shared = .memoryOnly(capacity: sharedCacheCapacity)
        files.removeCaches()
    }
}
