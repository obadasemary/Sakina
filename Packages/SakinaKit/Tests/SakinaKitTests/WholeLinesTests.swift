import SakinaKit
import Testing

struct WholeLinesTests {
    @Test(arguments: [(60, 2), (59, 1), (89.5, 2), (89.9, 3), (90, 3), (10, 1), (0, 1), (-5, 1), (.infinity, 1)])
    func showsOnlyLinesThatFit(height: Double, lines: Int) {
        #expect(WholeLines.fitting(height, lineHeight: 30) == lines)
    }

    @Test(arguments: [(0, 0), (14, 0), (16, 30), (65, 60), (118, 120), (140, 120), (-8, 0)])
    func settlesOnTheNearestLineInsideTheText(offset: Double, settled: Double) {
        #expect(WholeLines.settled(offset, lineHeight: 30, end: 120) == settled)
    }

    @Test(arguments: [(3, 1), (4, 2), (12, 2), (30, 2), (48, 3)])
    func theRecitedLineIsAlwaysShown(count: Int, visible: Int) {
        let lines = WholeLines(count: count, visible: visible)
        for step in 0..<1000 {
            let progress = Double(step) / 1000
            let recited = Int(progress * Double(count))
            let first = lines.first(at: progress)
            #expect((first..<first + visible).contains(recited))
        }
    }

    @Test func startsAtTheFirstLineAndEndsAtTheLast() {
        let lines = WholeLines(count: 12, visible: 2)
        #expect(lines.first(at: 0) == 0)
        #expect(lines.first(at: 1) == 10)
        #expect(lines.nextChange(after: 10) == nil)
    }

    @Test(arguments: [(12, 2), (30, 2), (48, 3), (5, 1)])
    func eachChangeMovesByOneLine(count: Int, visible: Int) throws {
        let lines = WholeLines(count: count, visible: visible)
        for first in 0..<(count - visible) {
            let next = try #require(lines.nextChange(after: first))
            #expect(next < 1)
            #expect(lines.first(at: next + 1e-9) == first + 1)
            #expect(lines.first(at: next - 1e-9) == first)
        }
    }

    @Test func aVerseThatFitsDoesNotMove() {
        let lines = WholeLines(count: 2, visible: 3)
        #expect(lines.first(at: 0.9) == 0)
        #expect(lines.nextChange(after: 0) == nil)
    }
}
