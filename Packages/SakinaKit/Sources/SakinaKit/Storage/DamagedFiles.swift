import Foundation

public struct DamagedFiles: Sendable {
    public struct Notice: Equatable, Sendable {
        public let name: String
        public let folder: URL
    }

    private static let marker = ".unseen"

    let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    init(beside file: URL) {
        self.init(folder: file.deletingLastPathComponent().appending(path: "Damaged"))
    }

    public var unseen: [Notice] {
        let folders = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil
        )) ?? []
        return folders
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { folder in
                guard let name = try? String(contentsOf: folder.appending(path: Self.marker), encoding: .utf8)
                else { return nil }
                return Notice(name: name, folder: folder)
            }
    }

    public func markSeen(_ notice: Notice) {
        try? FileManager.default.removeItem(at: notice.folder.appending(path: Self.marker))
    }

    @discardableResult
    func setAside(_ files: [URL], as name: String, at date: Date = .now) throws -> URL {
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let kept = try makeFolder(named: "\(name) \(Self.stamp(of: date))")
        var moved: [(from: URL, to: URL)] = []
        do {
            try Data(name.utf8).write(to: kept.appending(path: Self.marker))
            for file in files where manager.fileExists(atPath: file.path) {
                let place = kept.appending(path: file.lastPathComponent)
                try manager.moveItem(at: file, to: place)
                moved.append((file, place))
            }
        } catch {
            for move in moved.reversed() { try manager.moveItem(at: move.to, to: move.from) }
            try? manager.removeItem(at: kept)
            throw error
        }
        return kept
    }

    private func makeFolder(named name: String) throws -> URL {
        for number in 1... {
            let url = folder.appending(path: number == 1 ? name : "\(name) \(number)")
            guard !FileManager.default.fileExists(atPath: url.path) else { continue }
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
            return url
        }
        throw CocoaError(.fileWriteFileExists)
    }

    private static func stamp(of date: Date) -> String {
        date.formatted(Date.VerbatimFormatStyle(
            format: """
            \(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \
            \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)
            """,
            locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: Calendar(identifier: .gregorian)
        ))
    }
}
