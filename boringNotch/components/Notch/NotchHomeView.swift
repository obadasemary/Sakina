//
//  NotchHomeView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-18.
//  Modified by Harsh Vardhan Goswami & Richard Kunkli & Mustafa Ramadan
//

import Combine
import Defaults
import SakinaKit
import SwiftUI

// MARK: - Music Player Components

struct MusicPlayerView: View {
    @EnvironmentObject var vm: BoringViewModel
    let albumArtNamespace: Namespace.ID

    var body: some View {
        HStack {
            AlbumArtView(vm: vm, albumArtNamespace: albumArtNamespace).padding(.all, 5)
            MusicControlsView().compositingGroup()
                .overlayPreferenceValue(TrackTextFrame.self) { anchor in
                    if let anchor {
                        TrackTextOverlay(anchor: anchor)
                    }
                }
        }
        .onAppear { TrackText.shared.notchOpened() }
    }
}

struct AlbumArtView: View {
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject var vm: BoringViewModel
    let albumArtNamespace: Namespace.ID

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if Defaults[.lightingEffect] {
                albumArtBackground
                    .accessibilityHidden(true)
            }
            albumArtButton
        }
    }

    private var albumArtBackground: some View {
        Image(nsImage: musicManager.albumArt)
            .resizable()
            .clipped()
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Defaults[.cornerRadiusScaling]
                        ? MusicPlayerImageSizes.cornerRadiusInset.opened
                        : MusicPlayerImageSizes.cornerRadiusInset.closed)
            )
            .aspectRatio(1, contentMode: .fit)
            .scaleEffect(x: 1.3, y: 1.4)
            .rotationEffect(.degrees(92))
            .blur(radius: 40)
            .opacity(musicManager.isPlaying ? 0.5 : 0)
    }

    private var albumArtButton: some View {
        ZStack {
            Button {
                if musicManager.quranPlayer != nil {
                    Defaults[.worshipPage] = .quran
                    BoringViewCoordinator.shared.currentView = .prayer
                } else {
                    musicManager.openMusicApp()
                }
            } label: {
                ZStack(alignment:.bottomTrailing) {
                    albumArtImage
                    appIconOverlay
                }
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel(musicManager.quranPlayer == nil ? "Open the music app" : "Open the Quran page")
            .scaleEffect(musicManager.isPlaying ? 1 : 0.85)
            
            albumArtDarkOverlay
        }
    }

    private var albumArtDarkOverlay: some View {
        Rectangle()
            .aspectRatio(1, contentMode: .fit)
            .foregroundColor(Color.black)
            .opacity(musicManager.isPlaying ? 0 : 0.8)
            .blur(radius: 50)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Defaults[.cornerRadiusScaling]
                        ? MusicPlayerImageSizes.cornerRadiusInset.opened
                        : MusicPlayerImageSizes.cornerRadiusInset.closed)
            )
            .scaleEffect(musicManager.isPlaying ? 1 : 0.85)
    }
                

    private var albumArtImage: some View {
        Image(nsImage: musicManager.albumArt)
            .resizable()
            .aspectRatio(1, contentMode: .fit)
            .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
            .clipped()
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Defaults[.cornerRadiusScaling]
                        ? MusicPlayerImageSizes.cornerRadiusInset.opened
                        : MusicPlayerImageSizes.cornerRadiusInset.closed)
            )
    }

    @ViewBuilder
    private var appIconOverlay: some View {
        if vm.notchState == .open && !musicManager.usingAppIconForArtwork && musicManager.quranPlayer == nil {
            AppIcon(for: musicManager.bundleIdentifier ?? "com.apple.Music")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 30, height: 30)
                .offset(x: 10, y: 10)
                .transition(NotchMotion.transition(.scale.combined(with: .opacity)))
                .zIndex(2)
        }
    }
}

struct MusicControlsView: View {
    @Environment(\.look) private var look
    @ObservedObject var musicManager = MusicManager.shared
        @EnvironmentObject var vm: BoringViewModel
    @Environment(\.isColumn) private var isColumn
        @ObservedObject var webcamManager = WebcamManager.shared
    @State private var sliderValue: Double = 0
    @State private var dragging: Bool = false
    @State private var lastDragged: Date = .distantPast
    @Default(.musicControlSlots) private var slotConfig
    @Default(.musicControlSlotLimit) private var slotLimit
    private let trackText = TrackText.shared

