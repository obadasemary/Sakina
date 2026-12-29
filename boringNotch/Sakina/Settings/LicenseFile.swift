import AppKit

@MainActor
enum LicenseFile: String {
    case gpl = "LICENSE"
    case thirdParty = "THIRD_PARTY_LICENSES"

    func open() {
        guard let file = Bundle.main.url(forResource: rawValue, withExtension: nil),
              let textEdit = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit")
        else { return }
        NSWorkspace.shared.open([file], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
    }
}
