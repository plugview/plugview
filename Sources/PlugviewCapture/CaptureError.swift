import Foundation

public enum CaptureError: Error, CustomStringConvertible {
    case deviceUnavailable(id: String)
    case cannotOpen(name: String, cause: any Error)
    case cannotAdd(name: String)
    case noVideoFormats(name: String)

    public var description: String {
        switch self {
        case .deviceUnavailable(let id): "device \(id) is no longer available"
        case .cannotOpen(let name, let cause): "cannot open \(name): \(cause.localizedDescription)"
        case .cannotAdd(let name): "\(name) cannot be added to the capture session (is another app using it?)"
        case .noVideoFormats(let name): "\(name) reports no video formats"
        }
    }
}
