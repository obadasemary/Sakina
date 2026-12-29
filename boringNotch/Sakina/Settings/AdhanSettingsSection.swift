import Defaults
import LaunchAtLogin
import SakinaKit
import SwiftUI

struct AdhanSettingsSection: View {
    @Default(.adhanVolume) private var volume
    @Default(.adhanVoice) private var voice

    private let controller = AdhanController.shared
    private let prayers: [SakinaPrayer] = [.fajr, .dhuhr, .asr, .maghrib, .isha]

    var body: some View {
        Section {
            ForEach(prayers, id: \.self) { prayer in
                PrayerAlertModePicker(prayer: prayer)
            }
            if MacFocusStatus.isAvailable {
                MacFocusPicker()
            }
            LabeledContent("Volume") {
                HStack(spacing: 8) {
                    Slider(value: $volume, in: 0...1) {
                        Text("Volume")
                    }
                    .labelsHidden()
                    .accessibilityValue(percentage)
                    .frame(width: 150)
                    Text(percentage)
                        .monospacedDigit()
                        .frame(width: 44, alignment: .trailing)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
            Picker("Adhan voice", selection: $voice) {
                ForEach(AdhanVoice.allCases, id: \.self) { voice in
                    Text(voice.title).tag(voice)
                }
            }
            .onChange(of: voice) { _, _ in
                controller.stopSoundTest()
            }
            LabeledContent("Fajr adhan") {
                AdhanTestButton(recording: AdhanRecording(voice: voice, prayer: .fajr))
            }
            LabeledContent("Adhan for other prayers") {
                AdhanTestButton(recording: AdhanRecording(voice: voice, prayer: .dhuhr))
            }
            LaunchAtLogin.Toggle {
                Text("Launch at login")
            }
        } header: {
            Text("Adhan")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("The adhan plays only while Sakina is open and your Mac is awake.")
                Text("Silent alert shows the prayer in the notch without sound and doesn't pause your music.")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var percentage: String {
        volume.formatted(.percent.precision(.fractionLength(0)).locale(CityCatalog.locale))
    }
}

struct MacFocusPicker: View {
    @Default(.quietsAdhanInMacFocus) private var quietsAdhan
    @State private var focus: MacFocus?
    @State private var isWindowOpen = true

    private let readFocus: () -> MacFocus

    init(readFocus: @escaping () -> MacFocus = { MacFocusStatus.current }) {
        self.readFocus = readFocus
    }

    var body: some View {
        Picker(selection: $quietsAdhan) {
            Text("Play the adhan").tag(false)
            Text("Show it without sound").tag(true)
        } label: {
            Text("During a macOS Focus")
            Text(note)
            if quietsAdhan {
                Text("To hear it in one Focus only, add Sakina to that Focus's allowed apps in System Settings, Focus.")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { notification in
            guard isSettings(notification) else { return }
            isWindowOpen = false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { notification in
            guard isSettings(notification) else { return }
            isWindowOpen = true
        }
        .task(id: quietsAdhan && isWindowOpen) {
            focus = nil
            guard quietsAdhan, isWindowOpen else { return }
            await MacFocusStatus.askForPermission()
            while !Task.isCancelled {
                focus = readFocus()
                try? await Task.sleep(for: .seconds(2))
            }
        }
        if quietsAdhan, focus == .notAllowed {
            LabeledContent {
                HStack {
                    Button("Open System Settings", action: PrivacySettings.openFocus)
                    Button("Restart Sakina", action: ApplicationRelauncher.restart)
                }
            } label: {
                Text("After you allow it, restart Sakina.")
            }
        }
    }

    private func isSettings(_ notification: Notification) -> Bool {
        notification.object as? NSWindow === SettingsWindowController.shared.window
    }

    private var note: LocalizedStringKey {
        guard quietsAdhan else { return "The adhan plays even while a Focus is on." }
        return switch focus {
        case .on: "A Focus is on now, so the adhan shows in the notch without sound."
        case .notAllowed: "Sakina isn't allowed to see your Focus, so the adhan plays."
        case .unknown, nil: "Sakina can't tell whether a Focus is on, so the adhan plays."
        case .off: "No Focus is quieting Sakina now, so the adhan plays."
        }
    }
}

private struct AdhanTestButton: View {
    let recording: AdhanRecording

    private let controller = AdhanController.shared

    var body: some View {
        let isTesting = controller.isTesting(recording)
        Button {
            if isTesting {
                controller.stopSoundTest()
            } else {
                controller.startSoundTest(recording)
            }
        } label: {
            isTesting ? Text("Stop") : Text("Play")
        }
        .disabled(controller.isAdhanSounding || (controller.isTestingSound && !isTesting))
    }
}

private struct PrayerAlertModePicker: View {
    let prayer: SakinaPrayer
    @Default private var mode: PrayerAlertMode

    init(prayer: SakinaPrayer) {
        self.prayer = prayer
        _mode = Default(.prayerAlertMode(for: prayer))
    }

    var body: some View {
        Picker(prayer.title, selection: $mode) {
            ForEach(PrayerAlertMode.allCases, id: \.self) { option in
                Text(option.title)
                    .foregroundStyle(option == .off && mode == .off ? .secondary : .primary)
                    .tag(option)
            }
        }
    }
}

private extension PrayerAlertMode {
    var title: String {
        switch self {
        case .adhan: String(localized: "prayerAlertMode.adhan", defaultValue: "Adhan")
        case .silent: String(localized: "prayerAlertMode.silent", defaultValue: "Silent alert")
        case .off: String(localized: "prayerAlertMode.off", defaultValue: "Off")
        }
    }
}
