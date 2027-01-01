import Foundation
import SakinaKit
import Testing

final class LeftoverFilesTests {
    private static let app = "io.github.obadasemary.sakina"

    private let home = FileManager.default.temporaryDirectory
        .appending(path: "LeftoverFilesTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    private var caches: URL { home.appending(path: "Library/Caches", directoryHint: .isDirectory) }
    private var scratch: URL { home.appending(path: "tmp", directoryHint: .isDirectory) }
    private var leftovers: LeftoverFiles {
        LeftoverFiles(home: home, caches: caches, scratch: scratch, bundleIdentifier: Self.app)
    }

    deinit {
        try? FileManager.default.removeItem(at: home)
    }

    @Test(arguments: [
        "artwork_cache/Cache.db", "Library/Caches/artwork_cache/Cache.db",
        "Library/Caches/\(app)/artwork_cache/Cache.db",
        "Library/Caches/\(app)/Cache.db", "Library/Caches/\(app)/Cache.db-wal", "Library/Caches/\(app)/Cache.db-shm",
        "Library/Caches/\(app)/fsCachedData/0E6F", "tmp/MediaCache/CachedMedia-MDCVJe",
    ])
    func whatSakinaLeftBehindIsRemoved(path: String) throws {
        try write(path)
        leftovers.removeCaches()
        #expect(!exists(path))
    }

    @Test(arguments: [
        "Library/Caches/\(app)/org.sparkle-project.Sparkle/PersistentDownloads/x/Sakina.dmg",
        "Library/Caches/com.apple.something/data", "Library/Application Support/Sakina/Worship.store",
        "tmp/TemporaryItems/x", "tmp/com.apple.SwiftUI.filePromises-1/photo.png",
        "tmp/8B0A4E0E-6E8B-4E0A-9B0C-0D6D0B6F3A11/photo.png",
    ])
    func whatIsNotACacheOfOursStays(path: String) throws {
        try write(path)
        leftovers.removeCaches()
        #expect(exists(path))
    }

    @Test func onlyThePlayersFolderGoesAfterPlayback() throws {
        try write("tmp/MediaCache/CachedMedia-MDCVJe")
        try write("Library/Caches/\(Self.app)/Cache.db")
        leftovers.removeMedia()
        #expect(!exists("tmp/MediaCache"))
        #expect(exists("Library/Caches/\(Self.app)/Cache.db"))
    }

    private func write(_ path: String) throws {
        let file = home.appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: file)
    }

    private func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: home.appending(path: path).path)
    }
}
