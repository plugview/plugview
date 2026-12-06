import Foundation
import PlugviewCore
import Testing

@Suite struct RunningFrameRateTests {
    @Test func keepsTheFrameRateTheDeviceReadsBack() {
        #expect(runningFrameRate(readBack: 59.94, requested: 60) == 59.94)
    }

    /// A card unplugged mid-start reads back a zero (1 / 0 = infinity) or invalid (NaN) frame duration.
    @Test func fallsBackToTheRequestedRateWhenTheReadBackIsUnusable() {
        for readBack in [Double.infinity, -Double.infinity, Double.nan, 0, -1] {
            let rate = runningFrameRate(readBack: readBack, requested: 60)
            #expect(rate == 60)
            // The status line converts it to Int, which traps on infinity and NaN.
            #expect(VideoMode(width: 1920, height: 1080, maxFrameRate: rate, encoding: .native).summary == "1920×1080 @ 60 fps")
        }
    }
}

@Suite struct RunMarkerTests {
    private func makeMarker() -> RunMarker {
        RunMarker(directory: FileManager.default.temporaryDirectory.appending(path: "plugview-tests-\(UUID().uuidString)"))
    }

    @Test func aFirstLaunchReportsNothing() {
        let marker = makeMarker()
        #expect(marker.begin() == nil)
        marker.end()
    }

    @Test func aQuitLeavesNothingForTheNextLaunch() {
        let marker = makeMarker()
        _ = marker.begin()
        marker.note("playing UGREEN 25773")
        marker.end()
        #expect(marker.begin() == nil)
        marker.end()
    }

    @Test func aRunThatNeverQuitReportsItsLastEventAndTime() {
        let marker = makeMarker()
        _ = marker.begin(at: Date(timeIntervalSince1970: 100))
        marker.note("device disconnected: UGREEN 25773\nvideo", at: Date(timeIntervalSince1970: 200))
        // The next launch, after a crash: no end() in between.
        let unclean = marker.begin(at: Date(timeIntervalSince1970: 300))
        #expect(unclean == UncleanExit(lastSeen: Date(timeIntervalSince1970: 200), lastEvent: "device disconnected: UGREEN 25773 video"))
        // And the new run is now the one being watched.
        #expect(marker.begin() == UncleanExit(lastSeen: Date(timeIntervalSince1970: 300), lastEvent: "launched"))
        marker.end()
    }

    @Test func anUnreadableMarkerStillCountsAsAnUncleanExit() throws {
        let marker = makeMarker()
        _ = marker.begin()
        try Data("garbage".utf8).write(to: marker.url)
        #expect(marker.begin()?.lastEvent == "unknown")
        marker.end()
    }
}
