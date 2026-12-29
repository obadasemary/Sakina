import Foundation

public struct HelperRestarts: Sendable {
    private static let pauses: [Duration] = [.seconds(1), .seconds(5), .seconds(30), .seconds(120), .seconds(300)]
    private static let steadyRun: Duration = .seconds(60)

    private var stops = 0

    public init() {}

    public mutating func pause(afterRunning time: Duration) -> Duration? {
        if time >= Self.steadyRun { stops = 0 }
        guard stops < Self.pauses.count else { return nil }
        defer { stops += 1 }
        return Self.pauses[stops]
    }
}
