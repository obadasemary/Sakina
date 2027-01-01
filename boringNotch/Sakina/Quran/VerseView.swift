import AppKit
import SakinaKit
import SwiftUI

struct VerseView: View {
    private let timeline: VerseTimeline
    private let surah: Int
    private let size: CGFloat
    private let color: LookStyle.Role
    private let alignment: TextAlignment
    private let showsSurahName: Bool
    private let scrollsByLine: Bool
    private let place: (Date) -> TimeInterval
    private let isPlaying: Bool
    private let rate: Double
    private let jump: Int
    private let onLineChange: (VerseTimeline.Line) -> Void
    private let onScrollAreaHover: (Bool) -> Void

    init(
        timeline: VerseTimeline, surah: Int, size: CGFloat, color: LookStyle.Role = .ink, alignment: TextAlignment = .center,
        showsSurahName: Bool = true, scrollsByLine: Bool = false, place: @escaping (Date) -> TimeInterval,
        isPlaying: Bool, rate: Double = 1, jump: Int, onLineChange: @escaping (VerseTimeline.Line) -> Void = { _ in },
        onScrollAreaHover: @escaping (Bool) -> Void = { _ in }
    ) {
        self.timeline = timeline
        self.surah = surah
        self.size = size
        self.color = color
        self.alignment = alignment
        self.showsSurahName = showsSurahName
        self.scrollsByLine = scrollsByLine
        self.place = place
        self.isPlaying = isPlaying
        self.rate = rate
        self.jump = jump
        self.onLineChange = onLineChange
        self.onScrollAreaHover = onScrollAreaHover
    }

    var body: some View {
        LineFollower(
            lines: timeline, place: place, isPlaying: isPlaying, rate: rate, jump: jump,
            nextChange: timeline.nextChange
        ) { now in
            let line = timeline.line(at: now)
            ZStack {
                if let text = timeline.text(of: line, surah: surah, in: .bundled) {
                    VerseText(
                        text: text, size: size, color: color, alignment: alignment, scrollsByLine: scrollsByLine,
                        timeline: timeline, place: place, isPlaying: isPlaying, rate: rate, jump: jump,
                        takeStart: timeline.time(ofProgress: 0, at: now), onScrollAreaHover: onScrollAreaHover
                    )
                    .id(text)
                } else if showsSurahName {
                    SurahTitle(surah: surah, size: size)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: line, initial: true) { onLineChange(line) }
        }
    }
}

struct SurahTitle: View {
    let surah: Int
    let size: CGFloat

    var body: some View {
        Text(QuranPages.surahNames[surah - 1].text(in: CityCatalog.language))
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(.look(.accent))
            .lineLimit(1)
    }
}

private struct VerseText: View {
    private struct Follow: Equatable {
        let isPlaying, isScrollable: Bool
        let rate: Double
        let jump: Int
        let takeStart: TimeInterval
    }

    private static let indicatorWidth: CGFloat = 12
    private static let edge: CGFloat = 2.5
    private static let wholeLineEdge: CGFloat = 1.5
    private static let scrollingLineSpacing = edge + wholeLineEdge

    let text: String
    let size: CGFloat
    let color: LookStyle.Role
    let alignment: TextAlignment
    let scrollsByLine: Bool
    let timeline: VerseTimeline
    let place: (Date) -> TimeInterval
    let isPlaying: Bool
    let rate: Double
    let jump: Int
    let takeStart: TimeInterval
    let onScrollAreaHover: (Bool) -> Void

    @Environment(\.isColumn) private var isColumn
    @Environment(\.isNarrowPage) private var isNarrow
    @State private var scroller = VerseScroller()
    @State private var isScrollable = false

