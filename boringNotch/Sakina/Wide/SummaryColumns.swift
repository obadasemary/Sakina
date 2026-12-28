import Defaults
import SakinaKit
import SwiftUI

struct UpNextColumn: View {
    let services: PlannerServices
    let dayState: DayNotchState

    var body: some View {
        SummaryColumn(services: services) {
            PrayerSummary()
            TaskSummary(services: services, open: dayState.openFromHome)
        }
    }
}

struct HabitsAndFocusColumn: View {
    let services: PlannerServices
    let dayState: DayNotchState

    var body: some View {
        let day = WorshipServices.shared.today
        SummaryColumn(services: services) {
            HabitSummary(services: services, day: day, open: dayState.openFromHome)
            FocusSummary(services: services, day: day, open: dayState.openFromHome)
        }
    }
}

private struct SummaryColumn<Cards: View>: View {
    private static var cardHeight: CGFloat { 57 }

    let services: PlannerServices
    @ViewBuilder let cards: Cards

    var body: some View {
        VStack(spacing: CardMetrics.spacing) {
            Group { cards }
                .frame(height: Self.cardHeight)
        }
        .frame(maxHeight: .infinity)
        .redrawsSummaries(services: services, refresh: refresh)
        .onAppear(perform: refresh)
    }

    private func refresh() {
        WorshipServices.shared.refresh()
        services.refresh()
    }
}

private extension DayNotchState {
    func openFromHome(_ page: DayPage) {
        prepare(for: page)
        Defaults[.dayPage] = page
        BoringViewCoordinator.shared.currentView = .today
    }
}
