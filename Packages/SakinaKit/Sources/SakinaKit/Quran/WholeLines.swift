import Foundation

public struct WholeLines: Equatable, Sendable {
    public let count: Int
    public let visible: Int

    public init(count: Int, visible: Int) {
        self.count = max(count, 1)
        self.visible = min(max(visible, 1), self.count)
    }

    public static func fitting(_ height: Double, lineHeight: Double) -> Int {
        guard height.isFinite, height > 0, lineHeight > 0 else { return 1 }
        return max(Int((height / lineHeight + 0.01).rounded(.down)), 1)
    }

    public static func settled(_ offset: Double, lineHeight: Double, end: Double) -> Double {
        min(max((offset / lineHeight).rounded() * lineHeight, 0), max(end, 0))
    }

    public func first(at progress: Double) -> Int {
        let first = Int((progress * Double(count) - lead).rounded(.down))
        return min(max(first, 0), count - visible)
    }

    public func nextChange(after first: Int) -> Double? {
        first < count - visible ? (Double(first + 1) + lead) / Double(count) : nil
    }

    private var lead: Double { Double(visible - 1) / 2 }
}
