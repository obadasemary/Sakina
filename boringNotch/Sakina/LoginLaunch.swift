import LaunchAtLogin
import os
import ReopenKit
import ServiceManagement
import SwiftUI

@MainActor
final class LoginLaunch: ObservableObject {
    static let shared = LoginLaunch()

    @Published private(set) var canReopen = true

    private let log = Logger(subsystem: "Sakina", category: "LoginLaunch")
    private var work: Task<Void, Never>?
    private var nextTry: Task<Void, any Error>?
    private var laterTries: [Duration] = [.seconds(600), .seconds(3600)]

    private init() {}

    var isOn: Bool {
        get { LaunchAtLogin.isEnabled }
        set {
            objectWillChange.send()
            LaunchAtLogin.isEnabled = newValue
            if !newValue { work?.cancel() }
            updateHelper()
        }
    }

    func updateHelper() {
        #if !DEBUG
        guard let identifier = Bundle.main.bundleIdentifier,
              let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String else { return }
        let installer = HelperInstaller(appIdentifier: identifier, build: build, app: Bundle.main.bundleURL)
        let previous = work
        nextTry?.cancel()
        work = Task {
            await previous?.value
            await update(installer)
        }
        #endif
    }

    private func update(_ installer: HelperInstaller) async {
        let isOn = isOn
        guard !isOn || !isOnReadOnlyDisk else {
            canReopen = false
            return
        }
        do {
            canReopen = try await installer.update(isOn: isOn) != .refused
        } catch {
            guard !Task.isCancelled else { return }
            canReopen = false
            log.error("The helper was not changed: \(error.localizedDescription, privacy: .public)")
            guard !laterTries.isEmpty else { return }
            let wait = laterTries.removeFirst()
            nextTry = Task {
                try await Task.sleep(for: wait)
                updateHelper()
            }
        }
    }

    private var isOnReadOnlyDisk: Bool {
        (try? Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly == true
    }
}

struct LoginLaunchToggle: View {
    @ObservedObject private var launch = LoginLaunch.shared

    var body: some View {
        Toggle(isOn: $launch.isOn) {
            Text("Launch at login")
            Text("Sakina also opens again if it closes unexpectedly, for example when macOS frees disk space.")
        }
        .onAppear { launch.updateHelper() }
        if launch.isOn, !launch.canReopen {
            LabeledContent {
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
            } label: {
                Text("Sakina can't open again by itself now")
                Text("Check that Sakina is allowed to run in the background.")
            }
        }
    }
}
