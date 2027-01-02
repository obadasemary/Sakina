import Foundation
import ReopenKit
import Testing

struct ReopenPolicyTests {
    private static let session = "boot-1/100"
    private let start = Date(timeIntervalSinceReferenceDate: 820_000_000)

    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    private func policy(
        _ saved: ReopenRecord? = nil, session: String = session, running: [Int32: TimeInterval] = [:],
        now: TimeInterval = 0
    ) -> ReopenPolicy {
        ReopenPolicy(saved: saved, session: session, running: running.mapValues(at), now: at(now))
    }

    private func wait(_ policy: ReopenPolicy, from seconds: TimeInterval) -> TimeInterval? {
        policy.nextAttempt?.timeIntervalSince(at(seconds))
    }

    @Test func loggingInDoesNotOpenSakina() {
        #expect(policy().nextAttempt == nil)
    }

    @Test func anEndWithoutAGoodbyeOpensSakina() {
        var policy = policy(running: [7: 0])
        #expect(policy.nextAttempt == nil)
        policy.update(running: [:], now: at(5000))
        #expect(wait(policy, from: 5000) == 3)
    }

    @Test func quittingKeepsSakinaClosed() {
        var policy = policy(running: [7: 0])
        policy.saidGoodbye(7)
        policy.update(running: [7: at(0)], now: at(5000))
        policy.update(running: [:], now: at(5001))
        #expect(policy.nextAttempt == nil)
    }

