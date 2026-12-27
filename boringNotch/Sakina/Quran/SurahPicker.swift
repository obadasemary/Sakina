import Defaults
import SakinaKit
import SwiftUI

struct SurahPicker: View {
    private enum Menu {
        case reciter, surah
    }

    private static let playWidth: CGFloat = 56
    private static let spacing: CGFloat = 8
    private static let narrowSpacing: CGFloat = 4
    private static let narrowBoxHeight: CGFloat = 27

    @Default(.defaultReciter) private var savedReciter
    @Default(.lastSurah) private var savedSurah
    @Default(.quranPlaces) private var places
    @Default(.showsVerses) private var showsVerses

    let text: PrayerTimeText
    let onScrollAreaHover: (Bool) -> Void
    let play: (QuranItem) -> Void
    let startOver: (QuranItem) -> Void

    @Environment(\.look) private var look
    @Environment(\.isNarrowPage) private var isNarrow
    @Environment(\.pageWidth) private var pageWidth
    @State private var openMenu: Menu?

    var body: some View {
        let boxes = isNarrow
            ? AnyLayout(VStackLayout(spacing: Self.narrowSpacing)) : AnyLayout(HStackLayout(spacing: Self.spacing))
        VStack(alignment: .leading, spacing: isNarrow && places[item] != nil ? Self.narrowSpacing : 8) {
            HStack(spacing: Self.spacing) {
                boxes {
                    box("Reciter", value: name(of: reciter.id), menu: .reciter)
                    box("Surah", value: title(of: surah), menu: .surah)
                }
                Button {
                    play(item)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(.look(.inkOverAccent))
                        .frame(width: Self.playWidth)
                        .frame(maxHeight: .infinity)
                        .background(.look(.accent), in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play")
            }
            .fixedSize(horizontal: false, vertical: true)
            savedPlace
            Text("Recitations from [mp3quran.net](https://www.mp3quran.net) · verse timing is automatic and can be wrong")
                .font(.system(size: 10.5))
                .foregroundStyle(.look(.secondary))
                .tint(look.color(.accent))
                .lineLimit(isNarrow ? 2 : 1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isNarrow ? .top : .center)
        .overlay { menu }
    }

    @ViewBuilder
    private var menu: some View {
        switch openMenu {
        case .reciter:
            NotchMenu(
                options: Recitations.reciters.map(\.id), selection: reciter.id, title: name(of:),
                onScrollAreaHover: onScrollAreaHover,
                choose: {
                    savedReciter = $0
                    openMenu = nil
                },
                close: { openMenu = nil }
            )
        case .surah:
            NotchMenu(
                options: Array(1...QuranPages.surahNames.count), selection: surah, title: title(of:),
                alignment: isNarrow ? .topLeading : .topTrailing,
                insets: isNarrow
                    ? EdgeInsets(top: Self.narrowBoxHeight + Self.narrowSpacing, leading: 0, bottom: 0, trailing: 0)
                    : EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: Self.playWidth + Self.spacing),
                onScrollAreaHover: onScrollAreaHover,
                choose: {
                    savedSurah = $0
                    openMenu = nil
                },
                close: { openMenu = nil }
            )
        case nil:
            EmptyView()
        }
    }

    @ViewBuilder
    private var savedPlace: some View {
        if let place = places[item] {
            HStack(spacing: 12) {
                Text("Continues from \(text.savedPlace(place, showsVerse: showsVerses))")
                    .foregroundStyle(.look(.ink))
                Button("Start over") { startOver(item) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.look(.accent))
            }
            .font(.system(size: 11.5))
            .monospacedDigit()
            .lineLimit(1)
        }
    }

    private var item: QuranItem { .surah(reciter: reciter.id, number: surah) }

    private var reciter: Reciter {
        Recitations.reciters.first { $0.id == savedReciter } ?? Recitations.reciters[0]
    }

    private var surah: Int {
        min(max(savedSurah, 1), QuranPages.surahNames.count)
    }

    private func name(of id: Reciter.ID) -> String {
        Recitations.reciters.first { $0.id == id }?.name.text(in: CityCatalog.language) ?? ""
    }

    private func title(of surah: Int) -> String {
        let name = QuranPages.surahNames[surah - 1].text(in: CityCatalog.language)
        return String(localized: "Surah with number", defaultValue: "\(text.number(surah)) · \(name)")
    }

    private func box(_ label: LocalizedStringKey, value: String, menu: Menu) -> some View {
        let lines = isNarrow
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 1))
        return Button {
            openMenu = menu
        } label: {
            HStack {
                lines {
                    Text(label)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.look(.secondary))
                        .frame(minWidth: isNarrow ? 36 : nil, alignment: .leading)
                    Text(value)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.look(.ink))
                        .minimumScaleFactor(pageWidth == nil ? 0.8 : 0.75)
                }
                .lineLimit(1)
                Spacer(minLength: isNarrow ? 6 : 0)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.look(.ink))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, isNarrow ? 0 : 8)
            .frame(height: isNarrow ? Self.narrowBoxHeight : nil)
            .lookSurface(.card, in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}
