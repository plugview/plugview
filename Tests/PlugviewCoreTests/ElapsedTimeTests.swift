import PlugviewCore
import Testing

@Suite struct ElapsedTimeTests {
    @Test func showsMinutesAndPaddedSeconds() {
        #expect(elapsedTimeText(seconds: 0) == "0:00")
        #expect(elapsedTimeText(seconds: 7.9) == "0:07")
        #expect(elapsedTimeText(seconds: 754) == "12:34")
    }

    @Test func addsHoursPastAnHour() {
        #expect(elapsedTimeText(seconds: 3723) == "1:02:03")
    }

    @Test func clampsNegativeTimeToZero() {
        #expect(elapsedTimeText(seconds: -3) == "0:00")
    }
}
