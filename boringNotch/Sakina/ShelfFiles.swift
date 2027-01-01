import Foundation
import SakinaKit

@MainActor
enum ShelfFiles {
    nonisolated static let storage = ShelfStorage(
        files: .applicationSupportDirectory.appending(path: "boringNotch/Shelf/Files", directoryHint: .isDirectory),
        scratch: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    )

    static func item(for file: URL) -> ShelfItem? {
        guard let bookmark = try? storage.bookmark(keeping: file) else { return nil }
        return ShelfItem(kind: .file(bookmark: bookmark), isTemporary: storage.owns(file))
    }

    static func moved(_ item: ShelfItem) -> ShelfItem {
        guard case .file(let saved) = item.kind, let bookmark = storage.movedBookmark(saved) else { return item }
        return ShelfItem(id: item.id, kind: .file(bookmark: bookmark), isTemporary: true)
    }
}
