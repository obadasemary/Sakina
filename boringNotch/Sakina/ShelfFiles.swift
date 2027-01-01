import Foundation
import SakinaKit

@MainActor
enum ShelfFiles {
    nonisolated static let storage = ShelfStorage(
        files: .applicationSupportDirectory.appending(path: "boringNotch/Shelf/Files", directoryHint: .isDirectory),
        scratch: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    )

    static func item(for file: URL) -> ShelfItem? {
        let kept = (try? storage.keep(file)) ?? file
        guard let bookmark = try? Bookmark(url: kept) else { return nil }
        return ShelfItem(kind: .file(bookmark: bookmark.data), isTemporary: storage.owns(kept))
    }

    static func moved(_ item: ShelfItem) -> ShelfItem {
        guard let file = temporaryFile(of: item), let kept = try? storage.keep(file), kept != file,
              let bookmark = try? Bookmark(url: kept) else { return item }
        return ShelfItem(id: item.id, kind: .file(bookmark: bookmark.data), isTemporary: true)
    }

    static func temporaryFile(of item: ShelfItem) -> URL? {
        guard item.isTemporary, case .file(let bookmark) = item.kind else { return nil }
        var isStale = false
        return try? URL(
            resolvingBookmarkData: bookmark, options: [.withSecurityScope, .withoutMounting, .withoutUI],
            bookmarkDataIsStale: &isStale
        )
    }
}
