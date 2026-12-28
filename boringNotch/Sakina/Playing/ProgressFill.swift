import AppKit
import SakinaKit
import SwiftUI

struct ProgressFill: NSViewRepresentable {
    let progress: PlaybackProgress
    let color: Color

    func makeNSView(context: Context) -> ProgressFillView {
        ProgressFillView(progress: progress, color: NSColor(color))
    }

    func updateNSView(_ view: ProgressFillView, context: Context) {
        view.show(progress, color: NSColor(color))
    }
}

final class ProgressFillView: NSView {
    private static let key = "progress"

    private let fill = CALayer()
    private var progress: PlaybackProgress

    init(progress: PlaybackProgress, color: NSColor) {
        self.progress = progress
        super.init(frame: .zero)
        wantsLayer = true
        fill.anchorPoint = CGPoint(x: 0, y: 0)
        fill.backgroundColor = color.cgColor
        layer?.addSublayer(fill)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(_ progress: PlaybackProgress, color: NSColor) {
        let isNew = progress != self.progress
        self.progress = progress
        withoutActions {
            fill.backgroundColor = color.cgColor
            if isNew { move() }
        }
    }

    override func layout() {
        super.layout()
        withoutActions {
            fill.bounds = CGRect(origin: .zero, size: bounds.size)
            fill.position = .zero
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        withoutActions(move)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private func move() {
        let now = Date.now
        let fraction = progress.fraction(at: now)
        fill.removeAnimation(forKey: Self.key)
        guard window != nil, let timeLeft = progress.timeLeft(at: now) else {
            fill.transform = CATransform3DMakeScale(fraction, 1, 1)
            return
        }
        fill.transform = CATransform3DIdentity
        let animation = CABasicAnimation(keyPath: "transform.scale.x")
        animation.fromValue = fraction
        animation.toValue = 1
        animation.duration = timeLeft
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 15, preferred: 10)
        fill.add(animation, forKey: Self.key)
    }

    private func withoutActions(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
