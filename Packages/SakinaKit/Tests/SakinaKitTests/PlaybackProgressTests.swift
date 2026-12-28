import Foundation
import Testing
@testable import SakinaKit

struct PlaybackProgressTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1000)

    private func progress(_ elapsed: TimeInterval = 61.25, rate: Double = 1, length: TimeInterval = 240) -> PlaybackProgress {
        PlaybackProgress(elapsed: elapsed, at: start, rate: rate, length: length)
    }

    @Test func followsTheRate() {
        #expect(progress().place(at: start + 10) == 71.25)
        #expect(progress(rate: 2).place(at: start + 10) == 81.25)
        #expect(progress(60).fraction(at: start + 60) == 0.5)
    }

    @Test func staysStillWhenPaused() {
        let paused = progress(rate: 0)
        #expect(paused.place(at: start + 100) == 61.25)
        #expect(paused.timeLeft(at: start) == nil)
        #expect(paused.nextSecond(after: start) == nil)
        #expect(progress(rate: -1) == paused)
    }

    @Test func staysInsideTheTrack() {
        #expect(progress().place(at: start + 1000) == 240)
        #expect(progress().fraction(at: start + 1000) == 1)
        #expect(progress().place(at: start - 1000) == 0)
        #expect(progress().timeLeft(at: start + 1000) == nil)
        #expect(progress().nextSecond(after: start + 1000) == nil)
    }

    @Test func waitsAtTheStartAfterTheClockMovesBack() {
        #expect(progress(10).timeToStart(at: start - 60) == 50)
        #expect(progress(10, rate: 2).timeToStart(at: start - 60) == 55)
        #expect(progress(10).timeToStart(at: start) == 0)
        #expect(progress(10, rate: 0).timeToStart(at: start - 60) == 0)
        #expect(progress(10).timeLeft(at: start - 60) == 240)
    }

    @Test func anUnknownLengthShowsNothing() {
        #expect(progress(length: 0).fraction(at: start + 5) == 0)
        #expect(progress(length: 0).nextSecond(after: start) == nil)
    }

    @Test func timeLeftFollowsTheRate() {
        #expect(progress(200).timeLeft(at: start) == 40)
        #expect(progress(200, rate: 2).timeLeft(at: start + 10) == 10)
    }

    @Test(arguments: [0.5, 1, 1.25, 1.5, 2, 4])
    func ticksWhenTheShownSecondChangesAndNeverFast(rate: Double) throws {
        let progress = progress(rate: rate)
        var date = try #require(progress.nextSecond(after: start))
        for _ in 0..<20 {
            let shown = progress.place(at: date).rounded(.down)
            #expect(progress.place(at: date) - shown < 0.05)
            let next = try #require(progress.nextSecond(after: date))
            #expect(next.timeIntervalSince(date) > 0.45)
            #expect(progress.place(at: next).rounded(.down) == shown + max((rate / 2).rounded(.up), 1))
            date = next
        }
    }
}
