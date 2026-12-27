import SwiftUI

struct CentredNotch: Layout {
    let limit: CGSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = proposal.replacingUnspecifiedDimensions(by: limit)
        return CGSize(width: size.width, height: min(size.height, limit.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let size = ProposedViewSize(width: min(bounds.width, limit.width), height: bounds.height)
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: size)
        }
    }
}

struct CentredStrip: Shape {
    var width: CGFloat

    var animatableData: CGFloat {
        get { width }
        set { width = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.midX - width / 2, y: rect.minY, width: width, height: rect.height))
    }
}

extension View {
    func centredNotch(limit: CGSize) -> some View {
        CentredNotch(limit: limit) { self }
    }
}
