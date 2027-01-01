#if os(macOS)
    import AppKit
    import PlugviewCore
    import SwiftUI

    /// Draws a screen look over the picture: dark lines and corners in layers of their own.
    ///
    /// The video layer below is never read or copied; the compositor blends these on top. Lines run the full length of
    /// one side, so each set is an image one pixel thick stretched along the other, which costs a few kilobytes.
    public final class PictureLookLayer: CALayer {
        private struct Drawn: Equatable {
            let look: PictureLook
            let strength: LookStrength
            let pixelWidth: Int
            let pixelHeight: Int
        }

        private let rows = CALayer()
        private let columns = CALayer()
        private let corners = CAGradientLayer()
        private var drawn: Drawn?

        public override init() {
            super.init()
            for lines in [rows, columns] {
                // Lines already sit on whole pixels; smoothing would blur them.
                lines.magnificationFilter = .nearest
                lines.minificationFilter = .nearest
                addSublayer(lines)
            }
            corners.type = .radial
            corners.startPoint = CGPoint(x: 0.5, y: 0.5)
            corners.endPoint = CGPoint(x: 1.15, y: 1.15)
            addSublayer(corners)
        }

        /// Core Animation copies layers this way for its presentation tree.
        public override init(layer: Any) {
            super.init(layer: layer)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("PictureLookLayer is created in code only")
        }

        /// Fits the look to the picture's rectangle; redraws only when something it depends on changed.
        public func show(_ look: PictureLook, strength: LookStrength, in frame: CGRect, scale: CGFloat) {
            self.frame = frame
            isHidden = look == .none
            for layer in [rows, columns, corners] { layer.frame = bounds }
            let drawing = Drawn(
                look: look, strength: strength, pixelWidth: Int((frame.width * scale).rounded()), pixelHeight: Int((frame.height * scale).rounded()))
            guard drawing != drawn else { return }
            drawn = drawing
            draw(drawing)
        }

        private func draw(_ drawing: Drawn) {
            let opacity = drawing.strength.opacity
            let lineCount = drawing.look == .handheld ? 144 : 240
            var rowDarkness: [Double] = []
            var columnDarkness: [Double] = []
            var cornerOpacity = 0.0
            switch drawing.look {
            case .none: break
            case .scanlines: rowDarkness = lineDarkness(pixelCount: drawing.pixelHeight, lineCount: lineCount, opacity: opacity)
            case .crt:
                rowDarkness = lineDarkness(pixelCount: drawing.pixelHeight, lineCount: lineCount, opacity: opacity)
                // A stripe every 3 pixels, as fine as the screen shows evenly.
                columnDarkness = lineDarkness(pixelCount: drawing.pixelWidth, lineCount: drawing.pixelWidth / 3, opacity: opacity * 0.45)
                cornerOpacity = opacity
            case .handheld:
                rowDarkness = lineDarkness(pixelCount: drawing.pixelHeight, lineCount: lineCount, opacity: opacity * 0.7)
                // Square cells: as many pixels across as down.
                let columnCount = drawing.pixelHeight > 0 ? drawing.pixelWidth * lineCount / drawing.pixelHeight : 0
                columnDarkness = lineDarkness(pixelCount: drawing.pixelWidth, lineCount: columnCount, opacity: opacity * 0.7)
            }
            rows.contents = Self.image(darkness: rowDarkness, isVertical: true)
            columns.contents = Self.image(darkness: columnDarkness, isVertical: false)
            corners.colors = [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: cornerOpacity)]
            corners.locations = [0, 0.62, 1]
        }

        /// Black with the given opacity per pixel, one pixel thick.
        private static func image(darkness: [Double], isVertical: Bool) -> CGImage? {
            guard !darkness.isEmpty else { return nil }
            let bytes = darkness.flatMap { [0, 0, 0, UInt8(($0 * 255).rounded())] }
            return CGDataProvider(data: Data(bytes) as CFData).flatMap {
                CGImage(
                    width: isVertical ? 1 : darkness.count, height: isVertical ? darkness.count : 1, bitsPerComponent: 8, bitsPerPixel: 32,
                    bytesPerRow: isVertical ? 4 : bytes.count, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil, shouldInterpolate: false,
                    intent: .defaultIntent)
            }
        }
    }

    /// A little test picture (the brand's bars) under a look, for the settings.
    struct LookPreview: NSViewRepresentable {
        let look: PictureLook

        func makeNSView(context: Context) -> LookPreviewView { LookPreviewView() }

        func updateNSView(_ nsView: LookPreviewView, context: Context) {
            nsView.look = look
            nsView.needsLayout = true
        }
    }

    final class LookPreviewView: NSView {
        var look = PictureLook.none
        private let bars = CAGradientLayer()
        private let lookLayer = PictureLookLayer()

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            let colors = Palette.bars.map { NSColor($0).cgColor }
            bars.colors = colors.flatMap { [$0, $0] }
            bars.locations = colors.indices.flatMap {
                [NSNumber(value: Double($0) / Double(colors.count)), NSNumber(value: Double($0 + 1) / Double(colors.count))]
            }
            bars.startPoint = CGPoint(x: 0, y: 0.5)
            bars.endPoint = CGPoint(x: 1, y: 0.5)
            layer?.addSublayer(bars)
            layer?.addSublayer(lookLayer)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("LookPreviewView is created in code only")
        }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            bars.frame = bounds
            // Drawn for a picture this small, lines would be one pixel; a quarter of the scale makes them readable.
            lookLayer.show(look, strength: .strong, in: bounds, scale: 0.75)
            CATransaction.commit()
        }
    }
#endif
