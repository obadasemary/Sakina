import Defaults
import LaunchAtLogin
import os
import ReopenKit
import SwiftUI

extension Defaults.Keys {
    static let registeredReopenerBuild = Key<String?>("registeredReopenerBuild")
}

@MainActor
final class LoginLaunch: ObservableObject {
    static let shared = LoginLaunch()

    private let log = Logger(subsystem: "Sakina", category: "LoginLaunch")
    private var work: Task<Void, Never>?

    private init() {}

    var isOn: Bool {
        get { LaunchAtLogin.isEnabled }
        set {
            objectWillChange.send()
            LaunchAtLogin.isEnabled = newValue
            updateHelper()
        }
    }

    func updateHelper() {
        #if !DEBUG
        guard let identifier = Bundle.main.bundleIdentifier,
              let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
              (try? Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly != true
        else { return }
        let installer = HelperInstaller(appIdentifier: identifier, build: build)
        let previous = work
        work = Task { [log] in
            await previous?.value
            do {
                Defaults[.registeredReopenerBuild] = try await installer.update(
                    isOn: LaunchAtLogin.isEnabled, registered: Defaults[.registeredReopenerBuild]
                )
            } catch {
                Defaults[.registeredReopenerBuild] = nil
                log.error("The helper was not changed: \(error.localizedDescription, privacy: .public)")
            }
        }
        #endif
    }
}

struct LoginLaunchToggle: View {
    @ObservedObject private var launch = LoginLaunch.shared

    var body: some View {
        Toggle(isOn: $launch.isOn) {
            Text("Launch at login")
            Text("Sakina also opens again if it closes unexpectedly, for example when macOS frees disk space.")
        }
    }
}
