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
        case .clipboard:
            ClipboardPageView(onScrollAreaHover: reportScrollHover)
        case .system:
            SystemPageView()
        case .shortcuts:
            ShortcutsPageView(onScrollAreaHover: reportScrollHover)
        case .music, .clock, .upNext, .habitsAndFocus, .shelf, .history:
            EmptyView()
        }
    }

    private func reportScrollHover(_ isHovering: Bool) {
        vm.setScrollHover(isHovering, in: .column(column))
    }
}

extension WideColumn: RailPage {
    var worshipPage: WorshipPage? { WorshipPage(rawValue: rawValue) }
    var dayPage: DayPage? { DayPage(rawValue: rawValue) }
    var toolsPage: ToolsPage? { ToolsPage(rawValue: rawValue) }

    var title: String {
        worshipPage?.title ?? dayPage?.title ?? toolsPage?.title ?? ""
    }

    var icon: String {
        worshipPage?.icon ?? dayPage?.icon ?? toolsPage?.icon ?? ""
    }
}
