import SakinaKit
import Testing

struct ClipboardRevealTests {
    private enum Event: CaseIterable {
        case chooseClipboard, chooseOtherPage, clickCover, changeTab, changeSize, close, lock, unlock
    }

    private struct Notch {
        var reveal = ClipboardReveal()
        var isWide: Bool
        var isLocked = false

        var showsItems: Bool { reveal.showsItems(isWide: isWide) }

        mutating func apply(_ event: Event) {
            switch event {
            case .chooseClipboard: reveal.choosePage(isClipboard: true, isWide: isWide, isLocked: isLocked)
            case .chooseOtherPage: reveal.choosePage(isClipboard: false, isWide: isWide, isLocked: isLocked)
            case .clickCover: reveal.clickCover(isWide: isWide, isLocked: isLocked)
            case .changeTab, .close: reveal.cover()
            case .changeSize:
                reveal.cover()
                isWide.toggle()
            case .lock:
                isLocked = true
                reveal.cover()
            case .unlock: isLocked = false
            }
        }
    }

    private func everyOrder(of length: Int) -> [[Event]] {
        (0..<length).reduce([[]]) { orders, _ in
            orders.flatMap { order in Event.allCases.map { order + [$0] } }
        }
    }

    @Test(arguments: [true, false])
    func inEveryOrderTheWideSizeShowsItemsOnlyAfterAClickOnTheCover(startsWide: Bool) {
        for order in everyOrder(of: 5) {
            var notch = Notch(isWide: startsWide)
            for (index, event) in order.enumerated() {
                notch.apply(event)
                if notch.isLocked { #expect(!notch.showsItems, "\(order)") }
                if notch.isWide {
                    let last = order[...index].last { $0 != .unlock }
                    #expect(notch.showsItems == (last == .clickCover && !notch.isLocked && wasUnlockedAtClick(order[...index])), "\(order)")
                }
            }
        }
    }

    private func wasUnlockedAtClick(_ order: ArraySlice<Event>) -> Bool {
        guard let click = order.lastIndex(of: .clickCover) else { return false }
        return order[..<click].last { $0 == .lock || $0 == .unlock } != .lock
    }

    @Test(arguments: [true, false])
    func aRevealBelongsToTheSizeItWasMadeIn(isWide: Bool) {
        var reveal = ClipboardReveal()
        reveal.clickCover(isWide: isWide, isLocked: false)
        #expect(reveal.showsItems(isWide: isWide))
        #expect(!reveal.showsItems(isWide: !isWide))
    }

    @Test func choosingTheClipboardShowsItInTheNormalSizeOnly() {
        var reveal = ClipboardReveal()
        reveal.choosePage(isClipboard: true, isWide: false, isLocked: false)
        #expect(reveal.showsItems(isWide: false))
        reveal.choosePage(isClipboard: false, isWide: false, isLocked: false)
        #expect(!reveal.showsItems(isWide: false))
        reveal.choosePage(isClipboard: true, isWide: false, isLocked: true)
        #expect(!reveal.showsItems(isWide: false))
        reveal.clickCover(isWide: true, isLocked: false)
        reveal.choosePage(isClipboard: true, isWide: true, isLocked: false)
        #expect(!reveal.showsItems(isWide: true))
    }
}
