/// Keeps delayed sound at its delay while the card's clock and the Mac's drift apart.
///
/// Everything is counted in audio frames. Before each buffer from the card is queued, `next` says what to do so that
/// what is waiting to play stays near the target.
public struct DelayQueue: Sendable {
    public enum Step: Equatable, Sendable {
        /// Queue the buffer.
        case play
        /// Queue this many silent buffers of the same size first: at the start, and after the queue ran dry.
        ///
        /// Never as one long buffer: it would count as waiting in full until its end, and the sound arriving meanwhile
        /// would be skipped as too much.
        case playAfterSilence(bufferCount: Int)
        /// Skip the buffer: too much is waiting.
        case skip
    }

    public var targetFrames: Int
    /// How far past the target the queue may grow before a buffer is skipped.
    private let toleranceFrames: Int

    public init(delayMs: Int, sampleRate: Double) {
        targetFrames = Int(Double(max(0, delayMs)) / 1000 * sampleRate)
        toleranceFrames = Int(0.04 * sampleRate)
    }

    public func next(queuedFrames: Int, bufferFrames: Int) -> Step {
        if queuedFrames <= 0 {
            return .playAfterSilence(bufferCount: bufferFrames > 0 ? Int((Double(targetFrames) / Double(bufferFrames)).rounded()) : 0)
        }
        return queuedFrames > targetFrames + toleranceFrames ? .skip : .play
    }
}

public enum AudioDelay {
    /// The longest delay offered; TVs and projectors without a game mode add 50 to 200 ms.
    public static let maxMs = 300
    public static let stepMs = 10
}
