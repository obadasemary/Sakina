import Defaults
import SakinaKit
import SwiftUI

struct FocusView: View {
    private static let narrowSpacing: CGFloat = 16

    let services: PlannerServices
    let onScrollAreaHover: (Bool) -> Void

    @Environment(\.isNarrowPage) private var isNarrow
    @Environment(\.isColumn) private var isColumn
    @State private var isChoosingLength = false
    @Default(.focusMode) private var savedMode
    @Default(.focusLengths) private var savedLengths
    @Default(.focusTimerMinutes) private var timerMinutes

    private var controller: FocusController { .shared }
    private var worship: WorshipServices { .shared }

    var body: some View {
        let session = controller.tracker.session.flatMap { $0.isOver ? nil : $0 }
        let locked = session.flatMap { $0.phase == .waiting ? nil : $0 }
        let mode = locked?.mode.focusMode ?? savedMode
        let shown = mode == session?.mode.focusMode ? session : nil
        let picksLength = mode == .timer && locked == nil
        let ring = FocusRing(
            session: shown, mode: mode, idleSeconds: idleSeconds(mode, shown), text: services.timeText
        )
        let modes = HStack(spacing: 7) {
            FocusModePicker(mode: mode, isLocked: locked != nil) { savedMode = $0 }
            Spacer(minLength: 0)
            buttons(shown, mode: mode)
        }
        .pageHeader(height: 24)
        ZStack {
            if isNarrow {
                VStack(spacing: 6) {
                    modes
                    HStack(spacing: Self.narrowSpacing) {
                        ring
                        VStack(alignment: .leading, spacing: 5) {
                            detail(shown, picksLength: picksLength)
                            FocusProgressView(services: services)
                        }
                    }
                }
            } else {
                HStack(alignment: isColumn ? .top : .center, spacing: 18) {
                    ring
                    VStack(alignment: .leading, spacing: 9) {
                        modes
                        ZStack(alignment: .leading) {
                            detail(shown, picksLength: picksLength)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 22)
                        FocusProgressView(services: services)
                    }
                }
            }
        }
        .pageArea()
        .overlay {
            if isChoosingLength, isNarrow, picksLength {
                NotchMenu(
                    options: FocusLengthPicker.usualLengths, selection: timerMinutes,
                    title: { services.timeText.length(minutes: $0) },
                    insets: EdgeInsets(
                        top: 0, leading: FocusRing.size + Self.narrowSpacing, bottom: 0, trailing: 0
                    ),
                    rowHeight: 21,
                    onScrollAreaHover: onScrollAreaHover,
                    choose: {
                        timerMinutes = $0
                        isChoosingLength = false
                    },
                    close: { isChoosingLength = false }
                )
            }
        }
        .onChange(of: isNarrow && picksLength) { isChoosingLength = false }
        .onAppear { worship.refresh() }
    }

    @ViewBuilder
    private func detail(_ session: FocusSession?, picksLength: Bool) -> some View {
        if let name = session?.taskName {
            Text("For: \("\u{2068}\(name)\u{2069}")")
                .font(.system(size: 11))
                .foregroundStyle(.look(.secondary))
                .lineLimit(1)
                .help(name)
        } else if picksLength {
            FocusLengthPicker(minutes: $timerMinutes, text: services.timeText) { isChoosingLength = true }
        }
    }

    private func idleSeconds(_ mode: FocusMode, _ session: FocusSession?) -> TimeInterval {
        let minutes = switch (mode, session?.mode) {
        case (_, .pomodoro(let lengths)): lengths.focus
        case (.pomodoro, _): savedLengths.focus
        case (.timer, _): timerMinutes
        case (.stopwatch, _): 0
        }
        return TimeInterval(minutes * 60)
    }

    @ViewBuilder
    private func buttons(_ session: FocusSession?, mode: FocusMode) -> some View {
        if let session, session.phase != .waiting {
            if session.isPaused {
                NotchAlertButton(title: Text("Resume")) { controller.change { $0.resume() } }
            } else {
                NotchAlertButton(title: Text("Pause")) { controller.change { $0.pause() } }
            }
        } else {
            NotchAlertButton(title: Text("Start focus"), isProminent: true) { start(session, mode: mode) }
        }
        if session != nil {
            NotchAlertButton(title: Text("End")) { controller.change { $0.end() } }
        }
    }

    private func start(_ waiting: FocusSession?, mode: FocusMode) {
        switch mode {
        case .pomodoro where waiting != nil: controller.startNextFocus()
        case .pomodoro: controller.startFocus(for: nil)
        case .timer: controller.change { $0.start(.timer(minutes: timerMinutes), taskName: nil) }
        case .stopwatch: controller.change { $0.start(.stopwatch, taskName: nil) }
        }
    }
}

private struct FocusRing: View {
    static let size: CGFloat = 104
    private static let lineWidth: CGFloat = 6

    let session: FocusSession?
    let mode: FocusMode
    let idleSeconds: TimeInterval
    let text: PrayerTimeText

    @Environment(\.look) private var look

