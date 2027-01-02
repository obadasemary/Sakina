import Defaults
import SakinaKit
import SwiftUI

struct WideTabView: View {
    let tab: WideTab
    let columns: [WideColumn]
    let width: CGFloat
    let albumArtNamespace: Namespace.ID
    var showsMirror = false

    @Default(.worshipPage) private var worshipPage
    @Default(.dayPage) private var dayPage
    @Default(.toolsPage) private var toolsPage
    @Default(.wideHomePage) private var homePage
    @Environment(DayNotchState.self) private var dayState
    @Environment(ToolsNotchState.self) private var toolsState
    @State private var pagesWithMenu: [WideColumn]?
    @State private var menuClosings = 0

    var body: some View {
        let layout = WideLayout(columns: columns, width: width)
        let lastPage = layout.lastPage(remembered: rememberedPage, showsHistory: showsHistory)
        HStack(alignment: .top, spacing: 0) {
            ForEach(layout.slots, id: \.pages) { slot in
                if slot != layout.slots.first {
                    Rectangle()
                        .fill(.look(.line))
                        .frame(width: 1)
                        .frame(width: WideLayout.spacing)
                        .accessibilityHidden(true)
                }
                Group {
                    if showsMirror, slot == layout.slots.last {
                        MirrorColumn()
                            .frame(width: layout.lastSlotWidth)
                    } else {
                        column(slot, showing: slot.pages.count > 1 ? lastPage : nil)
                    }
                }
                .modifier(MenuGuard(pages: slot.pages, pagesWithMenu: $pagesWithMenu) { menuClosings += 1 })
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: columns) {
            toolsState.coverClipboard()
            pagesWithMenu = nil
        }
        .onChange(of: lastPage) {
            if layout.slots.last?.pages.contains(.clipboard) == true {
                toolsState.coverClipboard()
            }
        }
        .onChange(of: showsMirror) { toolsState.coverClipboard() }
        .environment(\.menuClosings, menuClosings)
    }

    private func column(_ slot: WideLayout.Slot, showing chosen: WideColumn?) -> some View {
        let page = chosen ?? slot.pages[0]
        return HStack(alignment: .top, spacing: 10) {
            if chosen != nil {
                WideRail(pages: slot.pages, selection: Binding { page } set: { choose($0, in: slot) })
            }
            WidePageView(column: page, albumArtNamespace: albumArtNamespace)
                .frame(maxHeight: .infinity, alignment: .top)
                .frame(width: slot.width)
                .environment(\.pageWidth, slot.width)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(page.title)
        }
    }

    private var rememberedPage: WideColumn? {
        switch tab {
        case .home: homePage
        case .prayer: WideColumn(rawValue: worshipPage.rawValue)
        case .today: .today(rememberedPage: dayPage.rawValue)
        case .tools: WideColumn(rawValue: toolsPage.rawValue)
        }
    }

    private var showsHistory: Bool {
        switch tab {
        case .home: dayState.showsHistoryOnHome
        case .today: dayState.showsHistory
        case .prayer, .tools: false
        }
    }

    private func choose(_ page: WideColumn, in slot: WideLayout.Slot) {
        if slot.pages.contains(.clipboard) {
            toolsState.coverClipboard()
        }
        switch tab {
        case .home:
            dayState.showsHistoryOnHome = page == .history
            if page != .history {
                homePage = page
            }
        case .prayer: worshipPage = page.worshipPage ?? worshipPage
        case .today:
            dayState.showsHistory = page == .history
            dayPage = page.dayPage ?? dayPage
        case .tools: toolsPage = page.toolsPage ?? toolsPage
        }
    }
}

private struct MenuGuard: ViewModifier {
    let pages: [WideColumn]
    @Binding var pagesWithMenu: [WideColumn]?
    let closeMenu: () -> Void

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(HasOpenMenu.self) { hasMenu in
                if hasMenu {
                    pagesWithMenu = pages
                } else if pagesWithMenu == pages {
                    pagesWithMenu = nil
                }
            }
            .overlay {
                if let pagesWithMenu, pagesWithMenu != pages {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: closeMenu)
                        .accessibilityHidden(true)
                }
            }
    }
}

private struct MirrorColumn: View {
    var body: some View {
        CameraPreviewView(webcamManager: .shared, fillsWidth: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Mirror")
    }
}
