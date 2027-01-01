import Foundation
import PlugviewCore
import Testing

@testable import PlugviewUI

@MainActor
@Suite struct ProAccessTests {
    @Test func onlyAnActiveLicenseUnlocksPro() {
        #expect(LicenseStatus.none.proAccess == .locked)
        #expect(LicenseStatus.expired.proAccess == .locked)
        #expect(LicenseStatus.active(refreshedUntil: .now).proAccess == .unlocked)
        #expect(ProAccess.preview.isAllowed && ProAccess.unlocked.isAllowed && !ProAccess.locked.isAllowed)
    }

    /// Anything that fixes the picture is free; only the look is held back.
    @Test func aLockedSetupLosesOnlyItsLook() {
        let setup = PictureSetup(
            aspect: .standard4x3, cropsToShape: true, usesWholePixels: true, look: .crt, lookStrength: .strong, expandsLimitedRange: true, audioDelayMs: 40)
        var withoutLook = setup
        withoutLook.look = .none
        #expect(setup.allowed(by: .locked) == withoutLook)
        #expect(setup.allowed(by: .preview) == setup && setup.allowed(by: .unlocked) == setup)
    }

    /// Locking must not overwrite what the user saved: it returns with Pro.
    @Test func lockingChangesNoSavedChoice() {
        let options = PlayerOptions()
        options.load {
            $0.look = .crt
            $0.allowsRecording = true
            $0.keepsReplay = true
        }
        var changeCount = 0
        options.onChange = { changeCount += 1 }
        options.proAccess = .locked
        #expect(options.look == .crt && options.allowsRecording && options.keepsReplay && changeCount == 0)
    }

    @Test func theAppHearsEveryLicenseChange() {
        let license = LicenseModel()
        var heard: [ProAccess] = []
        license.onStatusChange = { heard.append(license.status.proAccess) }
        license.status = .active(refreshedUntil: .now)
        license.status = .none
        #expect(heard == [.unlocked, .locked])
    }
}
