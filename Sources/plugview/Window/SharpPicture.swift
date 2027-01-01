import CoreVideo
import QuartzCore

/// The picture for Sharp pixels: each frame of the card in a plain layer, enlarged without smoothing.
///
/// The preview layer always smooths what it enlarges, whatever its `magnificationFilter` says. The layer shows the
/// capture buffer's own memory, so frames are still not copied. `@unchecked Sendable`: Core Animation layers may be
/// changed from any thread inside a transaction, and only `contents` is touched off the main thread.
final class SharpPicture: @unchecked Sendable {
    let layer = CALayer()

    init() {
        layer.magnificationFilter = .nearest
        layer.masksToBounds = true
        layer.isHidden = true
    }

    /// Call on the capture queue.
    func show(_ image: CVPixelBuffer) {
        set(CVPixelBufferGetIOSurface(image)?.takeUnretainedValue())
    }

    /// Lets go of the last frame, so a card that comes back never starts on an old picture.
    func clear() {
        set(nil)
    }

    private func set(_ contents: Any?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = contents
        CATransaction.commit()
    }
}
