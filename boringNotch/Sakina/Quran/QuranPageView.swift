import Defaults
import SakinaKit
import SwiftUI

struct QuranPageView: View {
    private enum Section {
        case radio, surahs
    }

    @Default(.quranPlaces) private var places
    @Default(.showsVerses) private var showsVerses

    let text: PrayerTimeText
    let openings: Int
    let onScrollAreaHover: (Bool) -> Void

    @Environment(\.isNarrowPage) private var isNarrow
    @State private var chosenSection: Section?
    private let player = QuranPlayer.shared

    var body: some View {
        Group {
            if chosenSection == nil, case .surah(let reciter, let number) = player.item {
                RecitationView(
                    player: player, reciter: reciter, surah: number, text: text, onScrollAreaHover: onScrollAreaHover,
                    close: { chosenSection = .surahs }
                )
            } else {
                VStack(spacing: 8) {
                    HStack(spacing: isNarrow ? 5 : 10) {
                        sections
                        Spacer(minLength: isNarrow ? 0 : nil)
                        current
                    }
                    .pageHeader(height: 24)
                    choice
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: player.item) { old, new in
            if case .surah = old, new == nil, chosenSection == nil { chosenSection = .surahs }
        }
        .onChange(of: openings) { chosenSection = nil }
    }

    private var section: Section { chosenSection ?? .radio }

    @ViewBuilder
    private var choice: some View {
        switch section {
        case .radio: StationGrid(player: player, onScrollAreaHover: onScrollAreaHover)
        case .surahs: SurahPicker(text: text, onScrollAreaHover: onScrollAreaHover, play: play, startOver: startOver)
        }
    }

    private var sections: some View {
        HStack(spacing: 0) {
            sectionButton("Radio", .radio)
            sectionButton("Surahs", .surahs)
        }
        .padding(2)
        .lookSurface(.card, in: Capsule())
    }

    private func sectionButton(_ title: LocalizedStringKey, _ target: Section) -> some View {
        Button {
            chosenSection = target
        } label: {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(.look(section == target ? .accent : .secondary))
                .padding(.horizontal, isNarrow ? 9 : 13)
                .frame(height: 20)
                .lookSurface(section == target ? .selected : nil, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(section == target ? .isSelected : [])
    }

    @ViewBuilder
    private var current: some View {
        switch player.item {
        case .station(let id):
            if section == .radio, player.phase == .playing, let station = QuranStations.all.first(where: { $0.id == id }) {
                HStack(spacing: 7) {
                    HStack(spacing: 4) {
                        Circle()
                            .frame(width: 6, height: 6)
                        Text("LIVE")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(.look(.readable(.alertRed)))
                    Text(station.name.text(in: CityCatalog.language))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.look(.ink))
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
            } else {
                lastSurah
            }
        case .surah(_, let number):
            let name = QuranPages.surahNames[number - 1].text(in: CityCatalog.language)
            wayTo(name) { chosenSection = nil }
            .accessibilityLabel("Back to the verse")
            .accessibilityValue(name)
        case nil:
            lastSurah
        }
    }

    @ViewBuilder
    private var lastSurah: some View {
        if let item = places.last, case .surah(_, let number) = item, let place = places[item] {
            let name = QuranPages.surahNames[number - 1].text(in: CityCatalog.language)
            wayTo(String(localized: "Continue \(name) · \(text.savedPlace(place, showsVerse: showsVerses))")) { play(item) }
        }
    }

    private func wayTo(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                Image(systemName: "chevron.forward")
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(.look(.accent))
            .lineLimit(1)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func play(_ item: QuranItem) {
        if player.item != item || player.phase != .playing && player.phase != .connecting {
            player.choose(item)
        }
        chosenSection = nil
    }

    private func startOver(_ item: QuranItem) {
        player.startOver(item)
        chosenSection = nil
    }
}
