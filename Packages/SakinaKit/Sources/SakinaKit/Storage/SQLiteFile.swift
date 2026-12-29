import Foundation
import SQLite3

enum SQLiteFile {
    enum Health: Sendable {
        case sound, damaged, unknown
    }

    private static let waitMilliseconds: Int32 = 250

    static func companions(of url: URL) -> [URL] {
        ["", "-wal", "-shm"].map { URL(filePath: url.path + $0) }
    }

    static func isEmpty(_ url: URL) -> Bool {
        do {
            return try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int == 0
        } catch CocoaError.fileReadNoSuchFile {
            return true
        } catch {
            return false
        }
    }

    static func health(of url: URL) -> Health {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        let code = sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READONLY, nil)
        guard code == SQLITE_OK else { return health(code: code) }
        sqlite3_busy_timeout(database, waitMilliseconds)
        return health(of: database)
    }

    static func health(code: Int32) -> Health {
        switch code & 0xFF {
        case SQLITE_OK: .sound
        case SQLITE_CORRUPT, SQLITE_NOTADB: .damaged
        default: .unknown
        }
    }

    static func health(report: String) -> Health {
        let problems = report.split(separator: "\n").filter {
            $0 != "ok" && !$0.hasPrefix("***") && !$0.contains("never used") && !$0.contains("reelist")
        }
        guard !problems.isEmpty else { return .sound }
        let codes = problems.map { problem in
            problem.firstMatch(of: /error code[ =](\d+)/).flatMap { Int32($0.1) } ?? SQLITE_CORRUPT
        }
        return codes.allSatisfy { health(code: $0) == .damaged } ? .damaged : .unknown
    }

    static func copy(_ source: URL, to target: URL) -> Bool {
        var from: OpaquePointer?
        var to: OpaquePointer?
        defer {
            sqlite3_close(from)
            sqlite3_close(to)
        }
        guard sqlite3_open_v2(source.path, &from, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_open(target.path, &to) == SQLITE_OK else { return false }
        sqlite3_busy_timeout(from, waitMilliseconds)
        guard let backup = sqlite3_backup_init(to, "main", from, "main") else { return false }
        let step = sqlite3_backup_step(backup, -1)
        guard sqlite3_backup_finish(backup) == SQLITE_OK, step == SQLITE_DONE,
              sqlite3_exec(to, "PRAGMA journal_mode=DELETE", nil, nil, nil) == SQLITE_OK else { return false }
        return health(of: to) == .sound
    }

    private static func health(of database: OpaquePointer?) -> Health {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        let code = sqlite3_prepare_v2(database, "PRAGMA quick_check", -1, &statement, nil)
        guard code == SQLITE_OK else { return health(code: code) }
        var report: [String] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW:
                if let text = sqlite3_column_text(statement, 0) { report.append(String(cString: text)) }
            case SQLITE_DONE:
                return health(report: report.joined(separator: "\n"))
            case let code:
                return health(code: code)
            }
        }
    }
}
