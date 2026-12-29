import Foundation

public enum SliderStep {
    public static let fraction = 1.0 / 16

    public static func seek(length: TimeInterval) -> TimeInterval {
        guard length.isFinite, length > 0 else { return 0 }
        return min(max(length / 20, 10), 60, length / 4)
    }

    public static func value(_ value: Double, movedBy step: Double, in range: ClosedRange<Double>) -> Double {
        min(max(value + step, range.lowerBound), range.upperBound)
    }
}