    var body: some View {
        VStack(alignment: .leading) {
            songInfoAndSlider
            slotToolbar
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var songInfoAndSlider: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 4) {
                if let textHeight {
                    songTitleRow(width: geo.size.width)
                    Color.clear
                        .frame(height: textHeight)
                        .anchorPreference(key: TrackTextFrame.self, value: .bounds) { $0 }
                    musicSlider(showsTimes: false)
                } else {
                    songInfo(width: geo.size.width)
                    if musicManager.isLive {
                        LiveMark()
                            .padding(.top, 5)
                            .frame(height: 36, alignment: .top)
                    } else {
                        musicSlider(showsTimes: true)
                    }
                }
            }
        }
        .padding(.top, 10)
        .padding(.leading, 5)
    }

    private func songInfo(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MarqueeText(
                .constant(musicManager.shownTitle), font: .headline, nsFont: .headline, textColor: look.color(.ink),
                frameWidth: width)
            MarqueeText(
                $musicManager.artistName,
                font: .headline,
                nsFont: .headline,
                textColor: artistColor,
                frameWidth: width
            )
            .fontWeight(.medium)
        }
    }

    private var artistColor: Color {
        Defaults[.playerColorTinting]
            ? look.color(.readable(RGB(musicManager.avgColor))) : look.color(.secondary)
    }

    private var textHeight: CGFloat? {
        switch trackText.content {
        case .verses: 46
        case .lyrics(.synced): 36
        case .lyrics(.plain): 17
        case .none, .loading: nil
        }
    }

    private func songTitleRow(width: CGFloat) -> some View {
        let artistFont = NSFont.systemFont(ofSize: 12)
        let fullWidth = (musicManager.artistName as NSString).size(withAttributes: [.font: artistFont]).width
        let artistWidth = min(fullWidth.rounded(.up) + 1, width * 0.4)
        return HStack(spacing: 8) {
            MarqueeText(
                .constant(musicManager.shownTitle), font: .headline, nsFont: .headline, textColor: look.color(.ink),
                frameWidth: max(width - artistWidth - 8, 0))
            Text(musicManager.artistName)
                .font(Font(artistFont))
                .foregroundStyle(artistColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: artistWidth, alignment: .trailing)
        }
    }

    private func musicSlider(showsTimes: Bool) -> some View {
        MusicSliderView(
            sliderValue: $sliderValue,
            duration: $musicManager.songDuration,
            lastDragged: $lastDragged,
            color: musicManager.avgColor,
            dragging: $dragging,
            progress: PlaybackProgress(
                elapsed: musicManager.elapsedTime, at: musicManager.timestampDate,
                rate: musicManager.isPlaying ? musicManager.playbackRate : 0, length: musicManager.songDuration
            ),
            showsTimes: showsTimes
        ) { newValue in
            MusicManager.shared.seek(to: newValue)
        }
        .padding(.top, showsTimes ? 5 : 0)
        .frame(height: showsTimes ? 36 : 10)
    }

    private var slotToolbar: some View {
        let slots = activeSlots
        return HStack(spacing: 6) {
            ForEach(Array(slots.enumerated()), id: \.offset) { index, slot in
                slotView(for: slot)
                    .frame(alignment: .center)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .environment(\.layoutDirection, .leftToRight)
    }

    private var activeSlots: [MusicControlButton] {
        let sanitizedLimit = min(
            max(slotLimit, MusicControlButton.minSlotCount),
            MusicControlButton.maxSlotCount
        )
        let padded = slotConfig.padded(to: sanitizedLimit, filler: .none)
        let result = Array(padded.prefix(sanitizedLimit))
        // If calendar and camera are both visible alongside music, hide the edge slots
        let shouldHideEdges = !isColumn && Defaults[.showCalendar] && vm.showsMirror
        if shouldHideEdges && result.count >= 5 {
            return Array(result.dropFirst().dropLast())
        }

        return result
    }

    @ViewBuilder
    private func slotView(for slot: MusicControlButton) -> some View {
        switch slot {
        case .shuffle:
            HoverButton(
                icon: "shuffle", label: slot.label, value: .spoken(isOn: musicManager.isShuffled),
                iconColor: musicManager.isShuffled ? .visible(.alertRed) : .ink, scale: .medium
            ) {
                MusicManager.shared.toggleShuffle()
            }
            .dimmed(quranPlayer != nil)
        case .previous:
            HoverButton(icon: "backward.fill", label: slot.label, scale: .medium) {
                MusicManager.shared.previousTrack()
            }
            .dimmed(quranPlayer?.canGoBack == false)
        case .playPause:
            HoverButton(icon: playPauseIcon, label: playPauseLabel, scale: .large) {
                MusicManager.shared.togglePlay()
            }
        case .next:
            PlaceFollower(player: quranPlayer, jump: musicManager.positionJump) {
                HoverButton(icon: "forward.fill", label: slot.label, scale: .medium) {
                    MusicManager.shared.nextTrack()
                }
                .dimmed(quranPlayer?.canGoForward == false)
            }
        case .repeatMode:
            HoverButton(
                icon: repeatIcon, label: slot.label, value: repeatValue, iconColor: repeatIconColor, scale: .medium
            ) {
                MusicManager.shared.toggleRepeat()
            }
            .dimmed(quranPlayer != nil)
        case .volume:
            VolumeControlView()
        case .favorite:
            FavoriteControlButton()
        case .goBackward:
            HoverButton(icon: "gobackward.15", label: String(localized: "Back 15 seconds"), scale: .medium) {
                MusicManager.shared.skip(seconds: -15)
            }
            .dimmed(quranPlayer?.canSeek == false)
        case .goForward:
            HoverButton(icon: "goforward.15", label: String(localized: "Forward 15 seconds"), scale: .medium) {
                MusicManager.shared.skip(seconds: 15)
            }
            .dimmed(quranPlayer?.canSeek == false)
        case .none:
            Color.clear.frame(height: 1)
        }
    }

    private var quranPlayer: QuranPlayer? { musicManager.quranPlayer }

    private var playPauseIcon: String {
        if musicManager.isConnecting || musicManager.isLive && musicManager.isPlaying { return "stop.fill" }
        return musicManager.isPlaying ? "pause.fill" : "play.fill"
    }

    private var playPauseLabel: String {
        switch playPauseIcon {
        case "stop.fill": String(localized: "Stop")
        case "pause.fill": String(localized: "Pause")
        default: String(localized: "Play")
        }
    }

    private var repeatValue: String {
        switch musicManager.repeatMode {
        case .off: .spoken(isOn: false)
        case .all: String(localized: "repeat.all", defaultValue: "All")
        case .one: String(localized: "repeat.one", defaultValue: "One song")
        }
    }

    private var repeatIcon: String {
        switch musicManager.repeatMode {
        case .off:
            return "repeat"
        case .all:
            return "repeat"
        case .one:
            return "repeat.1"
        }
    }

    private var repeatIconColor: LookStyle.Role {
        switch musicManager.repeatMode {
        case .off:
            return .ink
        case .all, .one:
            return .visible(.alertRed)
        }
    }
}

struct FavoriteControlButton: View {
    @ObservedObject var musicManager = MusicManager.shared

    var body: some View {
        HoverButton(
            icon: iconName, label: MusicControlButton.favorite.label,
            value: .spoken(isOn: musicManager.isFavoriteTrack), iconColor: iconColor, scale: .medium
        ) {
            MusicManager.shared.toggleFavoriteTrack()
        }
        .disabled(!musicManager.canFavoriteTrack)
        .opacity(musicManager.canFavoriteTrack ? 1 : 0.35)
    }

    private var iconName: String {
        musicManager.isFavoriteTrack ? "heart.fill" : "heart"
    }

    private var iconColor: LookStyle.Role {
        musicManager.isFavoriteTrack ? .visible(.alertRed) : .ink
    }
}

private extension View {
    func dimmed(_ isDimmed: Bool) -> some View {
        disabled(isDimmed)
            .opacity(isDimmed ? 0.35 : 1)
    }
}

private extension Array where Element == MusicControlButton {
    func padded(to length: Int, filler: MusicControlButton) -> [MusicControlButton] {
        if count >= length { return self }
        return self + Array(repeating: filler, count: length - count)
    }
}

// MARK: - Volume Control View

struct VolumeControlView: View {
    @Environment(\.look) private var look
    @ObservedObject var musicManager = MusicManager.shared
    @State private var volumeSliderValue: Double = 0.5
    @State private var dragging: Bool = false
    @State private var showVolumeSlider: Bool = false
    @State private var lastVolumeUpdateTime: Date = Date.distantPast
    private let volumeUpdateThrottle: TimeInterval = 0.1
    
    var body: some View {
        HStack(spacing: 4) {
            Button(action: {
                if musicManager.volumeControlSupported {
                    withAnimation(.easeInOut(duration: 0.12)) {
                        showVolumeSlider.toggle()
                    }
                }
            }) {
                Image(systemName: volumeIcon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.look(musicManager.volumeControlSupported ? .ink : .secondary))
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(!musicManager.volumeControlSupported)
            .accessibilityLabel("Volume")
            .accessibilityValue(spokenVolume)
            .frame(width: 24)

            if showVolumeSlider && musicManager.volumeControlSupported {
                CustomSlider(
                    value: $volumeSliderValue,
                    range: 0.0...1.0,
                    color: look.color(.ink),
                    dragging: $dragging,
                    lastDragged: .constant(Date.distantPast),
                    onValueChange: { newValue in
                        MusicManager.shared.setVolume(to: newValue)
                    },
                    onDragChange: { newValue in
                        let now = Date()
                        if now.timeIntervalSince(lastVolumeUpdateTime) > volumeUpdateThrottle {
                            MusicManager.shared.setVolume(to: newValue)
                            lastVolumeUpdateTime = now
                        }
                    }
                )
                .frame(width: 48, height: 8)
                .accessibilityElement()
                .accessibilityLabel("Volume")
                .accessibilityValue(spokenVolume)
                .accessibilityAdjustableAction(adjustVolume)
                .transition(NotchMotion.transition(.scale.combined(with: .opacity)))
            }
        }
        .clipped()
        .onReceive(musicManager.$volume) { volume in
            if !dragging {
                volumeSliderValue = volume
            }
        }
        .onReceive(musicManager.$volumeControlSupported) { supported in
            if !supported {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showVolumeSlider = false
                }
            }
        }
        .onChange(of: showVolumeSlider) { _, isShowing in
            if isShowing {
                // Sync volume from app when slider appears
                Task {
                    await MusicManager.shared.syncVolumeFromActiveApp()
                }
            }
        }
        .onDisappear {
            // volumeUpdateTask?.cancel() // No longer needed
        }
    }
    
    
    private var spokenVolume: String {
        WorshipServices.shared.timeText.percent(Int((volumeSliderValue * 100).rounded()))
    }

    private func adjustVolume(_ direction: AccessibilityAdjustmentDirection) {
        volumeSliderValue = SliderStep.value(
            volumeSliderValue, movedBy: direction.sign * SliderStep.fraction, in: 0...1
        )
        MusicManager.shared.setVolume(to: volumeSliderValue)
    }

    private var volumeIcon: String {
        if !musicManager.volumeControlSupported {
            return "speaker.slash"
        } else if volumeSliderValue == 0 {
            return "speaker.slash.fill"
        } else if volumeSliderValue < 0.33 {
            return "speaker.1.fill"
        } else if volumeSliderValue < 0.66 {
            return "speaker.2.fill"
        } else {
            return "speaker.3.fill"
        }
    }
}

// MARK: - Main View

struct NotchHomeView: View {
    @EnvironmentObject var vm: BoringViewModel
    @ObservedObject var webcamManager = WebcamManager.shared
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let albumArtNamespace: Namespace.ID

    var body: some View {
        Group {
            if !coordinator.firstLaunch {
                mainContent
            }
        }
        // simplified: use a straightforward opacity transition
        .transition(NotchMotion.transition(.opacity, isReduced: reduceMotion))
    }

    private var mainContent: some View {
        let shouldShowCamera = vm.showsMirror
        return HStack(alignment: .top, spacing: (shouldShowCamera && Defaults[.showCalendar]) ? 10 : 15) {
            MusicPlayerView(albumArtNamespace: albumArtNamespace)
                .accessibilityElement(children: .contain)

            HomeColumnView(isBesideCamera: shouldShowCamera)
                .accessibilityElement(children: .contain)

            if shouldShowCamera {
                CameraPreviewView(webcamManager: webcamManager)
                    .scaledToFit()
                    .opacity(vm.notchState == .closed ? 0 : 1)
                    .blur(radius: vm.notchState == .closed ? 20 : 0)
                    .animation(.interactiveSpring(response: 0.32, dampingFraction: 0.76, blendDuration: 0), value: shouldShowCamera)
            }
        }
        .transition(NotchMotion.transition(
            .asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity),
            isReduced: reduceMotion
        ))
        .blur(radius: vm.notchState == .closed ? 30 : 0)
    }
}

