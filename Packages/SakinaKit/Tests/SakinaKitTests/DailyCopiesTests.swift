import Foundation
import SwiftData
import Testing
@testable import SakinaKit

@MainActor
final class DailyCopiesTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "DailyCopiesTests-\(UUID().uuidString)")
    private let today = WorshipDay(id: "2027-01-15")
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private var url: URL { folder.appending(path: "Worship.store") }

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func theFirstSaveOfADayMakesACompleteCopy() throws {
        let store = WorshipStore(url: url)
        #expect(try copies().isEmpty)
        store.toggle(.fajr, on: today)
        store.toggle(.dhuhr, on: today)
        let copy = try #require(try copies().first)
        #expect(try copies().count == 1)

        let alone = folder.appending(path: "Alone/Worship.store")
        try FileManager.default.createDirectory(
            at: alone.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try FileManager.default.copyItem(at: copy, to: alone)
        let restored = WorshipStore(url: alone)
        #expect(restored.isSaving)
        #expect(restored.summary(of: today).prayers == [.fajr])
        #expect(store.isSaving)
    }

    @Test func aCopyHoldsChangesThatAreOnlyInTheLog() throws {
        let store = WorshipStore(url: url)
        store.toggle(.fajr, on: today)
        for pages in 1...50 { store.setQuranPages(pages, on: today) }
        #expect(try FileManager.default.attributesOfItem(atPath: url.path + "-wal")[.size] as? Int ?? 0 > 0)
        _ = DailyCopies(of: url).make(on: start)
        let copy = try #require(try copies().first { $0.lastPathComponent.contains(DailyCopies.day(of: start)) })
        #expect(WorshipStore(url: copy).summary(of: today).quranPages == 50)
        store.toggle(.asr, on: today)
        #expect(store.isSaving)
    }

    @Test func aCopyThatFailedIsTriedAgainAtTheNextSave() throws {
        let folder = DailyCopies(of: url).folder
        let store = WorshipStore(url: url)
        try Data("a file".utf8).write(to: folder)
        store.toggle(.fajr, on: today)
        #expect(store.isSaving)
        #expect(try copies().isEmpty)
        try FileManager.default.removeItem(at: folder)
        store.toggle(.dhuhr, on: today)
        #expect(try copies().count == 1)
    }

    @Test func openingASoundFileCopiesItOnceADay() throws {
        WorshipStore(url: url).toggle(.fajr, on: today)
        try FileManager.default.removeItem(at: DailyCopies(of: url).folder)
        _ = WorshipStore(url: url)
        let first = try copies()
        #expect(first.count == 1)
        let before = try Data(contentsOf: first[0])
        WorshipStore(url: url).toggle(.dhuhr, on: today)
        #expect(try copies() == first)
        #expect(try Data(contentsOf: first[0]) == before)
    }

    @Test func onlyTheLastFewCopiesAreKept() throws {
        WorshipStore(url: url).toggle(.fajr, on: today)
        try FileManager.default.removeItem(at: DailyCopies(of: url).folder)
        let copies = DailyCopies(of: url)
        try FileManager.default.createDirectory(at: copies.folder, withIntermediateDirectories: true)
        let others = ["Planner 2020-01-01.store", "Worship notes.store"].map { copies.folder.appending(path: $0) }
        for other in others { try Data("kept".utf8).write(to: other) }
        let days = (0..<8).map { start.addingTimeInterval(Double($0) * 86_400) }
        for day in days { copyAndRemoveOld(copies, on: day) }
        #expect(copies.all.map(\.lastPathComponent)
            == days.suffix(DailyCopies.kept).map { "Worship \(DailyCopies.day(of: $0)).store" })
        for other in others { #expect(FileManager.default.fileExists(atPath: other.path)) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: copies.folder.path).count
            == DailyCopies.kept + others.count)
    }

    @Test func aClockSetBackStillKeepsTheNewCopy() throws {
        WorshipStore(url: url).toggle(.fajr, on: today)
        let copies = DailyCopies(of: url)
        for day in 10..<18 { copyAndRemoveOld(copies, on: start.addingTimeInterval(Double(day) * 86_400)) }
        copyAndRemoveOld(copies, on: start)
        #expect(copies.all.contains { $0.lastPathComponent == "Worship \(DailyCopies.day(of: start)).store" })
        #expect(copies.all.count == DailyCopies.kept)
    }

    @Test func aDamagedFileNeverReplacesAGoodCopy() throws {
        WorshipStore(url: url).toggle(.fajr, on: today)
        let copies = DailyCopies(of: url)
        let good = copies.all
        try Data("not a database".utf8).write(to: url)
        _ = copies.make(on: start)
        #expect(copies.all == good)
        #expect(try FileManager.default.contentsOfDirectory(atPath: copies.folder.path).count == good.count)
    }

    @Test func copiesFromBeforeTheDamageStayWithTheDamagedFile() throws {
        WorshipStore(url: url).toggle(.fajr, on: today)
        try runSQL("PRAGMA wal_checkpoint(TRUNCATE)", on: url)
        let copies = DailyCopies(of: url)
        _ = copies.make(on: start)
        let names = copies.all.map(\.lastPathComponent)
        #expect(names.count == 2)
        try Data("not a database".utf8).write(to: url)

        let store = WorshipStore(url: url)
        #expect(copies.all.isEmpty)
        store.toggle(.asr, on: today)
        #expect(copies.all.count == 1)

        let notice = try #require(DamagedFiles(beside: url).unseen.first)
        for name in names {
            let saved = WorshipStore(url: notice.folder.appending(path: name))
            #expect(saved.summary(of: today).prayers == [.fajr])
        }
    }

    @Test func aFileFromANewerSakinaIsNotCopied() throws {
        try fillNewer()
        let store = WorshipStore(url: url)
        #expect(store.isFromNewerSakina)
        #expect(!store.isSaving)
        #expect(try copies().isEmpty)
        #expect(DamagedFiles(beside: url).unseen.isEmpty)
    }

    private func copyAndRemoveOld(_ copies: DailyCopies, on date: Date) {
        if let copy = copies.make(on: date) { copies.removeOld(keeping: copy) }
    }

    private func copies() throws -> [URL] {
        DailyCopies(of: url).all
    }

    private func fillNewer() throws {
        let schema = Schema([WorshipSchema.DayRecord.self], version: Schema.Version(99, 0, 0))
        let container = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
        let context = ModelContext(container)
        context.insert(WorshipSchema.DayRecord(day: today.id))
        try context.save()
    }
}
