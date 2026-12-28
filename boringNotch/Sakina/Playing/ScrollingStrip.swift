import AppKit
import SwiftUI

struct ScrollingStrip<Content: View>: NSViewRepresentable {
    let content: Content
    let motion: StripMotion

    @Environment(\.self) private var environment

    func makeNSView(context: Context) -> ScrollingStripView {
        ScrollingStripView(content: hosted, motion: motion)
    }

    func updateNSView(_ view: ScrollingStripView, context: Context) {
        withTransaction(context.transaction) {
            view.show(hosted, motion: motion)
        }
    }

    private var hosted: AnyView {
        AnyView(content.fixedSize().environment(\.self, environment))
    }
}

struct StripMotion: Equatable {
    let text: String
    let distance: CGFloat
    let speed: CGFloat
    let pause: TimeInterval
    let movesRight: Bool

    var animation: CAAnimation {
        let travel = distance / speed
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.values = [0, 0, movesRight ? distance : -distance]
        animation.keyTimes = [0, NSNumber(value: pause / (pause + travel)), 1]
        animation.duration = pause + travel
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        return animation
    }
}

final class ScrollingStripView: NSView {
    private static let key = "scroll"

    private let strip = NSView()
    private let host: NSHostingView<AnyView>
    private var motion: StripMotion

    init(content: AnyView, motion: StripMotion) {
        host = NSHostingView(rootView: content)
        self.motion = motion
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        strip.wantsLayer = true
        strip.addSubview(host)
        addSubview(strip)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(_ content: AnyView, motion: StripMotion) {
        host.rootView = content
        needsLayout = true
        let isNew = motion != self.motion
        self.motion = motion
        scroll(again: isNew)
    }

    override func layout() {
        super.layout()
        let size = host.fittingSize
        strip.frame = NSRect(
            x: motion.movesRight ? bounds.width - size.width : 0, y: bounds.height - size.height,
            width: size.width, height: size.height
        )
        host.frame = strip.bounds
        scroll(again: false)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        scroll(again: true)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private func scroll(again: Bool) {
        guard window != nil, let layer = strip.layer else { return }
        guard again || layer.animation(forKey: Self.key) == nil else { return }
        layer.add(motion.animation, forKey: Self.key)
    }
}
