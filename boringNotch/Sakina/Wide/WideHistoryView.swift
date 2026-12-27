import SakinaKit
import SwiftUI

struct WideHistoryView: View {
    let services: PlannerServices
    let dayState: DayNotchState
    let onScrollAreaHover: (Bool) -> Void

    @Environment(\.isNarrowPage) private var isNarrow

    private var worship: WorshipServices { .shared }

    var body: some View {
        let today = worship.today
        let days = EarlierDays(chosen: dayState.earlierDay, today: today)
        DayHistoryReader(day: days.shown, today: today, services: services) { firstDay, history, isSaving in
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    DayArrows(
                        day: days.shown, hasPrevious: days.hasPrevious(firstDay: firstDay), hasNext: days.hasNext,
                        show: show
                    )
                    HijriDayText(day: days.shown, format: isNarrow ? .short : .full)
                }
                .lineLimit(1)
                .pageHeader()
                if !isSaving {
                    NotSavingText()
                }
                ZStack {
                    if let history {
                        HistoryView(
                            history: history, text: services.timeText, onScrollAreaHover: onScrollAreaHover
                        )
                        .id(days.shown)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear(perform: refresh)
        .onDisappear(perform: dayState.returnToYesterday)
    }

    private func refresh() {
        worship.refresh()
        services.refresh()
    }

    private func show(_ day: WorshipDay) {
        refresh()
        dayState.showEarlier(day, today: worship.today)
    }
}
