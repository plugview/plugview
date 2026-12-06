/// One look at the signal: a frame arrived, with its brightest luma when the format allows reading it.
public struct SignalSample: Sendable, Equatable {
    public let maxLuma: Int?

    public init(maxLuma: Int?) {
        self.maxLuma = maxLuma
    }
}

/// What the signal watch reads from a playing card, off the display path; the Mac and iPad capture sessions both provide it.
public protocol SignalSource: AnyObject, Sendable {
    /// Whether a frame arrives within a second, and how bright it is; `nil` when none arrives.
    func sampleSignal() async -> SignalSample?
    /// The card audio's loudest channel right now, in dB (about -120 for digital silence); `nil` without card audio.
    func audioLevel() async -> Float?
}
