#if targetEnvironment(simulator)
    import AVFoundation
    import PlugviewCapture
    import SwiftUI
    import UIKit

    /// Screens to check in the simulator, which has no capture devices: launch with `-demo <name>`.
    ///
    /// `xcrun simctl launch <device> app.plugview.plugview.ipad -demo picker`
    enum SimulatorDemo: String, CaseIterable {
        case welcome, ready, readyOne, failed, denied, playing, picker, noSignal, blackPicture, noSound, fill, muted, settings, retro, recording, replay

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

    /// A real replay made from moving synthetic bars, so the encoder, the writer and the replay screen all run.
    enum DemoReplay {
        static func makeMovie() async throws -> URL {
            let replay = ReplayBuffer(seconds: 3)
            let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2)
            for index in 0..<150 {
                let time = CMTime(value: CMTimeValue(index), timescale: 30)
                if let frame = frame(index: index, at: time) { replay.appendVideo(frame) }
                if let format, let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1600) {
                    pcm.frameLength = 1600
                    replay.appendAudio(pcm, at: time)
                }
            }
            let url = URL.temporaryDirectory.appending(path: "demo replay.mov")
            try await replay.exportMovie(to: url)
            return url
        }

        /// A BGRA frame with a bright bar that moves across, so playback visibly plays.
        private static func frame(index: Int, at time: CMTime) -> CMSampleBuffer? {
            let width = 640
            let height = 360
            var pixelBuffer: CVPixelBuffer?
            let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
            guard CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, attributes, &pixelBuffer) == kCVReturnSuccess, let buffer = pixelBuffer
            else { return nil }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let base = CVPixelBufferGetBaseAddress(buffer) {
                let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
                let pixels = base.assumingMemoryBound(to: UInt8.self)
                let barX = index * 4 % width
                for y in 0..<height {
                    for x in 0..<width {
                        let offset = y * bytesPerRow + x * 4
                        let isBar = abs(x - barX) < 24
                        pixels[offset] = isBar ? 0 : 40
                        pixels[offset + 1] = isBar ? 176 : 30
                        pixels[offset + 2] = isBar ? 255 : 20
                        pixels[offset + 3] = 255
                    }
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            var format: CMVideoFormatDescription?
            guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: buffer, formatDescriptionOut: &format) == noErr, let format
            else { return nil }
            var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 30), presentationTimeStamp: time, decodeTimeStamp: .invalid)
            var sample: CMSampleBuffer?
            CMSampleBufferCreateReadyWithImageBuffer(
                allocator: nil, imageBuffer: buffer, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sample)
            return sample
        }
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
