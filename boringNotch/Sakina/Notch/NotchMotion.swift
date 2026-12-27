import AppKit
import SwiftUI

@MainActor
enum NotchMotion {
    static let opening = Animation.spring(response: 0.42, dampingFraction: 0.8, blendDuration: 0)

    static let sizeChange = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.15).delay(0.2)),
        removal: .opacity.animation(.easeOut(duration: 0.08))
    )

    nonisolated static var isReduced: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    static func animation(_ full: Animation, isReduced: Bool = NotchMotion.isReduced) -> Animation? {
        isReduced ? nil : full
    }

    static func transition(_ full: AnyTransition, isReduced: Bool = NotchMotion.isReduced) -> AnyTransition {
        isReduced ? .opacity.animation(.easeInOut(duration: 0.2)) : full
    }
}