struct MusicSliderView: View {
    @Environment(\.look) private var look
    @Binding var sliderValue: Double
    @Binding var duration: Double
    @Binding var lastDragged: Date
    var color: NSColor
    @Binding var dragging: Bool
    let progress: PlaybackProgress
    var showsTimes = true
    var onValueChange: (Double) -> Void

    @State private var progressBeforeSeek: PlaybackProgress?

    var body: some View {
        VStack {
            CustomSlider(
                value: $sliderValue,
                range: 0...duration,
                color: look.on(track: look.track).color(sliderRole),
                dragging: $dragging,
                lastDragged: $lastDragged,
                progress: isFollowing ? progress : nil,
                onValueChange: seek
            )
            .frame(height: 10, alignment: .center)

            if showsTimes {
                HStack {
                    Text(timeString(from: sliderValue))
                    Spacer()
                    Text(timeString(from: duration))
                }
                .fontWeight(.medium)
                .foregroundStyle(.look(Defaults[.playerColorTinting] ? .readable(RGB(color)) : .secondary))
                .font(.caption)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue(String(localized: "\(timeString(from: sliderValue)) of \(timeString(from: duration))"))
        .accessibilityAdjustableAction(adjust)
        .onChange(of: progress, initial: true) { followPlayback() }
        .task(id: progress) { await followSeconds() }
    }

    private func seek(to place: Double) {
        progressBeforeSeek = progress
        onValueChange(place)
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        let step = SliderStep.seek(length: duration)
        guard step > 0 else { return }
        sliderValue = SliderStep.value(sliderValue, movedBy: direction.sign * step, in: 0...duration)
        seek(to: sliderValue)
        lastDragged = Date()
    }

    private var isFollowing: Bool {
        !dragging && progress != progressBeforeSeek && progress.date.timeIntervalSince(lastDragged) > -1
    }

    private func followPlayback() {
        guard isFollowing else { return }
        sliderValue = progress.place(at: .now)
    }

    private func followSeconds() async {
        while let next = progress.nextSecond(after: .now) {
            try? await Task.sleep(for: .seconds(next.timeIntervalSinceNow), tolerance: .milliseconds(20))
            guard !Task.isCancelled else { return }
            followPlayback()
        }
    }

    private var sliderRole: LookStyle.Role {
        switch Defaults[.sliderColor] {
        case .albumArt: .visible(RGB(color))
        case .accent: .visible(RGB(.effectiveAccent))
        case .white: .ink
        }
    }

    func timeString(from seconds: Double) -> String {
        WorshipServices.shared.timeText.playbackTime(seconds)
    }
}

struct CustomSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var color: Color
    @Binding var dragging: Bool
    @Binding var lastDragged: Date
    var progress: PlaybackProgress?
    var onValueChange: ((Double) -> Void)?
    var onDragChange: ((Double) -> Void)?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = CGFloat(dragging ? 9 : 5)
            let rangeSpan = range.upperBound - range.lowerBound

            let shown = progress ?? PlaybackProgress(
                elapsed: value - range.lowerBound, at: .distantPast, rate: 0, length: rangeSpan
            )

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(.look(.track))
                    .frame(height: height)

                ProgressFill(progress: shown, color: color)
                    .frame(height: height)
            }
            .cornerRadius(height / 2)
            .frame(height: 10)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        withAnimation {
                            dragging = true
                        }
                        let newValue = range.lowerBound + Double(gesture.location.x / width) * rangeSpan
                        value = min(max(newValue, range.lowerBound), range.upperBound)
                        onDragChange?(value)
                    }
                    .onEnded { _ in
                        onValueChange?(value)
                        dragging = false
                        lastDragged = Date()
                    }
            )
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: dragging)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
