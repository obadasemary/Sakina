import SakinaKit
import SwiftUI

extension String {
    static func spoken(isOn: Bool) -> String {
        isOn ? String(localized: "spoken.on", defaultValue: "On") : String(localized: "spoken.off", defaultValue: "Off")
    }

    static func spokenList(_ parts: [String]) -> String {
        parts.joined(separator: String(localized: "list.separator", defaultValue: ", "))
    }
}

extension AccessibilityAdjustmentDirection {
    var sign: Double {
        switch self {
        case .increment: 1
        case .decrement: -1
        @unknown default: 0
        }
    }
}

extension View {
    func spokenAsSlider(
        _ label: Text, value: Double, in range: ClosedRange<Double>, spoken: String,
        step: Double, change: @escaping (Double) -> Void
    ) -> some View {
        accessibilityRepresentation {
            Slider(value: Binding(get: { SliderStep.value(value, movedBy: 0, in: range) }, set: change), in: range) { label }
                .accessibilityValue(spoken)
                .accessibilityAdjustableAction { change(SliderStep.value(value, movedBy: $0.sign * step, in: range)) }
        }
    }
}
