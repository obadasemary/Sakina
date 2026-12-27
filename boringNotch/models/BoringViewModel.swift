//
//  BoringViewModel.swift
//  boringNotch
//
//  Created by Harsh Vardhan  Goswami  on 04/08/24.
//

import Combine
import Defaults
import SakinaKit
import SwiftUI

class BoringViewModel: NSObject, ObservableObject {
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @ObservedObject var detector = FullscreenMediaDetector.shared

    let animationLibrary: BoringAnimations = .init()
    let animation: Animation?

    @Published var contentType: ContentType = .normal
    @Published private(set) var notchState: NotchState = .closed

    @Published var dragDetectorTargeting: Bool = false
    @Published var generalDropTargeting: Bool = false
    @Published var dropZoneTargeting: Bool = false
    @Published var dropEvent: Bool = false
    @Published var anyDropZoneTargeting: Bool = false
    var cancellables: Set<AnyCancellable> = []
    
    @Published var hideOnClosed: Bool = true

    @Published var edgeAutoOpenActive: Bool = false
    @Published var isBatteryPopoverActive: Bool = false

    @Published var screenUUID: String?

    @Published var notchSize: CGSize = getClosedNotchSize()
    @Published var closedNotchSize: CGSize = getClosedNotchSize()
    @Published private(set) var isWide: Bool = false
    @Published private(set) var openWidth: CGFloat = openNotchSize.width

    private let windowWidth = NotchWindowWidth()
    private var hoveredScrollRegions: Set<ScrollRegion> = []
    
    let webcamManager = WebcamManager.shared
    @Published var isCameraExpanded: Bool = false
    @Published var isRequestingAuthorization: Bool = false
    
    deinit {
        destroy()
    }

    func destroy() {
        cancellables.forEach { $0.cancel() }
        cancellables.removeAll()
    }

    init(screenUUID: String? = nil) {
        animation = animationLibrary.animation

        super.init()
        
        self.screenUUID = screenUUID
        notchSize = getClosedNotchSize(screenUUID: screenUUID)
        closedNotchSize = notchSize
        if let screenUUID {
            hideOnClosed = Defaults[.hideNotchOption] != .never && detector.fullscreenStatus[screenUUID] ?? false
        }

        Publishers.CombineLatest3($dropZoneTargeting, $dragDetectorTargeting, $generalDropTargeting)
            .map { shelf, drag, general in
                shelf || drag || general
            }
            .assign(to: \.anyDropZoneTargeting, on: self)
            .store(in: &cancellables)
        
        setupDetectorObserver()
    }
    