    var body: some View {
        FocusTicks(session: session) {
            let now = FocusController.shared.now
            ring(session.flatMap { $0.phase == .waiting ? nil : $0 }, at: now)
        }
        .frame(width: Self.size, height: Self.size)
    }

    private func ring(_ session: FocusSession?, at now: NotchMoment) -> some View {
        let time = text.playbackTime(session?.shownSeconds(at: now) ?? idleSeconds)
        return ZStack {
            Circle()
                .strokeBorder(.look(.fill(.control)), lineWidth: Self.lineWidth)
            Circle()
                .inset(by: Self.lineWidth / 2)
                .trim(from: 0, to: session?.shareLeft(at: now) ?? 0)
                .stroke(Color(look.on(track: look.fill(of: .control)).visible(.focusOrange)), lineWidth: Self.lineWidth)
                .rotationEffect(.degrees(-90))
                .environment(\.layoutDirection, .leftToRight)
            VStack(spacing: 0) {
                Text(time)
                    .font(.system(size: 23, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.look(.ink))
                    .minimumScaleFactor(0.6)
                    .environment(\.layoutDirection, .leftToRight)
                if let caption {
                    Text(caption)
                        .font(.system(size: 10))
                        .foregroundStyle(.look(.secondary))
                }
            }
            .lineLimit(1)
            .padding(.horizontal, Self.lineWidth + 8)
        }
        .opacity(session?.dimming ?? 1)
        .accessibilityElement()
        .accessibilityLabel(spokenName(of: session))
        .accessibilityValue(time)
        .accessibilityAddTraits(session?.isRunning == true ? [.isStaticText, .updatesFrequently] : .isStaticText)
    }

    private func spokenName(of session: FocusSession?) -> String {
        guard let caption else { return session?.spokenName ?? mode.title }
        return session?.spoken(caption) ?? caption
    }

    private var caption: String? {
        guard mode == .pomodoro else { return nil }
        return switch session?.phase {
        case .shortBreak: String(localized: "Break")
        case .longBreak: String(localized: "Long break")
        case .focus, .waiting, nil:
            String(localized: "Focus \(text.number(session?.round ?? 1)) of \(text.number(FocusSession.rounds))")
        }
    }
}

private struct FocusModePicker: View {
    let mode: FocusMode
    let isLocked: Bool
    let choose: (FocusMode) -> Void

    @Environment(\.isNarrowPage) private var isNarrow

    var body: some View {
        HStack(spacing: 0) {
            ForEach(FocusMode.allCases, id: \.self) { choice in
                let isChosen = choice == mode
                Button {
                    choose(choice)
                } label: {
                    Text(choice.title)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.look(isChosen ? .ink : .secondary))
                        .padding(.horizontal, isNarrow ? 8 : 11)
                        .frame(height: 20)
                        .lookSurface(isChosen ? .control : nil, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isLocked && !isChosen)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .lineLimit(1)
        .fixedSize()
        .padding(2)
        .lookSurface(.card, in: Capsule())
    }
}

private struct FocusLengthPicker: View {
    static let usualLengths = [5, 10, 15, 25, 45, 60]
    private static let range = 1...180

    @Binding var minutes: Int
    let text: PrayerTimeText
    let showUsualLengths: () -> Void

    @Environment(\.isNarrowPage) private var isNarrow

    var body: some View {
        HStack(spacing: 5) {
            if isNarrow {
                Button(action: showUsualLengths) {
                    HStack(spacing: 4) {
                        Text("Usual lengths")
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .chip(isChosen: false)
                }
                .accessibilityLabel("Usual lengths")
                .accessibilityValue(text.length(minutes: minutes))
            } else {
                ForEach(Self.usualLengths, id: \.self) { length in
                    Button {
                        minutes = length
                    } label: {
                        Text(text.number(length))
                            .chip(isChosen: length == minutes)
                    }
                    .accessibilityLabel(text.length(minutes: length))
                    .accessibilityAddTraits(length == minutes ? .isSelected : [])
                }
            }
            Spacer(minLength: 0)
            stepButton("minus", label: "One minute less", by: -1)
            Text("\(text.number(minutes)) min")
                .monospacedDigit()
                .foregroundStyle(.look(.ink))
                .frame(width: 50)
                .accessibilityHidden(true)
            stepButton("plus", label: "One minute more", by: 1)
        }
        .font(.system(size: 11.5))
        .buttonStyle(.plain)
        .lineLimit(1)
    }

    private func stepButton(_ symbol: String, label: LocalizedStringKey, by step: Int) -> some View {
        Button {
            minutes = min(max(minutes + step, Self.range.lowerBound), Self.range.upperBound)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.look(.ink))
                .frame(width: 20, height: 20)
                .lookSurface(.control, in: Circle())
                .contentShape(Circle())
        }
        .buttonRepeatBehavior(.enabled)
        .disabled(!Self.range.contains(minutes + step))
        .accessibilityLabel(label)
        .accessibilityValue(text.length(minutes: minutes))
    }
}

private extension FocusSession {
    func shareLeft(at now: NotchMoment) -> Double {
        guard let remaining = remaining(at: now), let phaseLength, phaseLength > 0 else { return 1 }
        return min(max(remaining / phaseLength, 0), 1)
    }
}
