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

    /// Two hours of sound from a card whose clock runs fast or slow: the wait stays near its target, without one skipped
    /// buffer or hole, even with buffers arriving up to 4 ms late.
    @Test(arguments: [0.9997, 1, 1.0003], [0, 100, 300]) func soundKeepsItsWaitAgainstDrift(cardSpeed: Double, delayMs: Int) {
        var queue = SoundQueue(delayMs: delayMs, sampleRate: 48_000)
        let bufferFrames = 512.0
        let target = Double(queue.targetFrames)
        var random = SystemRandomNumberGenerator()
        var waiting = 0.0
        var rate = 1.0
        var lateness = 0.0
        for index in 0..<(2 * 3600 * 48_000 / 512) {
            let nextLateness = Double.random(in: 0...192, using: &random)
            waiting -= (bufferFrames / cardSpeed + nextLateness - lateness) * rate
            lateness = nextLateness
            switch queue.next(waitingFrames: Int(waiting)) {
            case .play(let newRate):
                rate = newRate
                waiting += bufferFrames
            case .playAfterSilence(let frames):
                if index > 0 {
                    Issue.record("a hole at buffer \(index)")
                    return
                }
                waiting = Double(frames) + bufferFrames
            case .skip:
                Issue.record("a skipped buffer at \(index)")
                return
            }
            if index > 2_000, abs(waiting - bufferFrames - target) > 6 * 48 {
                Issue.record("\((waiting - bufferFrames) / 48) ms waiting at buffer \(index)")
                return
            }
        }
    }

    @Test func soundSkipsOnlyWhenFarTooMuchWaits() {
        var queue = SoundQueue(delayMs: 0, sampleRate: 48_000)
        #expect(queue.next(waitingFrames: 0) == .playAfterSilence(frameCount: 480))
        #expect(queue.next(waitingFrames: 480 + 80 * 48) == .skip)
        guard case .play(let rate) = queue.next(waitingFrames: 480 + 50 * 48) else {
            Issue.record("expected to play")
            return
        }
        #expect(rate > 1 && rate <= 1.004)
    }
}
