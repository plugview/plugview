import PlugviewCore

/// What is on screen after a successful start.
public struct ActiveCapture: Sendable {
    public let videoName: String
    public let audioName: String?
    /// The running mode, with the frame rate read back from the device rather than the one requested.
    public let mode: VideoMode
}
