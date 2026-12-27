import Foundation
@testable import SakinaKit
import Testing

struct QuranPlacesTests {
    private let cow = QuranItem.surah(reciter: "mahmoud-husary/r1", number: 2)
    private let mulk = QuranItem.surah(reciter: "mahmoud-husary/r1", number: 67)
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func eachSurahKeepsItsOwnPlace() {
        var places = QuranPlaces()
        places.save(4000, verse: 142, of: cow, length: 9000, at: start)
        places.save(60, verse: nil, of: mulk, length: 673, at: start)
        #expect(places[cow] == QuranPlaces.Place(seconds: 4000, verse: 142, date: start))
        #expect(places[mulk] == QuranPlaces.Place(seconds: 60, verse: nil, date: start))
    }

    @Test func eachReciterKeepsTheirOwnPlace() {
        var places = QuranPlaces()
        places.save(4000, verse: 142, of: cow, length: 9000, at: start)
        #expect(places[.surah(reciter: Recitations.reciters[1].id, number: 2)] == nil)
    }

    @Test func aStationHasNoPlace() {
        var places = QuranPlaces()
        places.save(400, verse: nil, of: .station("cairo"), length: 0, at: start)
        #expect(places == QuranPlaces())
    }

    @Test(arguments: [(4.9, false), (5, true), (668, true), (668.1, false), (700, false)])
    func theFirstAndLastSecondsAreNotAPlace(seconds: TimeInterval, isKept: Bool) {
        var places = QuranPlaces()
        places.save(300, verse: 10, of: mulk, length: 673, at: start)
        places.save(seconds, verse: 1, of: mulk, length: 673, at: start)
        #expect(places[mulk]?.seconds == (isKept ? seconds : nil))
    }

    @Test(arguments: [TimeInterval.nan, .infinity])
    func aPlaceThatIsNotANumberKeepsTheOneBefore(seconds: TimeInterval) {
        var places = QuranPlaces()
        places.save(300, verse: 10, of: mulk, length: 673, at: start)
        places.save(seconds, verse: 1, of: mulk, length: 673, at: start)
        #expect(places[mulk]?.seconds == 300)
    }

    @Test func anUnknownLengthKeepsThePlace() {
        var places = QuranPlaces()
        places.save(300, verse: nil, of: mulk, length: 0, at: start)
        #expect(places[mulk]?.seconds == 300)
    }

    @Test func aForgottenSurahStartsFromTheBeginning() {
        var places = QuranPlaces()
        places.save(300, verse: 10, of: mulk, length: 673, at: start)
        places.forget(mulk)
        #expect(places[mulk] == nil)
        #expect(places.last == nil)
    }

    @Test func theLastSurahIsTheOneSavedLast() {
        var places = QuranPlaces()
        #expect(places.last == nil)
        places.save(300, verse: 10, of: mulk, length: 673, at: start + 10)
        places.save(4000, verse: 142, of: cow, length: 9000, at: start)
        #expect(places.last == mulk)
        places.save(4100, verse: 143, of: cow, length: 9000, at: start + 20)
        #expect(places.last == cow)
    }

    @Test func aReciterWhoLeftTheListIsNotOffered() {
        var places = QuranPlaces()
        places.save(300, verse: 10, of: mulk, length: 673, at: start)
        places.save(300, verse: 10, of: .surah(reciter: "someone/else", number: 2), length: 9000, at: start + 10)
        #expect(places.last == mulk)
    }

    @Test func placesSurviveBeingStored() throws {
        var places = QuranPlaces()
        places.save(4000.25, verse: 142, of: cow, length: 9000, at: start)
        places.save(60, verse: nil, of: mulk, length: 673, at: start + 10)
        let stored = try JSONEncoder().encode(places)
        #expect(try JSONDecoder().decode(QuranPlaces.self, from: stored) == places)
    }

    @Test func theStoredFormStays() throws {
        let stored = Data(#"{"places":{"mahmoud-husary/r1 2":{"seconds":4000,"verse":142,"date":0}}}"#.utf8)
        let places = try JSONDecoder().decode(QuranPlaces.self, from: stored)
        #expect(places[cow] == QuranPlaces.Place(seconds: 4000, verse: 142, date: start))
        #expect(places.last == cow)
    }
}
