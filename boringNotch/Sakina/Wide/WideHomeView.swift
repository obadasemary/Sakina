import Defaults
import SakinaKit
import SwiftUI

struct WideHomeView: View {
    let albumArtNamespace: Namespace.ID
    let width: CGFloat

    @EnvironmentObject private var vm: BoringViewModel
    @ObservedObject private var webcamManager = WebcamManager.shared
    @ObservedObject private var coordinator = BoringViewCoordinator.shared
    @Default(.wideColumns) private var columns
    @Default(.boringShelf) private var usesShelf
    @Default(.showsClock) private var showsClock
    @Default(.showCalendar) private var showsCalendar
    @Default(.showMirror) private var offersMirror

    var body: some View {
        let shown = columns.shown(in: .home) {
            $0.isAvailable(hasShelf: usesShelf, hasClock: showsClock || showsCalendar)
        }
        if !coordinator.firstLaunch {
            WideTabView(
                tab: .home,
                columns: shown,
                width: width, albumArtNamespace: albumArtNamespace, showsMirror: offersMirror && vm.showsMirror
            )
            .onChange(of: shown, closeMirror)
        }
    }

    private func closeMirror() {
        guard vm.showsMirror else { return }
        webcamManager.stopSession()
        vm.isCameraExpanded = false
    }
}
