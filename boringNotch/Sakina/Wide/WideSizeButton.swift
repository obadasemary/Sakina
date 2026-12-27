import SwiftUI

struct WideSizeButton: View {
    @EnvironmentObject private var vm: BoringViewModel
    @Environment(ToolsNotchState.self) private var toolsState: ToolsNotchState?

    var body: some View {
        Button {
            toolsState?.coverClipboard()
            vm.toggleWideSize()
        } label: {
            Image(systemName: vm.isWide ? "arrow.right.and.line.vertical.and.arrow.left" : "arrow.left.and.right")
                .imageScale(.medium)
                .foregroundStyle(.look(.ink))
                .frame(width: 30, height: 30)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .background(InactiveAppTooltips())
    }

    private var title: LocalizedStringKey {
        vm.isWide ? "Normal size" : "Wide size"
    }
}
