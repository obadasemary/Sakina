import Defaults
import SakinaKit
import SwiftUI

struct WideTabView: View {
    let tab: WideTab
    let columns: [WideColumn]
    let width: CGFloat

    @Default(.worshipPage) private var worshipPage
    @Default(.dayPage) private var dayPage
    @Default(.toolsPage) private var toolsPage
    @Environment(DayNotchState.self) private var dayState
    @Environment(ToolsNotchState.self) private var toolsState
    @State private var pagesWithMenu: [WideColumn]?
    @State private var menuClosings = 0

    var body: some View {
        let layout = WideLayout(columns: columns, width: width)
        HStack(alignment: .top, spacing: 0) {
            ForEach(layout.slots, id: \.pages) { slot in
                if slot != layout.slots.first {
                    Rectangle()
                        .fill(.look(.line))
                        .frame(width: 1)
                        .frame(width: WideLayout.spacing)
                        .accessibilityHidden(true)
                }
                column(slot, showing: slot.pages.count > 1 ? layout.lastPage(remembered: rememberedPage) : nil)
            }
        }
        .environment(\.menuClosings, menuClosings)
    }

    private func column(_ slot: WideLayout.Slot, showing chosen: WideColumn?) -> some View {
        let page = chosen ?? slot.pages[0]
        return HStack(alignment: .top, spacing: 10) {
            if chosen != nil {
                PageRail(pages: slot.pages, selection: Binding { page } set: { choose($0, in: slot) })
            }
            WidePageView(column: page)
                .frame(maxHeight: .infinity, alignment: .top)
                .frame(width: slot.width)
                .environment(\.pageWidth, slot.width)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(page.title)
        }
        .onPreferenceChange(HasOpenMenu.self) { hasMenu in
            if hasMenu {
                pagesWithMenu = slot.pages
            } else if pagesWithMenu == slot.pages {
                pagesWithMenu = nil
            }
        }
        .overlay {
            if let pagesWithMenu, pagesWithMenu != slot.pages {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { menuClosings += 1 }
                    .accessibilityHidden(true)
            }
        }
    }

    private var rememberedPage: WideColumn? {
        switch tab {
        case .home: nil
        case .prayer: WideColumn(rawValue: worshipPage.rawValue)
        case .today: .today(rememberedPage: dayPage.rawValue, showsHistory: dayState.showsHistory)
        case .tools: WideColumn(rawValue: toolsPage.rawValue)
        }
    }

    private func choose(_ page: WideColumn, in slot: WideLayout.Slot) {
        if slot.pages.contains(.clipboard) {
            toolsState.coverClipboard()
        }
        switch tab {
        case .home: break
        case .prayer: worshipPage = page.worshipPage ?? worshipPage
        case .today:
            dayState.showsHistory = page == .history
            dayPage = page.dayPage ?? dayPage
        case .tools: toolsPage = page.toolsPage ?? toolsPage
        }
    }
}
