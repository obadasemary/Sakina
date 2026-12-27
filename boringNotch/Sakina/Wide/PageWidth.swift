import SakinaKit
import SwiftUI

extension EnvironmentValues {
    @Entry var pageWidth: CGFloat?

    var isNarrowPage: Bool {
        pageWidth.map { $0 < WideNotch.narrowPageLimit } ?? false
    }
}
