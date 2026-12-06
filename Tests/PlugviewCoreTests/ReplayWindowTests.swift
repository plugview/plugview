import PlugviewCore
import Testing

@Suite struct ReplayWindowTests {
    /// Frames at 10 fps with a keyframe every second.
    private func frames(seconds: Int) -> (timestamps: [Double], keyframes: [Bool]) {
        let count = seconds * 10
        return ((0..<count).map { Double($0) / 10 }, (0..<count).map { $0 % 10 == 0 })
    }

    @Test func keepsEverythingWhileShorterThanTheWindow() {
        let (timestamps, keyframes) = frames(seconds: 5)
        #expect(replayFramesToDrop(timestamps: timestamps, isKeyframe: keyframes, keepingSeconds: 30) == 0)
    }

    @Test func dropsUpToTheLastKeyframeThatStillCoversTheWindow() {
        let (timestamps, keyframes) = frames(seconds: 40)
        // Newest is 39.9 s; the latest keyframe at least 30 s before it is the one at 9.0 s (index 90).
        #expect(replayFramesToDrop(timestamps: timestamps, isKeyframe: keyframes, keepingSeconds: 30) == 90)
    }

    @Test func neverStartsOnANonKeyframe() {
        let timestamps = (0..<100).map { Double($0) / 10 }
        let keyframes = (0..<100).map { $0 == 0 }
        #expect(replayFramesToDrop(timestamps: timestamps, isKeyframe: keyframes, keepingSeconds: 2) == 0)
    }

    @Test func ignoresMismatchedInput() {
        #expect(replayFramesToDrop(timestamps: [0, 1], isKeyframe: [true], keepingSeconds: 1) == 0)
        #expect(replayFramesToDrop(timestamps: [], isKeyframe: [], keepingSeconds: 1) == 0)
    }
}
