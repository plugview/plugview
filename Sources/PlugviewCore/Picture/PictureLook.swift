/// A screen look drawn over the picture (never into it): the frames, screenshots and recordings stay as sent.
public enum PictureLook: String, CaseIterable, Codable, Sendable {
    case none
    /// Dark lines between the 240 lines a retro console draws.
    case scanlines
    /// Scanlines, the fine upright stripes of a picture tube, and darker corners.
    case crt
    /// The fine grid between the pixels of a handheld's screen.
    case handheld
}

/// How strong a look is.
public enum LookStrength: String, CaseIterable, Codable, Sendable {
    case light, medium, strong

    /// How dark the darkest part of a line gets, from 0 to 1.
    public var opacity: Double {
        switch self {
        case .light: 0.22
        case .medium: 0.4
        case .strong: 0.6
        }
    }
}

/// Darkness (0…1) of each screen pixel along one side of the picture, for `lineCount` lines with a dark gap after each.
///
/// Lines snap to whole pixels so they all look alike. A picture too small to show them (under 2 pixels a line) uses
/// fewer, wider lines instead of a gray blur.
public func lineDarkness(pixelCount: Int, lineCount: Int, opacity: Double) -> [Double] {
    guard pixelCount > 0, lineCount > 0 else { return [] }
    let period = max(2, Int((Double(pixelCount) / Double(lineCount)).rounded()))
    let gap = max(1, period / 3)
    return (0..<pixelCount).map { $0 % period >= period - gap ? opacity : 0 }
}
