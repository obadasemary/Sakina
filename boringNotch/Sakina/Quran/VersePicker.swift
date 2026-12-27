import SakinaKit
import SwiftUI

struct VersePicker: View {
    let timeline: VerseTimeline
    let surah: Int
    let place: TimeInterval
    let text: PrayerTimeText
    let onScrollAreaHover: (Bool) -> Void
    let choose: (TimeInterval) -> Void
    let close: () -> Void

    @State private var hoveredVerse: Int?
    @State private var isScrollable = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollArea(fadesTop: true, onOverflowChange: { isScrollable = $0 }) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 32), spacing: 4)], spacing: 4) {
                    ForEach(1...QuranText.bundled.verseCount(of: surah), id: \.self, content: button)
                }
                .padding(.vertical, 2)
            }
            .onAppear {
                if let currentVerse { proxy.scrollTo(currentVerse, anchor: .center) }
            }
        }
        .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, close)
    }

    private var currentVerse: Int? {
        if case .verse(let number) = timeline.line(at: place) { number } else { nil }
    }

    private func button(_ verse: Int) -> some View {
        let isCurrent = verse == currentVerse
        return Button {
            timeline.start(ofVerse: verse).map(choose)
        } label: {
            Text(text.number(verse))
                .font(.system(size: 11.5, weight: isCurrent ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(.look(isCurrent ? .accent : .ink))
                .frame(maxWidth: .infinity)
                .frame(height: 22)
                .lookSurface(isCurrent ? .selected : .control, in: RoundedRectangle(cornerRadius: 6))
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.look(.secondary).opacity(verse == hoveredVerse ? 0.26 : 0))
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoveredVerse = $0 ? verse : nil }
        .accessibilityLabel(text.verse(verse))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

extension PrayerTimeText {
    func verse(_ number: Int) -> String {
        String(localized: "verse \(self.number(number))")
    }

    func savedPlace(_ place: QuranPlaces.Place, showsVerse: Bool) -> String {
        if showsVerse, let verse = place.verse { self.verse(verse) } else { playbackTime(place.seconds) }
    }
}
