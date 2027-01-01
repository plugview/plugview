/// How much room a recording takes; `automatic` leaves the encoder's settings to the system.
public enum RecordingQuality: String, CaseIterable, Sendable {
    case automatic
    case high
    case small

    /// The video bit rate for a mode, or `nil` to let the system choose: about 24 Mb/s (high) and 8 Mb/s (small) at
    /// 1080p60, scaled with the pixels per second.
    public func bitRate(width: Int, height: Int, frameRate: Double) -> Int? {
        let bitsPerPixel: Double
        switch self {
        case .automatic: return nil
        case .high: bitsPerPixel = 0.193
        case .small: bitsPerPixel = 0.0643
        }
        let bitRate = Double(width) * Double(height) * frameRate * bitsPerPixel
        guard bitRate.isFinite, bitRate > 0 else { return nil }
        return Int(min(max(bitRate, 2_000_000), 100_000_000))
    }
}

/// How far back instant replay goes, in seconds.
public enum ReplayLength: Int, CaseIterable, Sendable {
    case seconds15 = 15
    case seconds30 = 30
    case seconds60 = 60
}
