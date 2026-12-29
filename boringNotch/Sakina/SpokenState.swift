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