    @Test func aGoodbyeThatArrivesAfterTheEndStillCounts() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(5000))
        policy.saidGoodbye(7)
        #expect(policy.nextAttempt == nil)
    }

    @Test func aGoodbyeFromAnotherCopyAlsoKeepsSakinaClosed() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(5000))
        policy.saidGoodbye(8)
        policy.opened(8, forEndAt: at(5000), now: at(5001))
        policy.update(running: [:], now: at(5002))
        #expect(policy.nextAttempt == nil)
    }

    @Test func restartingFromTheMenuOpensNothing() {
        var policy = policy(running: [7: 0])
        policy.update(running: [7: at(0), 8: at(5000)], now: at(5000))
        policy.saidGoodbye(7)
        policy.update(running: [8: at(5000)], now: at(5001))
        #expect(policy.nextAttempt == nil)
        policy.update(running: [:], now: at(9000))
        #expect(wait(policy, from: 9000) == 3)
    }

    @Test func aSecondCopyThatIsOpenIsEnough() {
        var policy = policy(running: [7: 0, 8: 0])
        policy.update(running: [8: at(0)], now: at(5000))
        #expect(policy.nextAttempt == nil)
    }

    @Test func anUpdateThatOpensSakinaAgainIsLeftAlone() {
        var policy = policy(running: [7: 0])
        policy.saidGoodbye(7)
        policy.update(running: [:], now: at(5000))
        policy.update(running: [9: at(5002)], now: at(5002))
        #expect(policy.nextAttempt == nil)
    }

    @Test func openingByHandCancelsTheHelper() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(5000))
        policy.update(running: [9: at(5001)], now: at(5001))
        #expect(policy.nextAttempt == nil)
    }

    @Test func anEndWhileTheHelperWasAwayOpensSakina() {
        let before = policy(running: [7: 0])
        let after = policy(before.record, now: 5000)
        #expect(wait(after, from: 5000) == 3)
    }

    @Test func aWaitSurvivesTheHelper() {
        var before = policy(running: [7: 0])
        before.update(running: [:], now: at(5000))
        #expect(wait(policy(before.record, now: 5001), from: 5000) == 3)
    }

    @Test func aGoodbyeSurvivesTheHelper() {
        var before = policy(running: [7: 0])
        before.saidGoodbye(7)
        let during = policy(before.record, running: [7: 0], now: 10)
        #expect(policy(during.record, now: 20).nextAttempt == nil)
    }

    @Test(arguments: ["boot-2/100", "boot-1/101"])
    func aRecordFromAnotherLoginIsForgotten(session: String) {
        let before = policy(running: [7: 0])
        #expect(policy(before.record, session: session, now: 5000).nextAttempt == nil)
    }

    @Test func theRecordSurvivesSaving() throws {
        var policy = policy(running: [7: 0, 8: 0])
        policy.saidGoodbye(8)
        let data = try JSONEncoder().encode(policy.record)
        #expect(try JSONDecoder().decode(ReopenRecord.self, from: data) == policy.record)
    }

    @Test func aRefusedLaunchIsTriedAgainForADay() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(5000))
        var waits: [TimeInterval] = []
        var last = at(5000)
        while let next = policy.nextAttempt, waits.count < 1000 {
            waits.append(next.timeIntervalSince(last))
            last = next
            policy.attempted(now: next)
        }
        #expect(waits.prefix(7) == [3, 15, 60, 120, 300, 600, 600])
        #expect((86_400 - 600...86_400).contains(last.timeIntervalSince(at(5000))))
    }

    @Test func aCrashLoopStops() {
        var policy = policy(running: [1: 0])
        var now: TimeInterval = 5000
        var waits: [TimeInterval] = []
        for pid in Int32(2)...20 {
            policy.update(running: [:], now: at(now))
            guard let wait = wait(policy, from: now) else { break }
            waits.append(wait)
            now += wait
            policy.attempted(now: at(now))
            policy.update(running: [pid: at(now)], now: at(now))
            now += 30
        }
        #expect(waits == [3, 60, 300, 900, 3600])
        #expect(policy.nextAttempt == nil)
    }

    @Test func aSteadyRunClearsTheCount() {
        var policy = policy(running: [1: 0])
        policy.update(running: [:], now: at(60))
        policy.update(running: [2: at(63)], now: at(63))
        policy.update(running: [:], now: at(663))
        #expect(wait(policy, from: 663) == 3)
    }

    @Test func openingByHandAfterTheHelperStoppedStartsOver() {
        var policy = policy(running: [1: 0])
        for pid in Int32(2)...6 {
            policy.update(running: [:], now: at(Double(pid) * 10))
            policy.update(running: [pid: at(Double(pid) * 10)], now: at(Double(pid) * 10))
        }
        policy.update(running: [:], now: at(61))
        #expect(policy.nextAttempt == nil)
        policy.update(running: [30: at(100)], now: at(100))
        policy.update(running: [:], now: at(110))
        #expect(wait(policy, from: 110) == 3)
    }

    @Test func aSessionThatIsEndingOpensNothingForTenMinutes() {
        var policy = policy(running: [7: 0])
        policy.sessionIsEnding(now: at(5000))
        policy.update(running: [:], now: at(5001))
        #expect(wait(policy, from: 5000) == 600)
    }

    @Test func aSessionThatIsEndingHoldsAnOpeningThatWasPlanned() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(5000))
        policy.sessionIsEnding(now: at(5001))
        #expect(wait(policy, from: 5001) == 600)
    }

    @Test func aCancelledLogOutIsForgottenAfterTenMinutes() {
        var policy = policy(running: [7: 0])
        policy.sessionIsEnding(now: at(5000))
        policy.update(running: [:], now: at(5601))
        #expect(policy.nextAttempt != nil)
    }

    @Test func aQuitWhileTheHelperIsTurnedOffIsNotUndone() {
        var policy = policy(running: [7: 0])
        policy.helperIsStopping()
        let later = self.policy(policy.record, now: 5000)
        #expect(later.nextAttempt == nil)
    }

    @Test func turningTheHelperOffDropsAnOpeningThatWasPlanned() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(5000))
        policy.helperIsStopping()
        #expect(policy.nextAttempt == nil)
    }

    @Test func aLaunchThatEndsBeforeItIsSeenCountsTowardsTheLimit() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(1000))
        var now: TimeInterval = 1000
        var opened = 0
        while let wait = wait(policy, from: now), opened < 20 {
            now += wait
            let end = policy.attempted(now: at(now))
            policy.opened(Int32(100 + opened), forEndAt: end ?? start, now: at(now))
            policy.update(running: [:], now: at(now))
            opened += 1
        }
        #expect(opened == 5)
    }

    @Test func aLaunchReportedAfterItEndedIsNotCountedTwice() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(1000))
        policy.attempted(now: at(1003))
        policy.update(running: [8: at(1003)], now: at(1004))
        policy.update(running: [:], now: at(1005))
        policy.opened(8, forEndAt: at(1000), now: at(1006))
        policy.update(running: [:], now: at(1006))
        #expect(wait(policy, from: 1005) == 60)
    }

    @Test func aLaunchReportedLateLeavesThePlanForAnotherCopyAlone() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(1000))
        policy.attempted(now: at(1003))
        policy.update(running: [8: at(1003)], now: at(1004))
        policy.update(running: [:], now: at(1005))
        policy.update(running: [9: at(1006)], now: at(1006))
        policy.update(running: [:], now: at(1010))
        let planned = policy.nextAttempt
        policy.opened(8, forEndAt: at(1000), now: at(1011))
        policy.update(running: [:], now: at(1011))
        #expect(planned != nil)
        #expect(policy.nextAttempt == planned)
    }

    @Test func aMacThatSleptForDaysStillOpensSakinaOnce() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(1000))
        policy.update(running: [:], now: at(300_000))
        #expect(policy.nextAttempt != nil)
        policy.attempted(now: at(300_000))
        #expect(policy.nextAttempt == nil)
    }

    @Test func aLaunchThatIsAlreadySeenIsNotCountedTwice() {
        var policy = policy(running: [7: 0])
        policy.update(running: [:], now: at(1000))
        policy.attempted(now: at(1003))
        policy.update(running: [8: at(1003)], now: at(1004))
        policy.saidGoodbye(8)
        policy.opened(8, forEndAt: at(1000), now: at(1005))
        policy.update(running: [:], now: at(1006))
        #expect(policy.nextAttempt == nil)
    }
}
