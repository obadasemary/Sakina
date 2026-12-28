import SwiftUI

struct SecondTicks<ID: Equatable, Content: View>: View {
    private static var redrawDelay: TimeInterval { 0.02 }

    let id: ID
    let untilNext: () -> TimeInterval
    @ViewBuilder let content: () -> Content

    @State private var ticks = 0

    var body: some View {
        let _ = ticks
        content()
            .task(id: id) {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(untilNext() + Self.redrawDelay), tolerance: .milliseconds(20))
                    ticks &+= 1
                }
            }
    }
}
