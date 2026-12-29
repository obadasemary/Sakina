import SakinaKit
import Testing

struct SliderStepTests {
    @Test(arguments: [(20, 5), (100, 10), (240, 12), (600, 30), (7200, 60)])
    func seeksByAPartOfTheLength(length: Double, step: Double) {
        #expect(SliderStep.seek(length: length) == step)
    }

    @Test(arguments: [0, -5, .infinity, .nan])
    func doesNotSeekWithoutALength(length: Double) {
        #expect(SliderStep.seek(length: length) == 0)
    }

    @Test func staysInsideTheRange() {
        #expect(SliderStep.value(0.5, movedBy: SliderStep.fraction, in: 0...1) == 0.5625)
        #expect(SliderStep.value(0.98, movedBy: SliderStep.fraction, in: 0...1) == 1)
        #expect(SliderStep.value(0.02, movedBy: -SliderStep.fraction, in: 0...1) == 0)
    }
}