    var body: some View {
        Color.clear
            .accessibilityElement()
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isStaticText)
            .overlay {
                ViewThatFits(in: .vertical) {
                    ForEach([8, 4, 0], id: \.self) { lineSpacing in
                        verse(size: size, lineSpacing: lineSpacing)
                            .padding(.vertical, lineSpacing / 2)
                    }
                    ScrollArea(
                        scrollsByDragging: true, fadesTop: !scrollsByLine && !isColumn, fadesBottom: isNarrow && scrollsByLine,
                        onOverflowChange: { isScrollable = $0 }
                    ) {
                        verse(size: scrollingSize, lineSpacing: Self.scrollingLineSpacing)
                            .padding(.horizontal, alignment == .center ? Self.indicatorWidth : 0)
                            .padding(.top, showsWholeLines ? Self.wholeLineEdge : Self.edge)
                            .padding(.bottom, Self.edge)
                            .background(VerseScroller.Anchor(
                                scroller: scroller, wholeLineHeight: showsWholeLines ? lineHeight : nil
                            ))
                    }
                    .scrollIndicators(alignment == .center ? .automatic : .hidden)
                    .modifier(WholeLinesArea(lineHeight: showsWholeLines ? lineHeight : nil))
                }
                .accessibilityHidden(true)
            }
            .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
            .onReceive(NotificationCenter.default.publisher(for: NSScrollView.didLiveScrollNotification)) {
                scroller.scrolledByHand($0.object as? NSScrollView)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSScrollView.didEndLiveScrollNotification)) {
                scroller.stoppedScrolling($0.object as? NSScrollView)
            }
            .onReceive(NotificationCenter.default.publisher(for: .scrollAreaDragged)) {
                scroller.scrolledByHand($0.object as? NSScrollView)
                scroller.stoppedScrolling($0.object as? NSScrollView)
            }
            .task(id: Follow(
                isPlaying: isPlaying, isScrollable: isScrollable, rate: rate, jump: jump, takeStart: takeStart
            )) {
                await follow()
            }
    }

    private var scrollingSize: CGFloat { size - 2 }

    private var showsWholeLines: Bool { isColumn && !scrollsByLine }

    private var lineHeight: CGFloat {
        NSLayoutManager().defaultLineHeight(for: .dhikr(size: scrollingSize)) + Self.scrollingLineSpacing
    }

    private func verse(size: CGFloat, lineSpacing: CGFloat) -> some View {
        Text(text)
            .font(.dhikr(size: size))
            .lineSpacing(lineSpacing)
            .foregroundStyle(.look(color))
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .center)
            .environment(\.layoutDirection, .rightToLeft)
    }

    private func follow() async {
        guard isScrollable else { return }
        let line = lineHeight
        let waits = showsWholeLines ? 0.1...1 : 1 / 60...TimeInterval.infinity
        while !Task.isCancelled {
            for _ in 0..<20 where !scroller.isReady {
                try? await Task.sleep(for: .milliseconds(50))
            }
            let now = place(.now)
            let step = scrollsByLine || NotchMotion.isReduced ? line : nil
            let progress = timeline.progress(at: now)
            let change = showsWholeLines
                ? scroller.follow(progress, lineHeight: line)
                : scroller.follow(progress, by: step)
            guard let next = change, isPlaying else { return }
            let wait = (timeline.time(ofProgress: next, at: now) - now) / rate
            try? await Task.sleep(for: .seconds(min(max(wait, waits.lowerBound), waits.upperBound)))
        }
    }
}

private struct WholeLinesArea: ViewModifier {
    let lineHeight: CGFloat?

    func body(content: Content) -> some View {
        if let lineHeight {
            WholeLinesLayout(lineHeight: lineHeight) { content }
        } else {
            content
        }
    }
}

private struct WholeLinesLayout: Layout {
    let lineHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let lines = WholeLines.fitting(bounds.height, lineHeight: lineHeight)
        let height = min(CGFloat(lines) * lineHeight, bounds.height)
        for subview in subviews {
            subview.place(
                at: CGPoint(x: bounds.minX, y: bounds.minY + ((bounds.height - height) / 2).rounded()),
                proposal: ProposedViewSize(width: bounds.width, height: height)
            )
        }
    }
}

@MainActor
private final class VerseScroller {
    struct Anchor: NSViewRepresentable {
        let scroller: VerseScroller
        let wholeLineHeight: CGFloat?

        func makeCoordinator() -> WheelMonitor { WheelMonitor() }

        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            scroller.attach(to: view)
            context.coordinator.start { [weak scroller] in scroller?.wheelTurned($0) }
            return view
        }

        func updateNSView(_ nsView: NSView, context: Context) {
            scroller.anchor = nsView
            scroller.wholeLineHeight = wholeLineHeight
        }

