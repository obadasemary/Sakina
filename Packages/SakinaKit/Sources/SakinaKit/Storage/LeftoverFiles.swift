import Foundation

public struct LeftoverFiles: Sendable {
    private let home: URL
    private let caches: URL
    private let scratch: URL
    private let bundleIdentifier: String

    public init(home: URL, caches: URL, scratch: URL, bundleIdentifier: String) {
        self.home = home
        self.caches = caches
        self.scratch = scratch
        self.bundleIdentifier = bundleIdentifier
    }

    public func removeCaches() {
        let ours = caches.appending(path: bundleIdentifier)
        let names = ["Cache.db", "Cache.db-wal", "Cache.db-shm", "fsCachedData"]
        let folders = [home, caches, ours].map { $0.appending(path: "artwork_cache") }
        remove(names.map { ours.appending(path: $0) } + folders)
        removeMedia()
    }

    public func removeMedia() {
        remove([scratch.appending(path: "MediaCache")])
    }

    public func removeShelfScratch(except used: [URL]) {
        let usedFolders = Set(used.map { $0.deletingLastPathComponent().realPathComponents })
        let names = (try? FileManager.default.contentsOfDirectory(atPath: scratch.path)) ?? []
        let folders = names
            .filter { UUID(uuidString: $0.hasPrefix("zip_") ? String($0.dropFirst(4)) : $0) != nil }
            .map { scratch.appending(path: $0) }
        remove(folders.filter { !usedFolders.contains($0.realPathComponents) })
    }

    private func remove(_ items: [URL]) {
        for item in items { try? FileManager.default.removeItem(at: item) }
    }
}
