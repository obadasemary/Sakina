import Foundation

public struct ShelfStorage: Sendable {
    private let files: URL
    private let scratch: URL

    public init(files: URL, scratch: URL) {
        self.files = files
        self.scratch = scratch
    }

    public func owns(_ file: URL) -> Bool {
        isInside(file, files) || isInside(file, scratch)
    }

    public func keep(_ file: URL) throws -> URL {
        guard isInside(file, scratch) else { return file }
        let folder = files.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let kept = folder.appending(path: file.lastPathComponent)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            try FileManager.default.moveItem(at: file, to: kept)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        removeFolderIfEmpty(of: file)
        return kept
    }

    public func bookmark(keeping file: URL) throws -> Data {
        let original = try file.bookmarkData(options: .withSecurityScope)
        guard let kept = try? keep(file), kept != file else { return original }
        return (try? kept.bookmarkData(options: .withSecurityScope)) ?? original
    }

    public func movedBookmark(_ bookmark: Data) -> Data? {
        var isStale = false
        guard let file = try? URL(
            resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutMounting, .withoutUI],
            bookmarkDataIsStale: &isStale
        ), isInside(file, scratch) else { return nil }
        return try? self.bookmark(keeping: file)
    }

    public func remove(_ file: URL) {
        guard owns(file) else { return }
        try? FileManager.default.removeItem(at: file)
        removeFolderIfEmpty(of: file)
    }

    private func removeFolderIfEmpty(of file: URL) {
        let folder = file.deletingLastPathComponent()
        guard owns(folder), (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true else { return }
        try? FileManager.default.removeItem(at: folder)
    }

    private func isInside(_ file: URL, _ folder: URL) -> Bool {
        let path = file.realPathComponents
        let root = folder.realPathComponents
        return path.count > root.count && path.starts(with: root)
    }
}

private extension URL {
    var realPathComponents: [String] {
        var existing = standardizedFileURL
        var missing: [String] = []
        while existing.pathComponents.count > 1, !FileManager.default.fileExists(atPath: existing.path) {
            missing.insert(existing.lastPathComponent, at: 0)
            existing.deleteLastPathComponent()
        }
        return existing.resolvingSymlinksInPath().pathComponents + missing
    }
}