        static func dismantleNSView(_ nsView: NSView, coordinator: WheelMonitor) {
            coordinator.stop()
        }
    }

    @MainActor
    final class WheelMonitor {
        private var monitor: Any?

        func start(_ report: @escaping (NSEvent) -> Void) {
            stop()
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) {
                report($0)
                return $0
            }
        }

        func stop() {
            monitor.map(NSEvent.removeMonitor)
            monitor = nil
        }
    }

    private static let arrival = 0.9
    private static let wheelReach: TimeInterval = 1
    private static let settlingDelay = Duration.milliseconds(300)
    private static let settlingSteps = 10

    private weak var anchor: NSView?
    private var lastWheel: TimeInterval?
    private var lastWrite: (offset: CGFloat, time: TimeInterval)?
    private var isMovedByHand = false
    private var wholeLineHeight: CGFloat?
    private var isPlainWheel = false
    private var settling: Task<Void, Never>?

    private func attach(to view: NSView) {
        anchor = view
        lastWheel = nil
        lastWrite = nil
    }

    var isReady: Bool {
        guard let scrollView = anchor?.enclosingScrollView, let document = scrollView.documentView else { return false }
        return document.frame.height > scrollView.contentView.bounds.height
    }

    func scrolledByHand(_ scrollView: NSScrollView?) {
        guard let scrollView, scrollView === anchor?.enclosingScrollView else { return }
        isMovedByHand = true
        settling?.cancel()
        if isPlainWheel { settleOnALine() }
    }

    func stoppedScrolling(_ scrollView: NSScrollView?) {
        if let scrollView, scrollView === anchor?.enclosingScrollView { settleOnALine() }
    }

    private func settleOnALine() {
        settling?.cancel()
        guard wholeLineHeight != nil else { return }
        settling = Task { [weak self] in
            repeat {
                try? await Task.sleep(for: Self.settlingDelay)
            } while !Task.isCancelled && NSEvent.pressedMouseButtons & 1 != 0
            if !Task.isCancelled { await self?.settle() }
        }
    }

    private func settle() async {
        guard let wholeLineHeight, let scrollView = anchor?.enclosingScrollView,
              let document = scrollView.documentView else { return }
        let clip = scrollView.contentView
        let end = document.frame.height - clip.bounds.height
        if wheelMoved(clip, end: end) { isMovedByHand = true }
        let offset = WholeLines.settled(clip.bounds.minY, lineHeight: wholeLineHeight, end: end)
        guard isMovedByHand, abs(offset - clip.bounds.minY) > 0.1 else { return }
        let start = clip.bounds.minY
        let steps = NotchMotion.isReduced ? 1 : Self.settlingSteps
        for step in 1...steps {
            let rest = 1 - CGFloat(step) / CGFloat(steps)
            clip.scroll(to: NSPoint(x: clip.bounds.minX, y: offset + (start - offset) * rest * rest))
            scrollView.reflectScrolledClipView(clip)
            try? await Task.sleep(for: .seconds(1 / 60.0))
            if Task.isCancelled { return }
        }
    }

    private func wheelTurned(_ event: NSEvent) {
        guard let scrollView = anchor?.enclosingScrollView, event.window === scrollView.window,
              event.scrollingDeltaY != 0,
              scrollView.bounds.contains(scrollView.convert(event.locationInWindow, from: nil)) else { return }
        lastWheel = ProcessInfo.processInfo.systemUptime
        isPlainWheel = event.phase.isEmpty && event.momentumPhase.isEmpty
        if isPlainWheel { settleOnALine() }
    }

    private func wheelMoved(_ clip: NSClipView, end: CGFloat) -> Bool {
        guard let lastWheel, let lastWrite else { return false }
        let expected = min(lastWrite.offset, max(end, 0))
        return lastWheel > lastWrite.time - Self.wheelReach && abs(clip.bounds.minY - expected) > 0.1
    }

    func follow(_ progress: Double, lineHeight: CGFloat) -> Double? {
        guard let (scrollView, end) = scrollArea() else { return nil }
        let visible = scrollView.contentView.bounds.height
        let lines = WholeLines(
            count: Int(((end + visible) / lineHeight).rounded()),
            visible: WholeLines.fitting(visible, lineHeight: lineHeight)
        )
        let first = lines.first(at: progress)
        let next = lines.nextChange(after: first)
        scroll(scrollView, to: next == nil ? end : CGFloat(first) * lineHeight)
        return next ?? 1
    }

    func follow(_ progress: Double, by line: CGFloat?) -> Double? {
        guard let (scrollView, end) = scrollArea() else { return nil }
        let step = line ?? 1 / (scrollView.window?.backingScaleFactor ?? 2)
        let steps = (min(progress / Self.arrival, 1) * end / step).rounded(.down)
        let hasArrived = progress >= Self.arrival
        scroll(scrollView, to: hasArrived ? end : steps * step)
        return hasArrived ? nil : min((steps + 1) * step / end, 1) * Self.arrival
    }

    private func scrollArea() -> (view: NSScrollView, end: CGFloat)? {
        guard let scrollView = anchor?.enclosingScrollView, let document = scrollView.documentView else { return nil }
        let end = document.frame.height - scrollView.contentView.bounds.height
        if wheelMoved(scrollView.contentView, end: end) { isMovedByHand = true }
        return !isMovedByHand && end > 0 ? (scrollView, end) : nil
    }

    private func scroll(_ scrollView: NSScrollView, to offset: CGFloat) {
        let clip = scrollView.contentView
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: offset))
        scrollView.reflectScrolledClipView(clip)
        lastWrite = (clip.bounds.minY, ProcessInfo.processInfo.systemUptime)
    }
}
