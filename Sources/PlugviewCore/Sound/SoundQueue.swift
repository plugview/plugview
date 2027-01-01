/// Keeps the card's sound a fixed, short time behind its arrival while the card's clock and the Mac's drift apart.
///
/// Everything is counted in audio frames waiting to play, read just before the next buffer is queued: that is how long
/// the buffer's sound will wait.
public struct SoundQueue: Sendable {
    public enum Step: Equatable, Sendable {
        /// Queue the buffer, playing at `rate` (1 is the card's own speed).
        case play(rate: Double)
        /// Queue this much silence first: at the start, and after the queue ran dry.
        case playAfterSilence(frameCount: Int)
        /// Skip the buffer: far too much is waiting, e.g. after the Mac stalled.
        case skip
    }

    /// The least that must wait, so a buffer that arrives a little late leaves no hole.
    public static let cushionMs = 10.0
    /// The most the speed changes, in either direction: 0.4 % is a fifteenth of a semitone.
    private static let maxRateChange = 0.004
    /// Speed change per millisecond away from the target.
    private static let rateChangePerMs = 0.0004
    private static let skipMs = 60.0

    public let targetFrames: Int
    private let framesPerMs: Double
    /// The waiting time follows arrival jitter; its average shows the drift.
    private var averageErrorMs = 0.0

    public init(delayMs: Int, sampleRate: Double) {
        framesPerMs = sampleRate / 1000
        targetFrames = Int((Self.cushionMs + Double(max(0, delayMs))) * framesPerMs)
    }

    public mutating func next(waitingFrames: Int) -> Step {
        guard waitingFrames > 0 else {
            averageErrorMs = 0
            return .playAfterSilence(frameCount: targetFrames)
        }
        let errorMs = Double(waitingFrames - targetFrames) / framesPerMs
        guard errorMs < Self.skipMs else { return .skip }
        averageErrorMs += (errorMs - averageErrorMs) * 0.02
        return .play(rate: 1 + min(Self.maxRateChange, max(-Self.maxRateChange, averageErrorMs * Self.rateChangePerMs)))
    }
}

public enum AudioDelay {
    /// The longest delay offered; TVs and projectors without a game mode add 50 to 200 ms.
    public static let maxMs = 300
    public static let stepMs = 10
}
