import PlugviewCore
import Testing

@Suite struct AspectPresetTests {
    @Test func automaticKeepsTheCardShape() {
        #expect(AspectPreset.automatic.ratio == nil)
    }

    @Test func presetsHaveTheirRatios() {
        #expect(AspectPreset.wide16x9.ratio == 16.0 / 9)
        #expect(AspectPreset.wide16x10.ratio == 1.6)
        #expect(AspectPreset.standard4x3.ratio == 4.0 / 3)
        #expect(AspectPreset.retro8x7.ratio == 8.0 / 7)
    }

    @Test func rawValuesStayStableForSavedSettings() {
        #expect(AspectPreset.allCases.map(\.rawValue) == ["automatic", "wide16x9", "wide16x10", "standard4x3", "retro8x7"])
    }
}
