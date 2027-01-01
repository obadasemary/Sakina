import Foundation
import SakinaKit
import Testing

final class ShelfStorageTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "ShelfStorageTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    private var scratch: URL { folder.appending(path: "tmp", directoryHint: .isDirectory) }
    private var kept: URL { folder.appending(path: "Shelf/Files", directoryHint: .isDirectory) }
    private var storage: ShelfStorage { ShelfStorage(files: kept, scratch: scratch) }

    init() throws {
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func aFileFromTheTemporaryFolderMovesToTheShelfFolder() throws {
        let file = try write("photo.png", in: scratch.appending(path: UUID().uuidString))
        let moved = try storage.keep(file)
        #expect(moved.path.hasPrefix(kept.path + "/"))
        #expect(moved.lastPathComponent == "photo.png")
        #expect(try String(contentsOf: moved, encoding: .utf8) == "photo.png")
        #expect(names(in: scratch).isEmpty)
    }

    @Test func aKeptFileOutlivesTheTemporaryFolder() throws {
        let moved = try storage.keep(try write("a.txt", in: scratch.appending(path: UUID().uuidString)))
        try FileManager.default.removeItem(at: scratch)
        #expect(FileManager.default.fileExists(atPath: moved.path))
    }

    @Test func twoFilesWithOneNameAreBothKept() throws {
        let first = try storage.keep(try write("a.txt", in: scratch.appending(path: UUID().uuidString), text: "1"))
        let second = try storage.keep(try write("a.txt", in: scratch.appending(path: UUID().uuidString), text: "2"))
        #expect(try String(contentsOf: first, encoding: .utf8) == "1")
        #expect(try String(contentsOf: second, encoding: .utf8) == "2")
    }

    @Test func aFileOfTheUserIsNeverMoved() throws {
        let file = try write("report.pdf", in: folder.appending(path: "Documents"))
        #expect(try storage.keep(file) == file)
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(!storage.owns(file))
    }

    @Test func aFileAlreadyKeptStaysWhereItIs() throws {
        let moved = try storage.keep(try write("a.txt", in: scratch.appending(path: UUID().uuidString)))
        #expect(try storage.keep(moved) == moved)
        #expect(storage.owns(moved))
    }

    @Test func aFileThatCannotMoveStaysInPlace() throws {
        let file = try write("a.txt", in: scratch.appending(path: UUID().uuidString))
        try FileManager.default.createDirectory(at: kept.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: kept)
        #expect(throws: (any Error).self) { try storage.keep(file) }
        #expect(FileManager.default.fileExists(atPath: file.path))
    }

    @Test func aFolderNextToTheTemporaryOneIsNotTemporary() throws {
        let file = try write("a.txt", in: folder.appending(path: "tmp-mine"))
        #expect(!storage.owns(file))
    }

    @Test func aTemporaryPathThroughALinkIsStillTemporary() throws {
        let file = try write("a.txt", in: scratch.appending(path: UUID().uuidString))
        let link = folder.appending(path: "link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: scratch)
        let linked = ShelfStorage(files: kept, scratch: link)
        #expect(linked.owns(file))
    }

    @Test func removingAnItemRemovesItsFileAndFolder() throws {
        let moved = try storage.keep(try write("a.txt", in: scratch.appending(path: UUID().uuidString)))
        storage.remove(moved)
        #expect(names(in: kept).isEmpty)
        let temporary = try write("b.txt", in: scratch.appending(path: UUID().uuidString))
        storage.remove(temporary)
        #expect(names(in: scratch).isEmpty)
    }

    @Test func removingLeavesOtherFilesAndTheRootsAlone() throws {
        let direct = try write("direct.txt", in: scratch)
        storage.remove(direct)
        #expect(FileManager.default.fileExists(atPath: scratch.path))

        let shared = scratch.appending(path: UUID().uuidString)
        let first = try write("a.txt", in: shared)
        let second = try write("b.txt", in: shared)
        storage.remove(first)
        #expect(FileManager.default.fileExists(atPath: second.path))

        let users = try write("report.pdf", in: folder.appending(path: "Documents"))
        storage.remove(users)
        #expect(FileManager.default.fileExists(atPath: users.path))

        storage.remove(scratch)
        #expect(FileManager.default.fileExists(atPath: scratch.path))
    }

    @Test func aNewFileIsBookmarkedWhereItIsKept() throws {
        let file = try write("a.txt", in: scratch.appending(path: UUID().uuidString))
        let kept = try resolved(storage.bookmark(keeping: file))
        #expect(kept.path.contains("/Shelf/Files/"))
        #expect(try String(contentsOf: kept, encoding: .utf8) == "a.txt")
    }

    @Test(arguments: [
        "8B0A4E0E-6E8B-4E0A-9B0C-0D6D0B6F3A11", "TemporaryItems/.com.apple.Foundation.NSItemProvider.x",
        "com.apple.SwiftUI.filePromises-1",
    ])
    func aSavedItemInTheTemporaryFolderIsMoved(folder: String) throws {
        let file = try write("pic.png", in: scratch.appending(path: folder))
        let moved = try #require(storage.movedBookmark(bookmark(of: file)))
        try FileManager.default.removeItem(at: scratch)
        #expect(try String(contentsOf: resolved(moved), encoding: .utf8) == "pic.png")
        #expect(storage.movedBookmark(moved) == nil)
    }

    @Test func savedItemsElsewhereAndMissingFilesAreLeftAlone() throws {
        let users = try write("report.pdf", in: folder.appending(path: "Documents"))
        #expect(try storage.movedBookmark(bookmark(of: users)) == nil)
        #expect(FileManager.default.fileExists(atPath: users.path))

        let gone = try write("a.txt", in: scratch.appending(path: UUID().uuidString))
        let saved = try bookmark(of: gone)
        try FileManager.default.removeItem(at: gone)
        #expect(storage.movedBookmark(saved) == nil)
        #expect(storage.movedBookmark(Data("x".utf8)) == nil)
    }

    private func bookmark(of file: URL) throws -> Data {
        try file.bookmarkData(options: .withSecurityScope)
    }

    private func resolved(_ bookmark: Data) throws -> URL {
        var isStale = false
        return try URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, bookmarkDataIsStale: &isStale)
    }

    private func write(_ name: String, in folder: URL, text: String? = nil) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: name)
        try Data((text ?? name).utf8).write(to: file)
        return file
    }

    private func names(in folder: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    }
}
