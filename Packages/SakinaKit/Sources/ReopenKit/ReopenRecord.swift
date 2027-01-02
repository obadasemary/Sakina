import Foundation

public struct ReopenRecord: Codable, Equatable, Sendable {
    struct Pending: Codable, Equatable, Sendable {
        var process: Int32
        var since: Date
        var next: Date
        var attempts = 0
    }

    let session: String
    var watched: [Int32: Date] = [:]
    var leaving: Set<Int32> = []
    var pending: Pending?
    var reopenings = 0
}
