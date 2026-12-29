import AppKit
import SwiftUI

extension View {
    func trackingSettingsWindow(_ isOpen: Binding<Bool>) -> some View {
        onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { notification in
            guard isSettings(notification) else { return }
            isOpen.wrappedValue = false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { notification in
            guard isSettings(notification) else { return }
            isOpen.wrappedValue = true
        }
    }
}

@MainActor
private func isSettings(_ notification: Notification) -> Bool {
    notification.object as? NSWindow === SettingsWindowController.shared.window
}
