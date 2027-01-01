import Foundation
import PlugviewCore
import Testing

@Suite struct ClipAndPictureTests {
    @Test func namesTellTheKindOfClip() {
        #expect(ClipKind(fileName: "plugview 2026-12-05 at 19.05.12.mov") == .recording)
        #expect(ClipKind(fileName: "plugview replay 2026-12-05 at 19.05.12.mov") == .replay)
        #expect(ClipKind(fileName: "plugview clip 2026-12-05 at 19.05.12.mov") == .trim)
        #expect(ClipKind(fileName: "plugview 2026-12-05 at 19.05.12.png") == .screenshot)
    }

    @Test func otherFilesAreNeverClips() {
        for name in [
            "holiday.mov", "plugview.mov", "plugview notes.mov", "plugview 2026-12-05 at 19.05.12.txt", "my plugview 2026-12-05 at 1.mov", "plugview ",
        ] {
            #expect(ClipKind(fileName: name) == nil, "\(name)")
        }
    }

    @Test func wholePixelsUseTheLargestMultipleThatFits() throws {
        let size = try #require(wholePixelSize(videoWidth: 1280, videoHeight: 720, aspectRatio: nil, availableWidth: 3840, availableHeight: 2160))
        #expect(size == (3840, 2160))
        let smaller = try #require(wholePixelSize(videoWidth: 1280, videoHeight: 720, aspectRatio: nil, availableWidth: 3000, availableHeight: 1900))
        #expect(smaller == (2560, 1440))
        let retro = try #require(wholePixelSize(videoWidth: 720, videoHeight: 480, aspectRatio: 4.0 / 3, availableWidth: 2560, availableHeight: 1440))
        #expect(retro == (1920, 1440))
    }

    @Test func wholePixelsGiveUpWhenThePictureIsLargerThanTheWindow() {
        #expect(wholePixelSize(videoWidth: 1920, videoHeight: 1080, aspectRatio: nil, availableWidth: 1600, availableHeight: 900) == nil)
        #expect(wholePixelSize(videoWidth: 0, videoHeight: 0, aspectRatio: nil, availableWidth: 1600, availableHeight: 900) == nil)
    }

    @Test func scanlinesAreEvenAndNeverFillTheScreen() {
        let lines = lineDarkness(pixelCount: 1440, lineCount: 240, opacity: 0.4)
        #expect(lines.count == 1440)
        #expect(Array(lines[0..<6]) == [0, 0, 0, 0, 0.4, 0.4])
        #expect(Array(lines[6..<12]) == Array(lines[0..<6]))
        let tiny = lineDarkness(pixelCount: 100, lineCount: 240, opacity: 0.4)
        #expect(tiny.filter { $0 > 0 }.count == 50)
        #expect(lineDarkness(pixelCount: 0, lineCount: 240, opacity: 0.4).isEmpty)
    }

    @Test func savingAProfileWithAKnownNameReplacesIt() {
        let first = savingProfile(named: "SNES", setup: PictureSetup(aspect: .retro8x7), in: [])
        let second = savingProfile(named: "Switch", setup: PictureSetup(), in: first)
        let third = savingProfile(named: "snes", setup: PictureSetup(aspect: .standard4x3, look: .crt), in: second)
        #expect(third.map(\.name) == ["snes", "Switch"])
        #expect(third[0].id == first[0].id)
        #expect(third[0].setup.look == .crt)
    }

    @Test func profileNamesAreTrimmedAndNeverBlank() {
        #expect(ConsoleProfile.normalizedName("  PS2 \n") == "PS2")
        #expect(ConsoleProfile.normalizedName("   ") == nil)
        #expect(ConsoleProfile.normalizedName(String(repeating: "a", count: 99))?.count == ConsoleProfile.maxNameLength)
    }

    /// Two hours of sound from a card whose clock runs 300 ppm fast or slow stays near the chosen delay.
    ///
    /// A buffer counts as waiting until all of it has played, as the audio engine reports it.
    @Test(arguments: [0.9997, 1, 1.0003], [10, 100, 300]) func delayedSoundHoldsItsDelayAgainstDrift(playbackRate: Double, delayMs: Int) {
        let queue = DelayQueue(delayMs: delayMs, sampleRate: 48_000)
        let bufferFrames = 512
        let target = Double(delayMs) * 48
        var waiting = 0.0
        var skips = 0
        var gaps = 0
        for index in 0..<(2 * 3600 * 48_000 / bufferFrames) {
            waiting = max(0, waiting - Double(bufferFrames) * playbackRate)
            let counted = Int((waiting / Double(bufferFrames)).rounded(.up)) * bufferFrames
            switch queue.next(queuedFrames: counted, bufferFrames: bufferFrames) {
            case .play: waiting += Double(bufferFrames)
            case .playAfterSilence(let count):
                waiting += Double((count + 1) * bufferFrames)
                if index > 0 { gaps += 1 }
            case .skip: skips += 1
            }
            if waiting > target + 0.06 * 48_000 {
                Issue.record("\(waiting / 48) ms waiting at buffer \(index)")
                return
            }
        }
        // 300 ppm over two hours is about 2.2 s: one short correction every half minute at worst.
        #expect(skips < 250)
        #expect(gaps < 250)
    }
}
