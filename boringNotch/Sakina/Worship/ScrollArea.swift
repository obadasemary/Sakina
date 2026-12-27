import AppKit
import SwiftUI

struct ScrollArea<Content: View>: View {
    private struct Overflow: Equatable {
        var scrolls = false
        var hasMoreAbove = false
        var hasMoreBelow = false
    }

    var scrollsByDragging = false
    var fadesTop = false
    var fadesBottom = true
    let onOverflowChange: (Bool) -> Void
    @ViewBuilder let content: Content

    @State private var overflow = Overflow()
    @State private var dragScroller = DragScroller()

    var body: some View {
        ScrollView {
            content
                .background(DragScroller.Anchor(scroller: dragScroller))
                .highPriorityGesture(
                    dragScroller.gesture,
                    including: scrollsByDragging && overflow.scrolls ? .all : .subviews
                )
                .onGeometryChange(for: Overflow.self) { proxy in
                    guard let visible = proxy.bounds(of: .scrollView) else { return Overflow() }
                    return Overflow(
                        scrolls: proxy.size.height > visible.height + 1,
                        hasMoreAbove: visible.minY > 1,
                        hasMoreBelow: proxy.size.height > visible.maxY + 1
                    )
                } action: {
                    overflow = $0
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
        .mask {
            Rectangle()
                .fadedEdge(.top, length: 8, isFaded: fadesTop && overflow.hasMoreAbove)
                .fadedEdge(.bottom, length: 12, isFaded: fadesBottom && overflow.hasMoreBelow)
                .animation(.smooth(duration: 0.2), value: overflow.hasMoreBelow)
                .compositingGroup()
        }
        .onChange(of: overflow.scrolls, initial: true) { onOverflowChange(overflow.scrolls) }
        .onDisappear { onOverflowChange(false) }
    }
}

extension View {
    func fadedEdge(_ edge: Edge, length: CGFloat, isFaded: Bool = true) -> some View {
        let isVertical = edge == .top || edge == .bottom
        let (alignment, start, end): (Alignment, UnitPoint, UnitPoint) = switch edge {
        case .top: (.top, .top, .bottom)
        case .bottom: (.bottom, .bottom, .top)
        case .leading: (.leading, .leading, .trailing)
        case .trailing: (.trailing, .trailing, .leading)
        }
        return overlay(alignment: alignment) {
            LinearGradient(colors: [.black, .clear], startPoint: start, endPoint: end)
                .frame(width: isVertical ? nil : length, height: isVertical ? length : nil)
                .opacity(isFaded ? 1 : 0)
                .blendMode(.destinationOut)
        }
    }

    func onScrollAreaHover(whileScrollable isScrollable: Bool, _ report: @escaping (Bool) -> Void) -> some View {
        modifier(ScrollAreaHover(isScrollable: isScrollable, report: report))
    }
}

private struct ScrollAreaHover: ViewModifier {
    let isScrollable: Bool
    let report: (Bool) -> Void

    @State private var isHovered = false
    @State private var reportsHover = false

    func body(content: Content) -> some View {
        content
            .onHover { isHovered = $0 }
            .onChange(of: isHovered && isScrollable) { _, isHoveringScroll in
                reportsHover = isHoveringScroll
                report(isHoveringScroll)
            }
            .onDisappear {
                if reportsHover {
                    report(false)
                }
            }
    }
}

extension Notification.Name {
    static let scrollAreaDragged = Notification.Name("scrollAreaDragged")
}

@MainActor
private final class DragScroller {
    struct Anchor: NSViewRepresentable {
        let scroller: DragScroller

        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            scroller.anchor = view
            return view
        }

        func updateNSView(_ nsView: NSView, context: Context) {}
    }

    private weak var anchor: NSView?
    private var drag: (start: CGPoint, height: CGFloat, scrolls: Bool, pastEdge: CGFloat)?

    var gesture: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { self.scroll(with: $0) }
            .onEnded { _ in self.drag = nil }
    }

    private func scroll(with value: DragGesture.Value) {
        guard let scrollView = anchor?.enclosingScrollView, let document = scrollView.documentView else { return }
        let last = drag?.start == value.startLocation ? drag : nil
        let height = value.translation.height
        let step = height - (last?.height ?? 0)
        let scrolls = last?.scrolls == true || abs(height) > abs(value.translation.width)
        var pastEdge = last?.pastEdge ?? 0
        defer { drag = (value.startLocation, height, scrolls, pastEdge) }
        guard scrolls, step != 0, step * pastEdge <= 0 else { return }
        let visible = scrollView.contentView.bounds
        let end = max(document.frame.height - visible.height, 0)
        let wanted = visible.minY - step
        let offset = min(max(wanted, 0), end)
        pastEdge = offset == wanted ? 0 : step
        guard offset != visible.minY else { return }
        scrollView.contentView.scroll(to: NSPoint(x: visible.minX, y: offset))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        NotificationCenter.default.post(name: .scrollAreaDragged, object: scrollView)
    }
}
