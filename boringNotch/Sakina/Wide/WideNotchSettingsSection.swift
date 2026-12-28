import AppKit
import Defaults
import SakinaKit
import SwiftUI

struct WideNotchSettingsSection: View {
    @ObservedObject private var coordinator = BoringViewCoordinator.shared
    @Default(.offersWideNotch) private var offersWideNotch
    @Default(.wideNotchShare) private var share
    @Default(.wideColumns) private var columns
    @Default(.cornerRadiusScaling) private var scalesCornerRadius
    @Default(.showOnAllDisplays) private var showsOnAllDisplays
    @State private var screenWidth = Self.notchScreenWidth()
    @State private var dragged: DraggedColumn?

    var body: some View {
        Section {
            Toggle("Wide size", isOn: usesWideSize)
                .onAppear(perform: refreshScreen)
                .onChange(of: coordinator.selectedScreenUUID, refreshScreen)
                .onChange(of: showsOnAllDisplays, refreshScreen)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
                    refreshScreen()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeScreenNotification)) { _ in
                    refreshScreen()
                }
            if offersWideNotch {
                widthSlider
                ForEach(WideTab.allCases, id: \.self) { tab in
                    ColumnEditor(tab: tab, columns: $columns, dragged: $dragged, width: contentWidth)
                }
                Button("Restore the default columns") { columns = WideColumns() }
            }
        } header: {
            Text("Open notch")
        }
    }

    private var widthSlider: some View {
        let percentage = PlannerServices.shared.timeText.percent(share)
        return LabeledContent("Width") {
            HStack(spacing: 8) {
                Slider(
                    value: Binding { Double(share) } set: { share = Int($0.rounded()) },
                    in: Double(WideNotch.shares.lowerBound)...Double(WideNotch.shares.upperBound),
                    step: Double(WideNotch.shareStep)
                ) {
                    Text("Width")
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
    }

    private var usesWideSize: Binding<Bool> {
        Binding {
            offersWideNotch
        } set: { isOn in
            if isOn {
                Defaults[.opensWide] = true
            }
            offersWideNotch = isOn
        }
    }

    private var contentWidth: Double {
        WideNotch.width(onScreen: screenWidth, share: share)
            - 2 * openNotchSidePadding(scalesCornerRadius: scalesCornerRadius)
    }

    private func refreshScreen() {
        screenWidth = Self.notchScreenWidth()
    }

    private static func notchScreenWidth() -> Double {
        let chosen = Defaults[.showOnAllDisplays]
            ? nil : getScreenFrame(BoringViewCoordinator.shared.selectedScreenUUID)
        return Double((chosen ?? getScreenFrame())?.width ?? 0)
    }
}
