/// The shape the picture is shown in (roadmap 4.2, K11): the card's own, or one a console really sends inside a
/// 16:9 signal, such as a 4:3 retro console or the Steam Deck's 16:10.
///
/// Applied by sizing the zero-copy preview layer, so no frame is touched.
public enum AspectPreset: String, CaseIterable, Codable, Sendable {
    /// The card's width and height as sent.
    case automatic
    case wide16x9
    case wide16x10
    case standard4x3
    /// The SNES and NES pixel aspect at 256×224.
    case retro8x7

    /// Width divided by height, or `nil` for the card's own shape.
    public var ratio: Double? {
        switch self {
        case .automatic: nil
        case .wide16x9: 16.0 / 9
        case .wide16x10: 16.0 / 10
        case .standard4x3: 4.0 / 3
        case .retro8x7: 8.0 / 7
        }
    }

    public var title: String {
        switch self {
        case .automatic: "Automatic"
        case .wide16x9: "16:9"
        case .wide16x10: "16:10"
        case .standard4x3: "4:3"
        case .retro8x7: "8:7"
        }
    }

    /// What each shape is for, shown under the picker.
    public var detail: String {
        switch self {
        case .automatic: "The shape the card sends"
        case .wide16x9: "TV consoles and PCs"
        case .wide16x10: "Steam Deck and many laptops"
        case .standard4x3: "Retro consoles and older games"
        case .retro8x7: "SNES and NES pixel shape"
        }
    }
}