    private func setupDetectorObserver() {
        // Publisher for the user’s fullscreen detection setting
        let enabledPublisher = Defaults
            .publisher(.hideNotchOption)
            .map(\.newValue)
            .map { $0 != .never }
            .removeDuplicates()

        // Publisher for the current screen UUID (non-nil, distinct)
        let screenPublisher = $screenUUID
            .compactMap { $0 }
            .removeDuplicates()

        // Publisher for fullscreen status dictionary
        let fullscreenStatusPublisher = detector.$fullscreenStatus
            .removeDuplicates()

        // Combine all three: screen UUID, fullscreen status, and enabled setting
        Publishers.CombineLatest3(screenPublisher, fullscreenStatusPublisher, enabledPublisher)
            .map { screenUUID, fullscreenStatus, enabled in
                let isFullscreen = fullscreenStatus[screenUUID] ?? false
                return enabled && isFullscreen
            }
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] shouldHide in
                MainActor.assumeIsolated {
                    withAnimation(NotchMotion.animation(.smooth)) {
                        self?.hideOnClosed = shouldHide
                    }
                }
            }
            .store(in: &cancellables)
    }

    // Computed property for effective notch height
    var effectiveClosedNotchHeight: CGFloat {
        let currentScreen = screenUUID.flatMap { NSScreen.screen(withUUID: $0) }
        let noNotchAndFullscreen = hideOnClosed && (currentScreen?.safeAreaInsets.top ?? 0 <= 0 || currentScreen == nil)
        return noNotchAndFullscreen ? 0 : closedNotchSize.height
    }

    var chinHeight: CGFloat {
        if !Defaults[.hideTitleBar] {
            return 0
        }

        guard let currentScreen = screenUUID.flatMap({ NSScreen.screen(withUUID: $0) }) else {
            return 0
        }

        if notchState == .open { return 0 }

        let menuBarHeight = currentScreen.frame.maxY - currentScreen.visibleFrame.maxY
        let currentHeight = effectiveClosedNotchHeight

        if currentHeight == 0 { return 0 }

        return max(0, menuBarHeight - currentHeight)
    }

    var showsMirror: Bool {
        Defaults[.showMirror] && webcamManager.cameraAvailable && isCameraExpanded
    }

    func toggleCameraPreview() {
        if isRequestingAuthorization {
            return
        }

        switch webcamManager.authorizationStatus {
        case .authorized:
            if webcamManager.isSessionRunning, coordinator.currentView == .home {
                webcamManager.stopSession()
                isCameraExpanded = false
            } else if webcamManager.cameraAvailable {
                withAnimation(.smooth) {
                    coordinator.currentView = .home
                }
                webcamManager.startSession()
                isCameraExpanded = true
            }

        case .denied, .restricted:
            DispatchQueue.main.async {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)

                let alert = NSAlert()
                alert.messageText = String(localized: "Camera Access Required")
                alert.informativeText = String(localized: "Please allow camera access in System Settings to use the mirror feature.")
                alert.addButton(withTitle: String(localized: "Open System Settings"))
                alert.addButton(withTitle: String(localized: "Cancel"))

                if alert.runModal() == .alertFirstButtonReturn {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                        NSWorkspace.shared.open(url)
                    }
                }

                NSApp.setActivationPolicy(.accessory)
                NSApp.deactivate()
            }

        case .notDetermined:
            isRequestingAuthorization = true
            webcamManager.checkAndRequestVideoAuthorization()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                self.isRequestingAuthorization = false
            }

        default:
            break
        }
    }
    
    func isMouseHovering(position: NSPoint = NSEvent.mouseLocation) -> Bool {
        let screenFrame = getScreenFrame(screenUUID)
        if let frame = screenFrame {
            
            let baseY = frame.maxY - notchSize.height
            let baseX = frame.midX - notchSize.width / 2
            
            return position.y >= baseY && position.y <= frame.maxY && position.x >= baseX && position.x <= baseX + notchSize.width
        }
        
        return false
    }

    func pointerHasLeft(at position: () -> NSPoint = { NSEvent.mouseLocation }) async -> Bool {
        let wasSettling = windowWidth.timeToSettle != nil
        try? await Task.sleep(for: .milliseconds(100))
        guard wasSettling || windowWidth.timeToSettle != nil else { return !Task.isCancelled }
        while !Task.isCancelled && notchState == .open && isMouseHovering(position: position()) {
            try? await Task.sleep(for: windowWidth.timeToSettle ?? .milliseconds(100))
        }
        return !Task.isCancelled
    }

    var isHoveringScroll: Bool {
        !hoveredScrollRegions.isEmpty
    }

    func setScrollHover(_ isHovering: Bool, in region: ScrollRegion) {
        if isHovering {
            hoveredScrollRegions.insert(region)
        } else {
            hoveredScrollRegions.remove(region)
        }
    }

    var opensWide: Bool {
        Defaults[.offersWideNotch] && Defaults[.opensWide]
    }

    var resizeWindow: ((CGFloat) -> Void)? {
        get { windowWidth.resize }
        set { windowWidth.use(newValue) }
    }

    func toggleWideSize() {
        guard notchState == .open else { return }
        Defaults[.opensWide] = !isWide
        withAnimation(NotchMotion.animation(NotchMotion.opening)) {
            useOpenSize(isWide: !isWide)
        }
    }

    private func useOpenSize(isWide: Bool) {
        let size = getOpenNotchSize(isWide: isWide, screenUUID: screenUUID)
        windowWidth.change(to: size.width)
        if isWide || self.isWide {
            isCameraExpanded = false
        }
        self.isWide = isWide
        openWidth = size.width
        notchSize = size
    }

    func open() {
        if notchState == .open {
            notchSize = CGSize(width: openWidth, height: openNotchSize.height)
        } else {
            useOpenSize(isWide: opensWide)
        }
        self.notchState = .open
        
        // Force music information update when notch is opened
        MusicManager.shared.forceUpdate()
    }

    func close(force: Bool = false) {
        // Do not close while a share picker or sharing service is active
        if SharingStateManager.shared.preventNotchClose, !force {
            return
        }
        let wasOpen = notchState == .open
        self.notchSize = getClosedNotchSize(screenUUID: self.screenUUID)
        self.closedNotchSize = self.notchSize
        self.notchState = .closed
        self.isBatteryPopoverActive = false
        hoveredScrollRegions.removeAll()
        if wasOpen {
            webcamManager.stopSession()
            windowWidth.change(to: openNotchSize.width)
            self.coordinator.hideSneakPeek()
        }
        self.edgeAutoOpenActive = false

        // Set the current view to shelf if it contains files and the user enables openShelfByDefault
        // Otherwise, if the user has not enabled openLastShelfByDefault, set the view to home
    if !ShelfStateViewModel.shared.isEmpty && Defaults[.openShelfByDefault] {
            coordinator.currentView = .shelf
        } else if !coordinator.openLastTabByDefault {
            coordinator.currentView = .home
        }
    }

    func closeHello() {
        Task { @MainActor in
            withAnimation(NotchMotion.animation(animationLibrary.animation)) {
                coordinator.helloAnimationRunning = false
                close()
            }
        }
    }
}
