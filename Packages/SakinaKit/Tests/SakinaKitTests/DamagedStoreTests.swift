import Foundation
import SQLite3
import SwiftData
import Testing
@testable import SakinaKit

@MainActor
final class DamagedStoreTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "DamagedStoreTests-\(UUID().uuidString)")
    private let today = WorshipDay(id: "2027-01-15")

    private var url: URL { folder.appending(path: "Worship.store") }
    private var damagedFiles: DamagedFiles { DamagedFiles(beside: url) }

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test(arguments: Damage.allCases)
    func aDamagedFileIsSetAsideAndANewOneSaves(damage: Damage) throws {
        try fillStore()
        let damaged = try apply(damage)
        let neighbour = folder.appending(path: "Worship.store.backup")
        try Data("kept".utf8).write(to: neighbour)
        try Data("old wal".utf8).write(to: SQLiteFile.companions(of: url)[1])
        try Data("old shm".utf8).write(to: SQLiteFile.companions(of: url)[2])

        do {
            let store = WorshipStore(url: url)
            #expect(store.isSaving(on: today))
            #expect(store.summary(of: today) == DaySummary())
            store.toggle(.asr, on: today)
            #expect(store.isSaving)
        }
        let reopened = WorshipStore(url: url)
        #expect(reopened.summary(of: today).prayers == [.asr])
        #expect(try Data(contentsOf: neighbour) == Data("kept".utf8))

        let notice = try #require(damagedFiles.unseen.first)
        #expect(damagedFiles.unseen.count == 1)
        #expect(notice.name == "Worship")
        let kept = notice.folder.appending(path: "Worship.store")
        #expect(try Data(contentsOf: kept) == damaged)
        #expect(try Data(contentsOf: SQLiteFile.companions(of: kept)[1]) == Data("old wal".utf8))
        #expect(FileManager.default.fileExists(atPath: SQLiteFile.companions(of: kept)[2].path))
    }

    @Test func thePlannerRecoversToo() throws {
        let url = folder.appending(path: "Planner.store")
        try Data("not a database".utf8).write(to: url)
        let store = PlannerStore(url: url)
        #expect(store.isSaving)
        #expect(!store.isFromNewerSakina)
        #expect(damagedFiles.unseen.map(\.name) == ["Planner"])
    }

    @Test func aFileThatCannotBeMovedIsLeftUntouched() throws {
        try fillStore()
        let damaged = try apply(.notADatabase)
        try Data("a file".utf8).write(to: damagedFiles.folder)
        let store = WorshipStore(url: url)
        store.toggle(.fajr, on: today)
        #expect(!store.isSaving)
        #expect(store.summary(of: today).prayers == [.fajr])
        #expect(try Data(contentsOf: url) == damaged)
    }

    @Test func aFileWithoutPermissionIsLeftInPlace() throws {
        try fillStore()
        let whole = try Data(contentsOf: url)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        #expect(SQLiteFile.health(of: url) == .unknown)
        let store = WorshipStore(url: url)
        #expect(!store.isSaving)
        #expect(damagedFiles.unseen.isEmpty)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
        #expect(try Data(contentsOf: url) == whole)
        #expect(WorshipStore(url: url).summary(of: today).prayers == [.fajr])
    }

    @Test func aLockedFileIsNotDamaged() throws {
        try fillStore()
        var database: OpaquePointer?
        try #require(sqlite3_open(url.path, &database) == SQLITE_OK)
        defer { sqlite3_close(database) }
        try #require(sqlite3_exec(
            database, "PRAGMA locking_mode=EXCLUSIVE; BEGIN EXCLUSIVE; CREATE TABLE HELD (A);", nil, nil, nil
        ) == SQLITE_OK)
        #expect(SQLiteFile.health(of: url) == .unknown)
    }

    @Test func aMissingTableIsNotDamage() throws {
        try fillStore()
        try runSQL("DROP TABLE ZDAYRECORD", on: url)
        #expect(SQLiteFile.health(of: url) == .sound)
    }

    @Test func onlyDamageCodesMeanDamage() {
        let damage = (0...101).filter { SQLiteFile.health(code: Int32($0)) == .damaged }
        #expect(damage == [Int(SQLITE_CORRUPT), Int(SQLITE_NOTADB)])
        #expect(SQLiteFile.health(code: SQLITE_CORRUPT | (1 << 8)) == .damaged)
        #expect(SQLiteFile.health(code: SQLITE_IOERR | (2 << 8)) == .unknown)
        #expect(SQLiteFile.health(code: SQLITE_FULL) == .unknown)
    }

    @Test(arguments: [
        ("ok", SQLiteFile.Health.sound),
        ("*** in database main ***\nTree 7 page 47: btreeInitPage() returns error code 11", .damaged),
        ("*** in database main ***\nTree 7 page 47: btreeInitPage() returns error code 10", .unknown),
        ("*** in database main ***\nTree 7 page 47 cell 2: Rowid 9 out of order", .damaged),
        ("*** in database main ***\nTree 3 page 47: unable to get the page. error code=266", .unknown),
        ("Tree 3 page 47: unable to get the page. error code=266\nwrong # of entries in index i", .unknown),
        ("*** in database main ***\nPage 12: never used", .sound),
        ("*** in database main ***\nFreelist: size is 3 but should be 4", .sound),
        ("*** in database main ***\nPage 12: never used\nTree 3 page 3: free space corruption", .damaged),
    ])
    func aReportIsRead(report: String, health: SQLiteFile.Health) {
        #expect(SQLiteFile.health(report: report) == health)
    }

    @Test(arguments: [true, false])
    func anEmptyOrMissingFileKeepsTheOldCopies(isMissing: Bool) throws {
        try fillStore()
        let copies = DailyCopies(of: url)
        let names = copies.all.map(\.lastPathComponent)
        #expect(!names.isEmpty)
        for file in SQLiteFile.companions(of: url) { try? FileManager.default.removeItem(at: file) }
        if !isMissing { try Data().write(to: url) }

        let store = WorshipStore(url: url)
        #expect(store.isSaving)
        #expect(copies.all.isEmpty)
        let notice = try #require(damagedFiles.unseen.first)
        for name in names {
            let saved = WorshipStore(url: notice.folder.appending(path: name))
            #expect(saved.summary(of: today).prayers == [.fajr])
        }
    }

    @Test func aFirstStartSetsNothingAside() {
        #expect(WorshipStore(url: url).isSaving)
        #expect(damagedFiles.unseen.isEmpty)
    }

    @Test func aFileThatCannotBeLoadedRemovesNoCopy() throws {
        try fillStore()
        let copies = DailyCopies(of: url)
        for day in 0..<DailyCopies.kept { _ = copies.make(on: Date(timeIntervalSince1970: Double(day) * 86_400)) }
        let good = copies.all
        #expect(good.count == DailyCopies.kept + 1)
        try FileManager.default.removeItem(at: try #require(good.last))
        try runSQL("ALTER TABLE ZEXTRAWORSHIPRECORD RENAME TO ZHIDDEN", on: url)
        #expect(!WorshipStore(url: url).isSaving)
        #expect(copies.all == good.dropLast())
        #expect(damagedFiles.unseen.isEmpty)
    }

    @Test func aNoticeWaitsUntilItIsSeen() throws {
        let file = folder.appending(path: "items.json")
        for text in ["one", "two"] {
            try Data(text.utf8).write(to: file)
            try damagedFiles.setAside([file], as: "Shelf", at: Date(timeIntervalSince1970: 1_800_000_000))
        }
        #expect(!FileManager.default.fileExists(atPath: file.path))
        let notices = damagedFiles.unseen
        #expect(notices.map(\.name) == ["Shelf", "Shelf"])
        #expect(Set(notices.map(\.folder)).count == 2)
        #expect(try notices.map { try String(contentsOf: $0.folder.appending(path: "items.json"), encoding: .utf8) }
            == ["one", "two"])
        damagedFiles.markSeen(notices[0])
        #expect(damagedFiles.unseen == [notices[1]])
        #expect(FileManager.default.fileExists(atPath: notices[0].folder.appending(path: "items.json").path))
    }

    private func fillStore() throws {
        do {
            let store = WorshipStore(url: url)
            store.toggle(.fajr, on: today)
            for day in 10...99 {
                for month in 10...12 { store.setQuranPages(day, on: WorshipDay(id: "20\(day)-\(month)-01")) }
            }
        }
        try runSQL("PRAGMA wal_checkpoint(TRUNCATE)", on: url)
    }

    private func apply(_ damage: Damage) throws -> Data {
        var data = try Data(contentsOf: url)
        switch damage {
        case .notADatabase: data = Data("not a database".utf8)
        case .cutInHalf: data = data.prefix(data.count / 2)
        case .scrambledAfterTheFirstPage: data.replaceSubrange(4096..., with: noise(data.count - 4096))
        case .oneDayPage:
            let page = try dayPage()
            data.replaceSubrange((page - 1) * 4096 ..< page * 4096, with: noise(4096))
        }
        try data.write(to: url)
        return data
    }

    private func noise(_ count: Int) -> Data {
        Data((0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) })
    }

    private func dayPage() throws -> Int {
        var database: OpaquePointer?
        var statement: OpaquePointer?
        defer {
            sqlite3_finalize(statement)
            sqlite3_close(database)
        }
        try #require(sqlite3_open(url.path, &database) == SQLITE_OK)
        try #require(sqlite3_prepare_v2(
            database, "SELECT rootpage FROM sqlite_master WHERE name = 'ZDAYRECORD'", -1, &statement, nil
        ) == SQLITE_OK)
        try #require(sqlite3_step(statement) == SQLITE_ROW)
        return Int(sqlite3_column_int(statement, 0))
    }
}

enum Damage: CaseIterable, Sendable {
    case notADatabase, cutInHalf, scrambledAfterTheFirstPage, oneDayPage
}
