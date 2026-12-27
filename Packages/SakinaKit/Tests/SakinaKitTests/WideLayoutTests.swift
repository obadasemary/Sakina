@testable import SakinaKit
import Testing

struct WideLayoutTests {
    @Test(arguments: [(1728.0, 70, 1210.0), (1920, 70, 1344), (1440, 55, 822), (1728, 72, 1210), (1728, 10, 950), (800, 70, 800)])
    func widthFollowsTheScreen(screen: Double, share: Int, width: Double) {
        #expect(WideNotch.width(onScreen: screen, share: share) == width)
    }

    private func pages(_ tab: WideTab, _ width: Double) -> [[WideColumn]] {
        WideLayout(columns: tab.defaultColumns, width: width).slots.map(\.pages)
    }

    @Test func theMacBookAtSeventyPercentShowsTheApprovedColumns() {
        #expect(pages(.home, 1148) == [[.music], [.clock], [.upNext], [.habitsAndFocus]])
        #expect(pages(.prayer, 1148) == [[.times], [.day], [.adhkar, .tasbeeh, .quran]])
        #expect(pages(.today, 1148) == [[.tasks], [.focus], [.habits, .history]])
        #expect(pages(.tools, 1148) == [[.clipboard], [.system], [.shortcuts]])
    }

    @Test(arguments: [62.0, 72]) func theSmallestWidthFitsTwoPages(padding: Double) {
        #expect(pages(.prayer, 822 - padding).count == 2)
    }

    @Test func theLastColumnIsWideEnoughForEachOfItsPages() {
        let layout = WideLayout(columns: [.times, .upNext, .music], width: 700)
        #expect(layout.slots.map(\.pages) == [[.times, .upNext, .music]])
    }

    @Test(arguments: WideTab.allCases, [750.0, 888, 1148, 1282, 1570])
    func columnsFillTheWidthAndKeepTheirMinimum(tab: WideTab, width: Double) {
        let slots = WideLayout(columns: tab.defaultColumns, width: width).slots
        let rail = (slots.last?.pages.count ?? 0) > 1 ? WideLayout.railWidth : 0
        let total = slots.map(\.width).reduce(rail + WideLayout.spacing * Double(slots.count - 1), +)
        #expect(abs(total - width) < 0.01)
        #expect(slots.allSatisfy { slot in slot.pages.allSatisfy { slot.width >= $0.minimumWidth } })
    }

    @Test func theClockKeepsItsWidthAndMusicTakesAThirdMore() {
        let slots = WideLayout(columns: WideTab.home.defaultColumns, width: 1570).slots
        #expect(slots[1].width == 229)
        #expect(abs(slots[0].width - slots[2].width * 4 / 3) < 0.01)
    }

    @Test func theLastColumnOpensOnTheRememberedPage() {
        let layout = WideLayout(columns: WideTab.prayer.defaultColumns, width: 1148)
        #expect(layout.lastPage(remembered: .quran) == .quran)
        #expect(layout.lastPage(remembered: .times) == .adhkar)
        #expect(layout.lastPage(remembered: nil) == .adhkar)
        #expect(WideLayout(columns: [], width: 1148).lastPage(remembered: .times) == nil)
    }
}
