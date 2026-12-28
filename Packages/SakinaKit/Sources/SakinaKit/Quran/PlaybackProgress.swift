import Foundation

public struct PlaybackProgress: Equatable, Sendable {
    private static let shortestWait: TimeInterval = 0.5
    private static let margin: TimeInterval = 0.005

    public let elapsed: TimeInterval
    public let date: Date
    public let rate: Double
    public let length: TimeInterval

    public init(elapsed: TimeInterval, at date: Date, rate: Double, length: TimeInterval) {
        self.elapsed = elapsed
        self.date = date
        self.rate = max(rate, 0)
        self.length = max(length, 0)
    }

    public func place(at date: Date) -> TimeInterval {
        min(max(reached(at: date), 0), length)
    }

    public func timeToStart(at date: Date) -> TimeInterval {
        rate > 0 ? max(-reached(at: date), 0) / rate : 0
    }

    public func fraction(at date: Date) -> Double {
        length > 0 ? place(at: date) / length : 0
    }

    public func timeLeft(at date: Date) -> TimeInterval? {
        guard rate > 0, length > 0 else { return nil }
        let left = (length - place(at: date)) / rate
        return left > 0 ? left : nil
    }

    public func nextSecond(after date: Date) -> Date? {
        guard timeLeft(at: date) != nil else { return nil }
        let place = place(at: date)
        let seconds = max((Self.shortestWait * rate).rounded(.up), 1)
        return date.addingTimeInterval((place.rounded(.down) + seconds - place) / rate + Self.margin)
    }

    private func reached(at date: Date) -> TimeInterval {
        elapsed + (rate > 0 ? date.timeIntervalSince(self.date) * rate : 0)
    }
}
