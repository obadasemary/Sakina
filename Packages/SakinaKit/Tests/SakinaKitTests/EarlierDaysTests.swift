import Testing
@testable import SakinaKit

struct EarlierDaysTests {
    private let today = WorshipDay(id: "2027-01-15")
    private var yesterday: WorshipDay { today.adding(-1) }

    @Test func opensOnYesterday() {
        let days = EarlierDays(chosen: nil, today: today)
        #expect(days.shown == yesterday)
        #expect(!days.hasNext)
    }

    @Test func arrowsStopAtTheFirstDayAndAtYesterday() {
        let first = today.adding(-3)
        let onYesterday = EarlierDays(chosen: nil, today: today)
        #expect(onYesterday.hasPrevious(firstDay: first))
        let between = EarlierDays(chosen: today.adding(-2), today: today)
        #expect(between.hasPrevious(firstDay: first) && between.hasNext)
        let onFirst = EarlierDays(chosen: first, today: today)
        #expect(!onFirst.hasPrevious(firstDay: first) && onFirst.hasNext)
    }

    @Test(arguments: [0, -1])
    func withoutEarlierDaysNoArrowWorks(first: Int) {
        let days = EarlierDays(chosen: nil, today: today)
        #expect(days.shown == yesterday)
        #expect(!days.hasPrevious(firstDay: today.adding(first)) && !days.hasNext)
        #expect(!days.hasPrevious(firstDay: nil))
    }

    @Test func returningToYesterdayFollowsTheNextDayChange() {
        let days = EarlierDays(chosen: today.adding(-2), today: today)
        let chosen = days.choice(yesterday)
        #expect(chosen == nil)
        #expect(EarlierDays(chosen: chosen, today: today.adding(1)).shown == today)
    }

    @Test func anOlderDayStaysWhenTheDayChanges() {
        let older = today.adding(-2)
        let chosen = EarlierDays(chosen: nil, today: today).choice(older)
        #expect(chosen == older)
        #expect(EarlierDays(chosen: chosen, today: today.adding(1)).shown == older)
    }

    @Test func aDayThatIsNotOverIsNeverShown() {
        #expect(EarlierDays(chosen: today, today: today).shown == yesterday)
        #expect(EarlierDays(chosen: nil, today: today).choice(today) == nil)
    }
}
