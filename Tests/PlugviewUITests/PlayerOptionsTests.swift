import PlugviewCore
import Testing

@testable import PlugviewUI

/// The Mac saves choices per card from `onChange`, so loading another card's choices must not look like a change.
@MainActor
@Suite struct PlayerOptionsTests {
    @Test func aChoiceIsReportedAtOnce() {
        let options = PlayerOptions()
        var reported: [AspectPreset] = []
        options.onChange = { reported.append(options.aspect) }
        options.aspect = .standard4x3
        #expect(reported == [.standard4x3])
    }

    @Test func loadingSavedChoicesReportsNothing() {
        let options = PlayerOptions()
        var changeCount = 0
        options.onChange = { changeCount += 1 }
        options.load {
            $0.aspect = .retro8x7
            $0.cropsToShape = true
        }
        #expect(options.aspect == .retro8x7 && options.cropsToShape)
        #expect(changeCount == 0)
        options.keepsReplay = true
        #expect(changeCount == 1)
    }
}
