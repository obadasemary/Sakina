import Foundation
import Testing
@testable import SakinaKit

final class SavedListTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "SavedListTests-\(UUID().uuidString)")

    private var url: URL { folder.appending(path: "Shelf/items.json") }
    private var damagedFiles: DamagedFiles { DamagedFiles(folder: folder.appending(path: "Damaged")) }

    init() throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func aListSurvivesReopening() {
        let list = list()
        #expect(list.load() == [])
        list.save([Entry(name: "a"), Entry(name: "b")])
        #expect(self.list().load() == [Entry(name: "a"), Entry(name: "b")])
        #expect(damagedFiles.unseen.isEmpty)
    }

    @Test(arguments: ["", "not json", #"{"name":"a"}"#, #"[{"name":"a"}"#])
    func anUnreadableListIsKeptBeforeTheNextSave(text: String) throws {
        try Data(text.utf8).write(to: url)
        let list = list()
        #expect(list.load() == [])
        list.save([Entry(name: "new")])
        #expect(self.list().load() == [Entry(name: "new")])
        let notice = try #require(damagedFiles.unseen.first)
        #expect(notice.name == "Shelf")
        #expect(try Data(contentsOf: notice.folder.appending(path: "items.json")) == Data(text.utf8))
    }

    @Test func oneUnreadableItemKeepsTheOthersAndTheOldFile() throws {
        let text = #"[{"name":"a"},{"title":"b"},{"name":"c"}]"#
        try Data(text.utf8).write(to: url)
        #expect(list().load() == [Entry(name: "a"), Entry(name: "c")])
        #expect(list().load() == [Entry(name: "a"), Entry(name: "c")])
        #expect(damagedFiles.unseen.count == 1)
        let notice = try #require(damagedFiles.unseen.first)
        #expect(try Data(contentsOf: notice.folder.appending(path: "items.json")) == Data(text.utf8))
    }

    @Test func aFileWithoutPermissionIsNeverReplaced() throws {
        try Data(#"[{"name":"a"}]"#.utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        let list = list()
        #expect(list.load() == [])
        list.save([Entry(name: "new")])
        #expect(damagedFiles.unseen.isEmpty)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
        #expect(self.list().load() == [Entry(name: "a")])
    }

    @Test func aFileThatCannotBeSetAsideIsNeverReplaced() throws {
        let text = #"[{"name":"a"},{"title":"b"}]"#
        try Data(text.utf8).write(to: url)
        try Data("a file".utf8).write(to: damagedFiles.folder)
        let list = list()
        #expect(list.load() == [Entry(name: "a")])
        list.save([Entry(name: "new")])
        #expect(try Data(contentsOf: url) == Data(text.utf8))
    }

    @Test func aListReadWholeIsKnownAsWhole() throws {
        let missing = list()
        _ = missing.load()
        #expect(missing.isWhole)
        try Data(#"[{"name": "a"}]"#.utf8).write(to: url)
        let good = list()
        #expect(!good.isWhole)
        _ = good.load()
        #expect(good.isWhole)
    }

    @Test func aDamagedListIsNotWhole() throws {
        try Data(#"[{"name": "a"}, {"nom": 1}]"#.utf8).write(to: url)
        let damaged = list()
        #expect(damaged.load() == [Entry(name: "a")])
        #expect(!damaged.isWhole)
    }

    private func list() -> SavedList<Entry> {
        SavedList(url: url, name: "Shelf", damagedFiles: damagedFiles)
    }
}

private struct Entry: Codable, Equatable {
    var name: String
}
