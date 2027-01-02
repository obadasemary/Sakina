import Foundation

public struct ReopenPolicy: Sendable {
    private static let waits: [TimeInterval] = [3, 60, 300, 900, 3600]
    private static let retryWaits: [TimeInterval] = [15, 60, 120, 300, 600]
    private static let steadyRun: TimeInterval = 600
    private static let longestTrying: TimeInterval = 86_400
    private static let logOutTime: TimeInterval = 600

    public private(set) var record: ReopenRecord
    private var sessionEnd: Date?

    public init(saved: ReopenRecord?, session: String, running: [Int32: Date], now: Date) {
        record = ReopenRecord(session: session)
        if let saved, saved.session == session { record = saved }
        update(running: running, now: now)
    }

    public var nextAttempt: Date? { record.pending?.next }

    public mutating func update(running: [Int32: Date], now: Date) {
        let ended = record.watched.filter { running[$0.key] == nil }
        let appeared = running.filter { record.watched[$0.key] == nil && !record.leaving.contains($0.key) }
        if record.watched.isEmpty, record.pending == nil, !appeared.isEmpty { record.reopenings = 0 }

        record.leaving.formIntersection(running.keys)
        ended.keys.forEach { record.watched[$0] = nil }
        record.watched.merge(appeared) { _, start in start }

        if !record.watched.isEmpty {
            record.pending = nil
        } else if let last = ended.max(by: { $0.value < $1.value }) {
            plan(after: last.key, startedAt: last.value, now: now)
        }
    }

    public mutating func saidGoodbye(_ process: Int32) {
        record.watched[process] = nil
        record.leaving.insert(process)
        record.reopenings = 0
        record.pending = nil
    }

    @discardableResult
    public mutating func attempted(now: Date) -> Date? {
        guard var pending = record.pending else { return nil }
        pending.next = now + Self.retryWaits[min(pending.attempts, Self.retryWaits.count - 1)]
        pending.attempts += 1
        record.pending = pending.next.timeIntervalSince(pending.since) <= Self.longestTrying ? pending : nil
        return pending.since
    }

    public mutating func sessionIsEnding(now: Date) {
        sessionEnd = now
        guard var pending = record.pending else { return }
        pending.next = notDuringLogOut(pending.next)
        record.pending = pending
    }

    public mutating func opened(_ process: Int32, forEndAt end: Date, now: Date) {
        guard record.pending?.since == end else { return }
        record.pending = nil
        record.watched[process] = now
    }

    public mutating func helperIsStopping() {
        record.watched = [:]
        record.leaving = []
        record.pending = nil
    }

    private func notDuringLogOut(_ date: Date) -> Date {
        sessionEnd.map { max(date, $0 + Self.logOutTime) } ?? date
    }

    private mutating func plan(after process: Int32, startedAt start: Date, now: Date) {
        if now.timeIntervalSince(start) >= Self.steadyRun { record.reopenings = 0 }
        guard record.reopenings < Self.waits.count else { return }
        record.pending = .init(process: process, since: now, next: notDuringLogOut(now + Self.waits[record.reopenings]))
        record.reopenings += 1
    }
}
