import SakinaKit
import SwiftUI

struct WidePageView: View {
    let column: WideColumn
    let albumArtNamespace: Namespace.ID

    @EnvironmentObject private var vm: BoringViewModel
    @Environment(WorshipNotchState.self) private var worshipState
    @Environment(DayNotchState.self) private var dayState

    private var worship: WorshipServices { .shared }
    private var planner: PlannerServices { .shared }

    var body: some View {
        switch column {
        case .music:
            MusicPlayerView(albumArtNamespace: albumArtNamespace)
        case .clock:
            HomeColumnView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .upNext:
            UpNextColumn(services: planner, dayState: dayState)
        case .habitsAndFocus:
            HabitsAndFocusColumn(services: planner, dayState: dayState)
        case .shelf:
            ShelfView()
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
        }
    }

    private func reportScrollHover(_ isHovering: Bool) {
        vm.setScrollHover(isHovering, in: .column(column))
    }
}

private enum WideOnlyPage: RailPage {
    case music, clock, upNext, habitsAndFocus, shelf, history

    var title: String {
        switch self {
        case .music: String(localized: "Music")
        case .clock: String(localized: "Clock")
        case .upNext: String(localized: "Up next")
        case .habitsAndFocus: String(localized: "Habits and focus")
        case .shelf: String(localized: "Shelf")
        case .history: String(localized: "History")
        }
    }

    var icon: String {
        switch self {
        case .music: "music.note"
        case .clock: "deskclock"
        case .upNext: "arrow.forward"
        case .habitsAndFocus: "square.grid.2x2"
        case .shelf: "tray"
        case .history: "clock.arrow.circlepath"
        }
    }
}

extension WideColumn: RailPage {
    var worshipPage: WorshipPage? { page as? WorshipPage }
    var dayPage: DayPage? { page as? DayPage }
    var toolsPage: ToolsPage? { page as? ToolsPage }

    var title: String { page.title }
    var icon: String { page.icon }

    private var page: any RailPage {
        switch self {
        case .music: WideOnlyPage.music
        case .clock: WideOnlyPage.clock
        case .upNext: WideOnlyPage.upNext
        case .habitsAndFocus: WideOnlyPage.habitsAndFocus
        case .shelf: WideOnlyPage.shelf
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
        }
    }
}
