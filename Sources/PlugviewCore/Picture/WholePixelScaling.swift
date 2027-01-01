/// The largest picture, in screen pixels, whose every video pixel covers the same whole number of screen pixels.
///
/// `aspectRatio` is the chosen shape (`nil` keeps the card's own): lines are what must stay even, so the height is the
/// whole multiple and the width follows the shape. `nil` when the picture does not fit even once: scale it to fit
/// instead.
public func wholePixelSize(
    videoWidth: Int, videoHeight: Int, aspectRatio: Double?, availableWidth: Double, availableHeight: Double
) -> (width: Double, height: Double)? {
    guard videoWidth > 0, videoHeight > 0, availableWidth > 0, availableHeight > 0 else { return nil }
    let baseHeight = Double(videoHeight)
    let baseWidth = aspectRatio.map { $0 * baseHeight } ?? Double(videoWidth)
    let multiple = min(availableWidth / baseWidth, availableHeight / baseHeight).rounded(.down)
    guard multiple >= 1 else { return nil }
    return ((baseWidth * multiple).rounded(), baseHeight * multiple)
}
