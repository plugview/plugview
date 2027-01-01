import AVFoundation

/// Camera and microphone access.
///
/// From a terminal, macOS grants it to the terminal app.
public enum Permissions {
    /// Whether macOS has not asked the user yet, so asking now shows a prompt.
    public static func isUndetermined(for mediaType: AVMediaType) -> Bool {
        AVCaptureDevice.authorizationStatus(for: mediaType) == .notDetermined
    }

    /// Whether the user (or a profile) has refused it; only System Settings can change that.
    public static func isDenied(for mediaType: AVMediaType) -> Bool {
        [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: mediaType))
    }

    public static func isGranted(for mediaType: AVMediaType) async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: mediaType) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: mediaType)
        case .denied, .restricted: false
        @unknown default: false
        }
    }

    public static let cameraDeniedMessage = """
        camera access is denied, so the capture card cannot be shown.
        Allow your terminal app in System Settings › Privacy & Security › Camera, then run plugview again.
        """

    public static let microphoneDeniedMessage =
        "microphone access is denied, continuing without sound. Allow it in System Settings › Privacy & Security › Microphone."
}
