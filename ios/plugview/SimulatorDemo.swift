#if targetEnvironment(simulator)
    import AVFoundation
    import SwiftUI
    import UIKit

    /// Screens to check in the simulator, which has no capture devices: launch with `-demo <name>`.
    ///
    /// `xcrun simctl launch <device> app.plugview.plugview.ipad -demo picker`
    enum SimulatorDemo: String, CaseIterable {
        case welcome, ready, readyOne, failed, denied, playing, picker, noSignal, blackPicture, noSound, fill, muted, settings, retro, recording

        static var requested: SimulatorDemo? {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-demo"), index + 1 < arguments.count else { return nil }
            return SimulatorDemo(rawValue: arguments[index + 1])
        }

        /// `-landscape` lays the screen out at landscape size, turned sideways.
        ///
        /// The headless simulator cannot rotate, and iPadOS refuses programmatic rotation for an app that supports
        /// multitasking. Popovers do not turn with it.
        static var isLandscape: Bool { ProcessInfo.processInfo.arguments.contains("-landscape") }
    }

    /// SMPTE-style bars, standing in for a card's 1080p picture: 16:9 for the aspect gravities, stretched for `.resize`.
    struct TestPattern: View {
        let gravity: AVLayerVideoGravity

        private static let colors: [Color] = [
            Color(white: 0.75), Color(red: 0.75, green: 0.75, blue: 0), Color(red: 0, green: 0.75, blue: 0.75), Color(red: 0, green: 0.75, blue: 0),
            Color(red: 0.75, green: 0, blue: 0.75), Color(red: 0.75, green: 0, blue: 0), Color(red: 0, green: 0, blue: 0.75),
        ]

        var body: some View {
            let bars = HStack(spacing: 0) { ForEach(Self.colors.indices, id: \.self) { Self.colors[$0] } }
            Group {
                if gravity == .resize { bars } else { bars.aspectRatio(16 / 9, contentMode: gravity == .resizeAspectFill ? .fill : .fit) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .background(Color.black)
        }
    }
#endif

#if targetEnvironment(simulator)
    extension View {
        /// See `SimulatorDemo.isLandscape`.
        @ViewBuilder func simulatorLandscape() -> some View {
            if SimulatorDemo.isLandscape {
                GeometryReader { geometry in
                    self.frame(width: geometry.size.height, height: geometry.size.width)
                        .rotationEffect(.degrees(-90))
                        .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                }
                .ignoresSafeArea()
            } else {
                self
            }
        }
    }
#endif
