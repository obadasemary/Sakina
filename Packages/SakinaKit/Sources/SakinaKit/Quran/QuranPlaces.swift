import Foundation

public struct QuranPlaces: Equatable, Codable, Sendable {
    public struct Place: Equatable, Codable, Sendable {
        public let seconds: TimeInterval
        public let verse: Int?
        public let date: Date
    }

    private static let edge: TimeInterval = 5
    private static let endMargin: TimeInterval = 10

    private var places: [String: Place] = [:]

    public init() {}

    public static func seekTarget(
        for place: TimeInterval, from current: TimeInterval, length: TimeInterval
    ) -> TimeInterval {
        let end = length - min(endMargin, length / 10)
        return min(max(place, 0), max(end, min(current, length)))
    }

    public static func isPastTheEnd(_ place: TimeInterval, startedAt start: TimeInterval) -> Bool {
        place - start > 1
    }

    public subscript(item: QuranItem) -> Place? {
        guard case .surah(let id, let number) = item, let place = Self.key(of: item).flatMap({ places[$0] }) else {
            return nil
        }
        let hasVerses = Recitations.reciters.first { $0.id == id }?.hasVerses(inSurah: number) == true
        return hasVerses ? place : Place(seconds: place.seconds, verse: nil, date: place.date)
    }

    public var last: QuranItem? {
        places.sorted { $0.value.date > $1.value.date }.lazy.compactMap { Self.item(of: $0.key) }.first
    }

    public mutating func save(
        _ seconds: TimeInterval, verse: Int?, of item: QuranItem, length: TimeInterval, at date: Date
    ) {
        guard let key = Self.key(of: item), seconds.isFinite else { return }
        let isInside = seconds >= Self.edge && (length <= 0 || seconds <= length - Self.edge)
        places[key] = isInside ? Place(seconds: seconds, verse: verse, date: date) : nil
    }

    public mutating func forget(_ item: QuranItem) {
        if let key = Self.key(of: item) { places[key] = nil }
    }

    private static func key(of item: QuranItem) -> String? {
        guard case .surah(let reciter, let number) = item else { return nil }
        return "\(reciter) \(number)"
    }

    private static func item(of key: String) -> QuranItem? {
        let parts = key.split(separator: " ")
        guard parts.count == 2, let number = Int(parts[1]), (1...QuranPages.surahNames.count).contains(number),
              let reciter = Recitations.reciters.first(where: { $0.id == parts[0] })
        else { return nil }
        return .surah(reciter: reciter.id, number: number)
    }
}
