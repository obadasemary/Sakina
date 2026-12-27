import Observation
import SakinaKit

@MainActor
@Observable
final class DayNotchState {
    private(set) var chosenDay: CivilDay?
    private(set) var pastDay: WorshipDay?
    private(set) var earlierDay: WorshipDay?
    var showsHistory = false
    var chosenHabit: Habit.ID?

    func show(_ day: CivilDay, today: CivilDay) {
        chosenDay = day == today ? nil : day
    }

    func showPast(_ day: WorshipDay, today: WorshipDay) {
        pastDay = day < today ? day : nil
    }

    func leaveHistory() {
        pastDay = nil
    }

    func showEarlier(_ day: WorshipDay, today: WorshipDay) {
        earlierDay = EarlierDays(chosen: earlierDay, today: today).choice(day)
    }

    func returnToYesterday() {
        earlierDay = nil
    }

    func returnToToday() {
        chosenDay = nil
        leaveHistory()
        returnToYesterday()
        showsHistory = false
    }
}
