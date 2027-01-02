import PlugviewCore
import PlugviewUI
import Testing

@MainActor
@Suite struct AudioInputTests {
    let card = DeviceInfo(uniqueID: "video", name: "4kVidCap", modelID: "", transport: .usb)
    let line = DeviceInfo(uniqueID: "line", name: "AudCap LINE IN", modelID: "", transport: .usb)
    let hdmi = DeviceInfo(uniqueID: "hdmi", name: "AudCap", modelID: "", transport: .usb)

    @Test func manualPickOverridesAmbiguityAndLaunchQuery() {
        let inputs = [line, hdmi]
        #expect(playbackAudio(from: inputs, for: card, selectedID: nil, launchQuery: nil) == nil)
        #expect(playbackAudio(from: inputs, for: card, selectedID: hdmi.uniqueID, launchQuery: "LINE") == hdmi)
        #expect(playbackAudio(from: inputs, for: card, selectedID: nil, launchQuery: "LINE") == line)
    }

    @Test func missingInputDoesNotPlayAnotherSource() {
        let mic = DeviceInfo(uniqueID: "hdmi", name: "Microphone", modelID: "", transport: .builtIn)
        #expect(playbackAudio(from: [mic, line], for: card, selectedID: hdmi.uniqueID, launchQuery: nil) == nil)
        #expect(playbackAudio(from: [line], for: card, selectedID: nil, launchQuery: nil) == line)
    }

    @Test func audioChangesWaitForRecordingReplayAndCapture() {
        let model = ControlsModel()
        model.recordingStartedAt = .now
        #expect(!model.canChangeAudioInput)
        model.recordingStartedAt = nil
        model.isShowingReplay = true
        #expect(!model.canChangeAudioInput)
        model.isShowingReplay = false
        model.isChangingCapture = true
        #expect(!model.canChangeAudioInput)
        model.isChangingCapture = false
        #expect(model.canChangeAudioInput)
    }

    @Test func menuOffersAResetEvenAfterDisconnection() {
        let model = ControlsModel()
        model.audioInputs = [hdmi]
        #expect(!model.showsAudioInputMenu)
        model.audioInputs.append(line)
        #expect(model.showsAudioInputMenu)
        model.audioInputID = hdmi.uniqueID
        model.audioInputs = []
        #expect(model.showsAudioInputMenu)
        model.isMiniPlayer = true
        #expect(!model.showsAudioInputMenu)
    }
}
