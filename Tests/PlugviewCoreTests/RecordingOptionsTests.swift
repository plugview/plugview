import PlugviewCore
import Testing

@Suite struct RecordingOptionsTests {
    @Test func automaticLeavesTheBitRateToTheSystem() {
        #expect(RecordingQuality.automatic.bitRate(width: 1920, height: 1080, frameRate: 60) == nil)
    }

    @Test func bitRatesFollowTheMode() throws {
        let high = try #require(RecordingQuality.high.bitRate(width: 1920, height: 1080, frameRate: 60))
        let small = try #require(RecordingQuality.small.bitRate(width: 1920, height: 1080, frameRate: 60))
        #expect((23_500_000...24_500_000).contains(high))
        #expect((7_500_000...8_500_000).contains(small))
        #expect(try #require(RecordingQuality.high.bitRate(width: 1280, height: 720, frameRate: 60)) < high)
    }

    @Test func bitRatesStayWithinBoundsForOddModes() {
        #expect(RecordingQuality.small.bitRate(width: 640, height: 480, frameRate: 30) == 2_000_000)
        #expect(RecordingQuality.high.bitRate(width: 7680, height: 4320, frameRate: 120) == 100_000_000)
        #expect(RecordingQuality.high.bitRate(width: 1920, height: 1080, frameRate: .nan) == nil)
        #expect(RecordingQuality.high.bitRate(width: 0, height: 0, frameRate: 60) == nil)
    }

    @Test func rawValuesStayStableForSavedSettings() {
        #expect(RecordingQuality.allCases.map(\.rawValue) == ["automatic", "high", "small"])
        #expect(ReplayLength.allCases.map(\.rawValue) == [15, 30, 60])
    }
}
