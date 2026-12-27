import Defaults
import SakinaKit
import SwiftUI

struct RecitationView: View {
    @Default(.showsVerses) private var showsVerses

    let player: QuranPlayer
    let reciter: Reciter.ID
    let surah: Int
    let text: PrayerTimeText
    let onScrollAreaHover: (Bool) -> Void
    let close: () -> Void

    @Environment(\.isNarrowPage) private var isNarrow
    @State private var line = VerseTimeline.Line.surahName
    @State private var jump = 0
    @State private var isPicking = false

    var body: some View {
        VStack(spacing: 2) {
            header
                .frame(height: isNarrow ? 34 : 20)
            verse
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            controls
                .frame(height: 20)
        }
        .onReceive(MusicManager.shared.$positionJump) { jump = $0 }
        .onChange(of: player.item) { isPicking = false }
        .onChange(of: player.canSeek) { if !player.canSeek { isPicking = false } }
    }

    private var header: some View {
        HStack(alignment: isNarrow ? .top : .center, spacing: 10) {
            if isNarrow {
                VStack(alignment: .leading, spacing: 0) {
                    surahName
                        .frame(height: 20)
                    reciterName
                }
                Spacer()
            } else {
                surahName
                Spacer()
                reciterName
            }
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.look(.ink))
                    .frame(width: 20, height: 20)
                    .lookSurface(.control, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to the surahs")
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private var surahName: some View {
        if player.timeline != nil {
            Button { isPicking.toggle() } label: {
                HStack(spacing: 5) {
                    name
                    Image(systemName: isPicking ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!player.canSeek)
            .accessibilityLabel("Go to a verse")
            .accessibilityValue(title)
        } else {
            name
        }
    }

    private var reciterName: some View {
        Text(Recitations.reciters.first { $0.id == reciter }?.name.text(in: CityCatalog.language) ?? "")
            .font(.system(size: 11.5))
            .foregroundStyle(.look(.secondary))
    }

    private var name: some View {
        Text(title)
            .font(.system(size: 11.5, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(.look(.ink))
    }

    @ViewBuilder
    private var verse: some View {
        if isPicking, let timeline = player.timeline {
            PlaceFollower(player: player, jump: jump) {
                VersePicker(
                    timeline: timeline, surah: surah, place: player.playedPlace, text: text,
                    onScrollAreaHover: onScrollAreaHover,
                    choose: {
                        player.move(to: $0)
                        isPicking = false
                    },
                    close: { isPicking = false }
                )
            }
        } else if showsVerses, let timeline = player.timeline {
            VerseView(
                timeline: timeline, surah: surah, size: 20, place: { _ in player.playedPlace },
                isPlaying: player.isAdvancing, jump: jump, onLineChange: { line = $0 },
                onScrollAreaHover: onScrollAreaHover
            )
        } else {
            VStack(spacing: 6) {
                SurahTitle(surah: surah, size: 20)
                if showsVerses, player.lacksVerses {
                    Text("No verse times for this recording")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.look(.secondary))
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
                control("backward.end.fill", label: "Previous verse", action: player.previousTrack)
                    .disabled(!player.canGoBack)
                playButton
                PlaceFollower(player: player, jump: jump) {
                    control("forward.end.fill", label: "Next verse", action: player.nextTrack)
                        .disabled(!player.canGoForward)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            if player.phase == .failed {
                Button("Not answering, try again") { player.choose(.surah(reciter: reciter, number: surah)) }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.look(.accent))
                Spacer()
            } else {
                SeekBar(player: player, text: text, jump: jump)
                    .id(player.item)
            }
        }
    }

    @ViewBuilder
    private var playButton: some View {
        if player.phase == .connecting {
            Button { act(player.togglePlay) } label: {
                ProgressView()
                    .controlSize(.mini)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop")
            .accessibilityValue("Connecting")
        } else if player.phase == .playing {
            control("pause.fill", label: "Pause", action: player.togglePlay)
        } else {
            control("play.fill", label: "Play", action: player.togglePlay)
        }
    }

    private var title: String {
        let name = QuranPages.surahNames[surah - 1].text(in: CityCatalog.language)
        if isPicking { return String(localized: "\(name) · choose a verse") }
        guard showsVerses, case .verse(let number) = line, player.timeline != nil else { return name }
        let count = QuranText.bundled.verseCount(of: surah)
        return String(localized: "\(name) · verse \(text.number(number)) of \(text.number(count))")
    }

    private func control(
        _ symbol: String, label: LocalizedStringKey, action: @escaping @MainActor () async -> Void
    ) -> some View {
        Button { act(action) } label: {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(.look(.ink))
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func act(_ action: @escaping @MainActor () async -> Void) {
        Task { await action() }
    }
}
