import SakinaKit
import SwiftUI

struct SeekBar: View {
    private struct Schedule: TimelineSchedule {
        let isRunning: Bool

        func entries(from start: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
            isRunning
                ? AnySequence(PeriodicTimelineSchedule(from: start, by: 1).entries(from: start, mode: mode))
                : AnySequence(CollectionOfOne(start))
        }
    }

    private static let thumb: CGFloat = 10
    private static let bubbleWidth: CGFloat = 130
    private static let endMargin: TimeInterval = 10

    let player: QuranPlayer
    let text: PrayerTimeText
    let jump: Int

    @Environment(\.layoutDirection) private var direction
    @Environment(\.look) private var look
    @State private var target: TimeInterval?
    @State private var holdsNotch = false
    @GestureState private var isDragging = false

    var body: some View {
        TimelineView(Schedule(isRunning: player.isAdvancing)) { _ in row }
            .onChange(of: isDragging) {
                if !isDragging { target = nil }
                holdNotch(isDragging)
            }
            .onDisappear { holdNotch(false) }
    }

    private var row: some View {
        let length = player.length
        let place = min(player.playedPlace, length)
        return HStack(spacing: 12) {
            Text(text.playbackTime(place))
            GeometryReader { track(fraction: length > 0 ? (target ?? place) / length : 0, width: $0.size.width) }
                .frame(height: 20)
            Text(text.playbackTime(length))
        }
        .font(.system(size: 10.5))
        .monospacedDigit()
        .foregroundStyle(.look(.secondary))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Place in the surah")
        .accessibilityValue(spoken(place, of: length))
        .accessibilityAdjustableAction { adjust($0, from: place, length: length) }
    }

    private func track(fraction: Double, width: CGFloat) -> some View {
        let travel = max(width - Self.thumb, 1)
        let offset = min(max(fraction, 0), 1) * travel
        return ProgressTrack(fraction: (offset + Self.thumb / 2) / max(width, 1), height: 4)
            .frame(maxHeight: .infinity)
            .overlay(alignment: .leading) {
                Circle()
                    .fill(.look(.accent))
                    .frame(width: Self.thumb, height: Self.thumb)
                    .opacity(player.canSeek ? 1 : 0)
                    .padding(.leading, offset)
            }
            .overlay(alignment: .topLeading) {
                if let target {
                    bubble(target)
                        .padding(.leading, min(max(offset + (Self.thumb - Self.bubbleWidth) / 2, 0), max(width - Self.bubbleWidth, 0)))
                        .offset(y: -24)
                }
            }
            .contentShape(Rectangle())
            .gesture(drag(travel: travel), including: player.canSeek ? .all : .none)
    }

    private func bubble(_ place: TimeInterval) -> some View {
        Text(label(of: place))
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.look(.ink))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .frame(width: Self.bubbleWidth, height: 22)
            .lookSurface(.control, in: Capsule())
            .background { IslandFill(palette: look, isSolid: true).clipShape(Capsule()) }
    }

    private func drag(travel: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { target = place(at: $0.location.x, travel: travel) }
            .onEnded {
                player.move(to: place(at: $0.location.x, travel: travel))
                target = nil
            }
    }

    private func place(at x: CGFloat, travel: CGFloat) -> TimeInterval {
        let fraction = min(max((x - Self.thumb / 2) / travel, 0), 1)
        let place = (direction == .rightToLeft ? 1 - fraction : fraction) * player.length
        return min(place, max(player.length - Self.endMargin, 0))
    }

    private func label(of place: TimeInterval) -> String {
        guard case .verse(let number) = player.timeline?.line(at: place) else { return text.playbackTime(place) }
        return "\(text.playbackTime(place)) · \(text.verse(number))"
    }

    private func spoken(_ place: TimeInterval, of length: TimeInterval) -> String {
        String(localized: "\(label(of: place)) of \(text.playbackTime(length))")
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection, from place: TimeInterval, length: TimeInterval) {
        let step = min(max(length / 20, 10), 60)
        switch direction {
        case .increment: player.move(to: min(place + step, max(length - step, place)))
        case .decrement: player.move(to: place - step)
        @unknown default: break
        }
    }

    private func holdNotch(_ holds: Bool) {
        guard holds != holdsNotch else { return }
        holdsNotch = holds
        holds ? SharingStateManager.shared.beginInteraction() : SharingStateManager.shared.endInteraction()
    }
}
