import Defaults
import SakinaKit
import SwiftUI

struct OverviewView: View {
    private static let cardsHeight: CGFloat = 112

    let services: PlannerServices
    let dayState: DayNotchState
    let onScrollAreaHover: (Bool) -> Void
    let open: (DayPage) -> Void

    private var worship: WorshipServices { .shared }

    var body: some View {
        let today = worship.today
        let day = min(dayState.pastDay ?? today, today)
        DayHistoryReader(day: day, today: today, services: services) { firstDay, history, isSaving in
            VStack(spacing: 6) {
                OverviewClock(
                    day: day, now: services.now, timeText: services.timeText, isToday: day == today,
                    hasEarlierDay: firstDay.map { $0 < day } ?? false, isSaving: isSaving,
                    show: show, returnToToday: returnToToday
                )
                ZStack {
                    if day == today {
                        TodayCards(
                            services: services, dayState: dayState, day: day, refresh: refresh, open: open
                        )
                    } else if let history {
                        HistoryView(
                            history: history, text: services.timeText, onScrollAreaHover: onScrollAreaHover
                        )
                        .id(day)
                    } else {
                        Color.clear
                    }
                }
                .frame(height: Self.cardsHeight)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear(perform: refresh)
        .onDisappear(perform: dayState.leaveHistory)
    }

    private func refresh() {
        worship.refresh()
        services.refresh()
    }

    private func show(_ day: WorshipDay) {
        refresh()
        dayState.showPast(day, today: worship.today)
    }

    private func returnToToday() {
        refresh()
        dayState.leaveHistory()
    }
}

private struct TodayCards: View {
    let services: PlannerServices
    let dayState: DayNotchState
    let day: WorshipDay
    let refresh: () -> Void
    let open: (DayPage) -> Void

    var body: some View {
        VStack(spacing: 6) {
            CardRow(shares: [1.35, 1]) {
                TaskSummary(services: services, open: openPage)
                PrayerSummary()
            }
            .frame(height: 57)
            CardRow(shares: [1.15, 1, 1]) {
                HabitSummary(services: services, day: day, open: openPage)
                FocusSummary(services: services, day: day, open: openPage)
                PlayingSection()
            }
            .frame(height: 49)
        }
        .redrawsSummaries(services: services, refresh: refresh)
    }

    private func openPage(_ page: DayPage) {
        dayState.prepare(for: page)
        open(page)
    }
}

extension View {
    func redrawsSummaries(services: PlannerServices, refresh: @escaping () -> Void) -> some View {
        modifier(SummaryRedraw(services: services, refresh: refresh))
    }
}

private struct SummaryRedraw: ViewModifier {
    let services: PlannerServices
    let refresh: () -> Void

    func body(content: Content) -> some View {
        let nextRedraw = min(services.nextMinute, WorshipServices.shared.nextPrayer?.time ?? .distantFuture)
        content.task(id: nextRedraw) {
            guard (try? await services.wait(until: nextRedraw)) != nil else { return }
            refresh()
        }
    }
}

private extension WorshipServices {
    var nextPrayer: PrayerEvent? {
        configuration?.scheduler.next(after: now)
    }
}

struct TaskSummary: View {
    let services: PlannerServices
    let open: (DayPage) -> Void

    var body: some View {
        TaskSection(
            card: TaskCard(
                services.store.shownTasks(on: services.today, at: services.now, in: services.calendar),
                at: services.now, in: services.calendar
            ),
            isRead: services.store.hasReadTasks(on: services.today), text: services.timeText
        ) { open(.tasks) }
    }
}

struct PrayerSummary: View {
    private var worship: WorshipServices { .shared }

    var body: some View {
        PrayerSection(next: worship.nextPrayer, worship: worship)
    }
}

struct HabitSummary: View {
    let services: PlannerServices
    let day: WorshipDay
    let open: (DayPage) -> Void

    var body: some View {
        let habits = services.store.habits(on: day)
        let marked = services.store.markedHabits(on: day)
        HabitSection(
            habits: habits, marked: marked, isRead: services.store.hasReadHabits(on: day), text: services.timeText,
            open: { open(.habits) }, toggle: toggle
        )
    }

    private func toggle(_ id: Habit.ID) {
        WorshipServices.shared.refresh()
        services.store.toggleHabit(id, on: day, today: WorshipServices.shared.today)
    }
}

struct FocusSummary: View {
    let services: PlannerServices
    let day: WorshipDay
    let open: (DayPage) -> Void

    @Default(.focusGoalMinutes) private var goalMinutes

    var body: some View {
        let seconds = FocusController.shared.tracker.focusSeconds(on: day)
        let isRead = services.store.hasReadFocus(on: day)
        FocusSection(seconds: isRead ? seconds : nil, goal: goalMinutes * 60, text: services.timeText) {
            open(.focus)
        }
    }
}

private struct TaskSection: View {
    let card: TaskCard
    let isRead: Bool
    let text: PrayerTimeText
    let open: () -> Void

    var body: some View {
        switch card {
        case .running(let task, let remaining, let progress):
            content(task, status: String(localized: "Now · \(text.timeLeft(remaining)) left"), progress: progress)
        case .next(let task, let start):
            content(task, status: String(localized: "Next at \(text.shortTime(start))"), progress: nil)
        case .nothingLeft:
            if isRead {
                QuietLine(text: "No tasks left today.", action: open)
            } else {
                UnreadableLine(title: DayPage.tasks.title, action: open)
            }
        }
    }

    private func content(_ task: PlannedTask, status: String, progress: Double?) -> some View {
        OverviewCard(
            label: DayPage.tasks.title, value: String(localized: "\(task.name), \(status)"),
            isCurrent: progress != nil, action: open
        ) {
            CardCaption(text: status, tint: progress == nil ? .secondary : .readable(.sakinaGreen))
            Text(task.name)
                .fontWeight(.bold)
            if let progress {
                ProgressTrack(fraction: progress, tint: .sakinaGreen, height: 4)
                    .padding(.top, 5)
            }
        }
        .tooltip(task.name)
    }
}

private struct PrayerSection: View {
    let next: PrayerEvent?
    let worship: WorshipServices

    var body: some View {
        if let next {
            let text = worship.timeText
            let caption = String(localized: "overview.nextPrayer", defaultValue: "Next prayer")
            let prayer = "\(next.prayer.title) \(text.shortTime(next.time))"
            let minutes = Int((next.time.timeIntervalSince(worship.now) / 60).rounded(.up))
            OverviewCard(
                label: caption,
                value: String(
                    localized: "overview.prayer.spoken",
                    defaultValue: "\(prayer), \(text.length(minutes: minutes)) left"
                ),
                action: openTimes
            ) {
                CardCaption(text: caption)
                Text(prayer)
                    .fontWeight(.bold)
                PrayerCountdown(time: next.time, worship: worship)
            }
        } else if worship.configuration == nil {
            QuietLine(text: "Choose your city", action: SettingsNavigation.shared.showPrayerSettings)
        } else {
            QuietLine(
                text: "Prayer times aren't available for this location.",
                action: SettingsNavigation.shared.showPrayerSettings
            )
        }
    }

    private func openTimes() {
        Defaults[.worshipPage] = .times
        BoringViewCoordinator.shared.currentView = .prayer
    }
}

private struct PrayerCountdown: View {
    private static let redrawDelay: TimeInterval = 0.02

    let time: Date
    let worship: WorshipServices

    var body: some View {
        TimelineView(.periodic(from: nextSecond, by: 1)) { _ in
            Text(worship.timeText.countdown(time.timeIntervalSince(worship.currentDate())))
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.look(.accent))
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private var nextSecond: Date {
        let wait = time.timeIntervalSince(worship.currentDate())
        return .now.addingTimeInterval(wait - wait.rounded(.down) + Self.redrawDelay)
    }
}

private struct HabitSection: View {
    private static let mostCircles = 6

    let habits: [Habit]
    let marked: Set<Habit.ID>
    let isRead: Bool
    let text: PrayerTimeText
    let open: () -> Void
    let toggle: (Habit.ID) -> Void

    var body: some View {
        if !isRead, marked.isDisjoint(with: habits.map(\.id)) {
            UnreadableText(title: DayPage.habits.title)
                .placedAsQuietPart()
        } else if habits.isEmpty {
            QuietLine(text: "No habits yet.", action: SettingsNavigation.shared.showDaySettings)
        } else {
            OverviewCard(
                label: DayPage.habits.title,
                value: text.progress(habits.count { marked.contains($0.id) }, of: habits.count),
                action: open
            ) {}
            .accessibilitySortPriority(1)
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 7) {
                    CardCaption(text: DayPage.habits.title)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    circles
                }
                .padding(.horizontal, CardMetrics.padding)
                .lookInk(on: .card)
            }
            .accessibilityElement(children: .contain)
        }
    }

    private var circles: some View {
        HStack(spacing: 6) {
            ForEach(habits.prefix(Self.mostCircles)) { habit in
                HabitCircle(habit: habit, isDone: marked.contains(habit.id)) { toggle(habit.id) }
            }
            if habits.count > Self.mostCircles {
                Text((habits.count - Self.mostCircles).formatted(
                    .number.sign(strategy: .always()).locale(text.locale)
                ))
                    .font(.system(size: 11))
                    .foregroundStyle(.look(.secondary))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .lineLimit(1)
    }
}

private struct FocusSection: View {
    let seconds: Int?
    let goal: Int
    let text: PrayerTimeText
    let open: () -> Void

    var body: some View {
        if let seconds {
            let progress = String(localized: "\(text.timeSpent(seconds)) of \(text.timeSpent(goal))")
            OverviewCard(label: DayPage.focus.title, value: progress, action: open) {
                CardCaption(text: DayPage.focus.title)
                Text(progress)
                    .monospacedDigit()
                ProgressTrack(fraction: Double(seconds) / Double(max(goal, 1)), tint: .focusOrange, height: 4)
                    .padding(.top, 5)
            }
        } else {
            UnreadableLine(title: DayPage.focus.title, action: open)
        }
    }
}

private struct PlayingSection: View {
    @ObservedObject private var music = MusicManager.shared

    var body: some View {
        let name = music.songTitle.isEmpty ? music.artistName : music.songTitle
        if music.isPlaying || music.isConnecting, !name.isEmpty {
            let caption = String(localized: "Now playing")
            OverviewCard(label: caption, value: name, action: openHome) {
                HStack(spacing: 8) {
                    Image(nsImage: music.albumArt)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 20, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    VStack(alignment: .leading, spacing: 0) {
                        CardCaption(text: caption)
                        Text(name)
                    }
                }
            }
            .tooltip(name)
        } else {
            QuietLine(text: "Nothing is playing.", action: openHome)
        }
    }

    private func openHome() {
        BoringViewCoordinator.shared.currentView = .home
    }
}
