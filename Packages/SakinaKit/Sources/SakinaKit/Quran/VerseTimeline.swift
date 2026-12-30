import Foundation

public struct VerseTimeline: Equatable, Sendable {
    public enum Line: Equatable, Sendable {
        case surahName, basmalah, verse(Int)
    }

    private static let closingPause: TimeInterval = 1.5

    private let entries: [TimedVerse]
    private let stops: [TimeInterval]

    public init?(reciter: Reciter.ID, surah: Int, audioLength: TimeInterval) {
        guard let entries = Recitations.timing(reciter: reciter, surah: surah),
              let reciter = Recitations.reciters.first(where: { $0.id == reciter }),
              reciter.isLength(audioLength, ofSurah: surah)
        else { return nil }
        self.init(entries: entries)
    }

    public init?(reciter: Reciter.ID, surah: Int, audioSize: Int?, audioLength: TimeInterval?) {
        guard let audioSize else {
            guard let audioLength else { return nil }
            self.init(reciter: reciter, surah: surah, audioLength: audioLength)
            return
        }
        guard let entries = Recitations.timing(reciter: reciter, surah: surah),
              Recitations.reciters.first(where: { $0.id == reciter })?.isSize(audioSize, ofSurah: surah) == true
        else { return nil }
        self.init(entries: entries)
    }

    public init(entries: [TimedVerse]) {
        self.entries = entries
        stops = entries.indices
            .filter { $0 == 0 || entries[$0].verse != entries[$0 - 1].verse }
            .map { entries[$0].start }
    }

    public func line(at time: TimeInterval) -> Line {
        guard let index = index(at: time), let closing, time < closing else { return .surahName }
        switch entries[index].verse {
        case ..<0: return .surahName
        case 0: return .basmalah
        case let number: return .verse(number)
        }
    }

    public func progress(at time: TimeInterval) -> Double {
        guard let index = index(at: time) else { return 0 }
        let entry = entries[index]
        return min((time - entry.start) / (entry.end - entry.start), 1)
    }

    public func time(ofProgress progress: Double, at time: TimeInterval) -> TimeInterval {
        guard let index = index(at: time) else { return time }
        let entry = entries[index]
        return entry.start + progress * (entry.end - entry.start)
    }

    public func nextChange(after time: TimeInterval) -> TimeInterval? {
        let next = index(at: time).map { $0 + 1 } ?? 0
        guard next == entries.count else { return entries[next].start }
        return closing.flatMap { $0 > time ? $0 : nil }
    }

    public func startOfPreviousVerse(at time: TimeInterval) -> TimeInterval {
        let begun = stops.prefix { $0 <= time }
        guard let current = begun.last else { return 0 }
        return time - current > 3 ? current : begun.dropLast().last ?? 0
    }

    public func startOfNextVerse(at time: TimeInterval) -> TimeInterval? {
        stops.first { $0 > time }
    }

    public func start(ofVerse verse: Int) -> TimeInterval? {
        verse > 0 ? entries.first { $0.verse == verse }?.start : nil
    }

    public func text(of line: Line, surah: Int, in text: QuranText) -> String? {
        guard (1...text.surahCount).contains(surah) else { return nil }
        switch line {
        case .surahName:
            return nil
        case .basmalah:
            return text.basmalah(of: surah)
        case .verse(let number):
            guard (1...text.verseCount(of: surah)).contains(number) else { return nil }
            return entries.contains { $0.verse == 0 }
                ? text.verseWithoutBasmalah(number, of: surah)
                : text.verse(number, of: surah)
        }
    }

    private var closing: TimeInterval? {
        entries.last.map { $0.end + Self.closingPause }
    }

    private func index(at time: TimeInterval) -> Int? {
        var low = 0
        var high = entries.count
        while low < high {
            let middle = (low + high) / 2
            if entries[middle].start <= time {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? low - 1 : nil
    }
}
