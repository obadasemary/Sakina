import SakinaKit
import SwiftUI

extension EnvironmentValues {
    @Entry var pageWidth: CGFloat?
    @Entry var menuClosings = 0

    var isColumn: Bool { pageWidth != nil }

    var isNarrowPage: Bool {
        pageWidth.map { $0 < WideNotch.narrowPageLimit } ?? false
    }
}

struct HasOpenMenu: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension View {
    func pageHeader(height: CGFloat? = nil) -> some View {
        modifier(PageHeader(height: height))
    }

    func pageArea() -> some View {
        modifier(PageArea())
    }
}

private struct PageHeader: ViewModifier {
    private static let columnHeight: CGFloat = 22

    let height: CGFloat?

    @Environment(\.isColumn) private var isColumn

    func body(content: Content) -> some View {
        content.frame(height: isColumn ? Self.columnHeight : height)
    }
}

private struct PageArea: ViewModifier {
    @Environment(\.isColumn) private var isColumn

    func body(content: Content) -> some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isColumn ? .top : .center)
    }
}
