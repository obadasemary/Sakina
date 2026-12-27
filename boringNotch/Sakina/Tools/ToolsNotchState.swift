import Defaults
import Observation
import SakinaKit

@MainActor
@Observable
final class ToolsNotchState {
    private var reveal = ClipboardReveal()
    @ObservationIgnored private var isWatchingLock = false

    func showsClipboard(isWide: Bool) -> Bool {
        reveal.showsItems(isWide: isWide)
    }

    func pageChosen(isWide: Bool) {
        reveal.choosePage(
            isClipboard: Defaults[.toolsPage] == .clipboard, isWide: isWide, isLocked: ScreenLock.shared.isLocked
        )
    }

    func revealClipboard(isWide: Bool) {
        reveal.clickCover(isWide: isWide, isLocked: ScreenLock.shared.isLocked)
    }

    func coverClipboard() {
        reveal.cover()
    }

    func watchLock() {
        guard !isWatchingLock else { return }
        isWatchingLock = true
        ScreenLock.shared.onChange { [weak self] isLocked in
            if isLocked {
                self?.coverClipboard()
            }
        }
    }
}
