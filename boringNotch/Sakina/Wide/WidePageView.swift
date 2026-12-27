import SakinaKit
import SwiftUI

struct WidePageView: View {
    let column: WideColumn

    @EnvironmentObject private var vm: BoringViewModel
    @Environment(WorshipNotchState.self) private var worshipState
    @Environment(DayNotchState.self) private var dayState

    private var worship: WorshipServices { .shared }
    private var planner: PlannerServices { .shared }

    var body: some View {
        switch column {
        case .times:
            PrayerTabView(services: worship)
        case .day:
            MyDayView(services: worship, onScrollAreaHover: reportScrollHover)
        case .adhkar:
            AdhkarView(services: worship, worshipState: worshipState, onScrollAreaHover: reportScrollHover)
        case .tasbeeh:
            TasbeehView(services: worship, openings: worshipState.openings)
        case .quran:
            QuranPageView(
                text: worship.timeText, openings: worshipState.openings, onScrollAreaHover: reportScrollHover
            )
        case .tasks:
            TasksView(services: planner, dayState: dayState, onScrollAreaHover: reportScrollHover)
        case .focus:
            FocusView(services: planner, onScrollAreaHover: reportScrollHover)
        case .habits:
            HabitsView(services: planner, dayState: dayState, onScrollAreaHover: reportScrollHover)
        case .history:
            WideHistoryView(services: planner, dayState: dayState, onScrollAreaHover: reportScrollHover)
        case .clipboard:
            ClipboardPageView(onScrollAreaHover: reportScrollHover)
        case .system:
            SystemPageView()
        case .shortcuts:
            ShortcutsPageView(onScrollAreaHover: reportScrollHover)
        case .music, .clock, .upNext, .habitsAndFocus, .shelf:
            EmptyView()
        }
    }

    private func reportScrollHover(_ isHovering: Bool) {
        vm.setScrollHover(isHovering, in: .column(column))
    }
}

private enum WideOnlyPage: RailPage {
    case history

    var title: String { String(localized: "History") }
    var icon: String { "clock.arrow.circlepath" }
}

extension WideColumn: RailPage {
    var worshipPage: WorshipPage? { page as? WorshipPage }
    var dayPage: DayPage? { page as? DayPage }
    var toolsPage: ToolsPage? { page as? ToolsPage }

    var title: String { page?.title ?? "" }
    var icon: String { page?.icon ?? "" }

    private var page: (any RailPage)? {
        switch self {
        case .times: WorshipPage.times
        case .day: WorshipPage.day
        case .adhkar: WorshipPage.adhkar
        case .tasbeeh: WorshipPage.tasbeeh
        case .quran: WorshipPage.quran
        case .tasks: DayPage.tasks
        case .focus: DayPage.focus
        case .habits: DayPage.habits
        case .history: WideOnlyPage.history
        case .clipboard: ToolsPage.clipboard
        case .system: ToolsPage.system
        case .shortcuts: ToolsPage.shortcuts
        case .music, .clock, .upNext, .habitsAndFocus, .shelf: nil
        }
    }
}
