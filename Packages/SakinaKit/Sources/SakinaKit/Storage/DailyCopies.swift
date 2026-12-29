import Foundation
import os

struct DailyCopies {
    static let kept = 5
    private static let log = Logger(subsystem: "SakinaKit", category: "DailyCopies")

    let folder: URL
    private let source: URL
    private let name: String

    init(of source: URL) {
        self.source = source
        name = source.deletingPathExtension().lastPathComponent
        folder = source.deletingLastPathComponent().appending(path: "Backups")
    }

    static func day(of date: Date) -> String {
        CivilDay(of: date, in: Calendar(identifier: .gregorian)).id
    }

    var all: [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter(isCopy).sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func make(on date: Date) -> URL? {
        let manager = FileManager.default
        guard !hasCopy(from: date) else { return nil }
        let copy = place(for: date)
        let draft = folder.appending(path: ".\(name)-\(UUID().uuidString)")
        defer {
            for file in SQLiteFile.companions(of: draft) + [URL(filePath: draft.path + "-journal")] {
                try? manager.removeItem(at: file)
            }
        }
        do {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            guard SQLiteFile.copy(source, to: draft) else {
                Self.log.error("\(name, privacy: .public) could not be copied")
                return nil
            }
            try manager.moveItem(at: draft, to: copy)
            return copy
        } catch {
            Self.log.error("\(name, privacy: .public) copy failed: \((error as NSError).code)")
            return nil
        }
    }

    func removeOld(keeping new: URL) {
        for old in all.filter({ $0.lastPathComponent != new.lastPathComponent }).dropLast(Self.kept - 1) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    func hasCopy(from date: Date) -> Bool {
        FileManager.default.fileExists(atPath: place(for: date).path)
    }

    private func place(for date: Date) -> URL {
        folder.appending(path: "\(name) \(Self.day(of: date)).store")
    }

    private func isCopy(_ file: URL) -> Bool {
        let title = file.deletingPathExtension().lastPathComponent
        return file.pathExtension == "store" && title.hasPrefix(name + " ")
            && title.dropFirst(name.count + 1).wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil
    }
}
