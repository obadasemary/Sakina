import SakinaKit
import SwiftUI

struct WideRail: View {
    let pages: [WideColumn]
    @Binding var selection: WideColumn

    var body: some View {
        ViewThatFits(in: .vertical) {
            PageRail(pages: pages, selection: $selection)
            ScrollingRail(pages: pages, selection: $selection)
        }
    }
}

private struct ScrollingRail: View {
    let pages: [WideColumn]
    @Binding var selection: WideColumn

    @EnvironmentObject private var vm: BoringViewModel
    @State private var isScrollable = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollArea(fadesTop: true, onOverflowChange: { isScrollable = $0 }) {
                PageRail(pages: pages, selection: $selection)
            }
            .scrollIndicators(.never)
            .fixedSize(horizontal: true, vertical: false)
            .onScrollAreaHover(whileScrollable: isScrollable) { vm.setScrollHover($0, in: .sideIcons) }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { _ in
                proxy.scrollTo(selection, anchor: .center)
            }
            .onChange(of: selection) {
                withAnimation(NotchMotion.animation(.smooth)) {
                    proxy.scrollTo(selection, anchor: .center)
                }
            }
        }
    }
}
