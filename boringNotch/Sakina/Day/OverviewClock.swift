import Defaults
import SakinaKit
import SwiftUI

struct OverviewClock: View {
    let day: WorshipDay
    let now: Date
    let timeText: PrayerTimeText
    let isToday: Bool
    let hasEarlierDay: Bool
    let isSaving: Bool
    let show: (WorshipDay) -> Void
    let returnToToday: () -> Void

    var body: some View {
        HStack(spacing: 7) {
            DayArrows(day: day, hasPrevious: hasEarlierDay, hasNext: !isToday, show: show)
            if isSaving {
                HijriDayText(day: day)
            } else {
                NotSavingText()
            }
            Spacer(minLength: 0)
            if isToday {
                Text(timeText.shortTime(now))
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.look(.ink))
            } else {
                todayButton
            }
        }
        .lineLimit(1)
        .frame(height: 18)
    }

    private var todayButton: some View {
        Button(action: returnToToday) {
            Text("Today")
                .font(.system(size: 11))
                .foregroundStyle(.look(.ink))
                .padding(.horizontal, 10)
                .frame(height: 18)
                .lookSurface(.control, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct DayArrows: View {
    let day: WorshipDay
    let hasPrevious: Bool
    let hasNext: Bool
    let show: (WorshipDay) -> Void

    var body: some View {
        HStack(spacing: 7) {
            RoundArrow(symbol: "chevron.backward", label: "Previous day") { show(day.adding(-1)) }
                .disabled(!hasPrevious)
            Text(WorshipServices.shared.timeText.day(day))
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.look(.ink))
                .frame(minWidth: RoundArrow.dateWidth)
            RoundArrow(symbol: "chevron.forward", label: "Next day") { show(day.adding(1)) }
                .disabled(!hasNext)
        }
    }
}

struct HijriDayText: View {
    let day: WorshipDay
    var format = HijriDate.Format.full

    @Default(.hijriDayOffset) private var hijriDayOffset

    private var worship: WorshipServices { .shared }

    var body: some View {
        Text(HijriDate.string(
            for: day, timeZone: worship.timeZone, locale: worship.timeText.locale, dayOffset: hijriDayOffset,
            format: format
        ))
        .font(.system(size: 11))
        .foregroundStyle(.look(.secondary))
    }
}
