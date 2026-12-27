import AppKit
import SwiftUI

@MainActor
final class NotchWindowWidth {
    private static let shrinkDelay = Duration.milliseconds(500)
    private static let settlingTime = Duration.milliseconds(600)

    private(set) var resize: ((CGFloat) -> Void)?
    private var width = openNotchSize.width
    private var lastChange: ContinuousClock.Instant?
    private var shrinking: Task<Void, Never>?

    var timeToSettle: Duration? {
        guard let lastChange else { return nil }
        let time = Self.settlingTime - lastChange.duration(to: .now)
        return time > .zero ? time : nil
    }

    func use(_ resize: ((CGFloat) -> Void)?) {
        shrinking?.cancel()
        self.resize = resize
        width = openNotchSize.width
    }

    func change(to newWidth: CGFloat) {
        shrinking?.cancel()
        guard newWidth < width else { return apply(newWidth) }
        shrinking = Task { [weak self] in
            try? await Task.sleep(for: Self.shrinkDelay)
            guard !Task.isCancelled else { return }
            self?.apply(newWidth)
        }
    }

    private func apply(_ newWidth: CGFloat) {
        guard newWidth != width else { return }
        width = newWidth
        lastChange = .now
        resize?(newWidth)
    }
}

extension NSWindow {
    func setWidth(_ width: CGFloat, centredOn centre: CGFloat) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            setFrame(
                NSRect(x: centre - width / 2, y: frame.minY, width: width, height: frame.height), display: true
            )
            contentView?.layoutSubtreeIfNeeded()
        }
    }
}
