import AVFoundation
import PlugviewCore

/// Reads the capture devices macOS currently exposes.
public enum DeviceCatalog {
    public static func videoDevices() -> [DeviceInfo] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.external], mediaType: .video, position: .unspecified)
            .devices.map(makeDeviceInfo)
    }

    public static func audioDevices() -> [DeviceInfo] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified)
            .devices.map(makeDeviceInfo)
    }

    /// The mode plugview would start a video device in (`choice`, or the best), without starting it.
    public static func mode(ofVideoDevice uniqueID: String, choice: ModeChoice? = nil) -> VideoMode? {
        let modes = videoModes(ofVideoDevice: uniqueID)
        return modeIndex(in: modes, choice: choice).map { modes[$0] }
    }

    /// Every format a video device offers; empty once it is unplugged.
    public static func videoModes(ofVideoDevice uniqueID: String) -> [VideoMode] {
        AVCaptureDevice(uniqueID: uniqueID)?.formats.map(VideoMode.init(format:)) ?? []
    }

    /// Whether a device is still plugged in; `false` once it is gone.
    public static func isConnected(uniqueID: String) -> Bool {
        AVCaptureDevice(uniqueID: uniqueID)?.isConnected ?? false
    }

    public static func printDevices() {
        printSection("Video devices", videoDevices(), showsModes: true)
        print("")
        printSection("Audio inputs", audioDevices())
    }

    private static func printSection(_ title: String, _ devices: [DeviceInfo], showsModes: Bool = false) {
        print("\(title):")
        if devices.isEmpty { print("  (none)") }
        for device in devices {
            print("  \(device.name)  [\(device.transport)]  id: \(device.uniqueID)")
            let modes = showsModes ? pickableModes(in: videoModes(ofVideoDevice: device.uniqueID)) : []
            if !modes.isEmpty { print("    modes: \(modes.map(\.key).joined(separator: ", "))") }
        }
    }

    private static func makeDeviceInfo(_ device: AVCaptureDevice) -> DeviceInfo {
        DeviceInfo(uniqueID: device.uniqueID, name: device.localizedName, modelID: device.modelID, transport: transport(of: device))
    }

    #if os(macOS)
        private static func transport(of device: AVCaptureDevice) -> DeviceTransport {
            device.isContinuityCamera ? .wireless : transport(fromFourCC: device.transportType)
        }

        /// Maps a Core Audio transport FourCC (the `transportType` property) to a transport.
        private static func transport(fromFourCC code: Int32) -> DeviceTransport {
            switch UInt32(bitPattern: code) {
            case kAudioDeviceTransportTypeUSB: .usb
            case kAudioDeviceTransportTypeBuiltIn: .builtIn
            case kAudioDeviceTransportTypeVirtual: .virtual
            default: .other
            }
        }
    #else
        /// iPadOS has no `transportType`: an `.external` device there is a USB-C (UVC) card, anything else is built in.
        private static func transport(of device: AVCaptureDevice) -> DeviceTransport {
            device.deviceType == .external ? .usb : .builtIn
        }
    #endif
}
