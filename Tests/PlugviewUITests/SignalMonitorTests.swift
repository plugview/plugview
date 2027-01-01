import PlugviewCore
import Testing

@testable import PlugviewUI

/// A card that sends nothing.
private final class SilentSource: SignalSource {
    func sampleSignal() async -> SignalSample? { nil }
    func audioLevel() async -> Float? { nil }
}

@MainActor
@Suite struct SignalMonitorTests {
    /// Runs the monitor on a dead signal long enough to declare it lost, and returns how often it reopened the card.
    private func reopens(isHidden: Bool) async throws -> Int {
        let monitor = SignalMonitor(capture: SilentSource(), controls: ControlsModel())
        var count = 0
        monitor.reopen = { _ in count += 1 }
        monitor.isHidden = { isHidden }
        monitor.didStart(deviceName: "card", hasAudio: false)
        try await Task.sleep(for: .seconds(Tuning.noSignalAfterSeconds + 1.5))
        monitor.stop()
        return count
    }

    @Test func aVisiblePictureThatStopsReopensTheCard() async throws {
        #expect(try await reopens(isHidden: false) >= 1)
    }

    /// A locked screen stops the frames too; reopening then cut recordings into pieces.
    @Test func aHiddenPictureIsNotALostSignal() async throws {
        #expect(try await reopens(isHidden: true) == 0)
    }
}
