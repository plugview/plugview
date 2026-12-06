/// A recording's length for the controls bar: `0:07`, `12:34`, `1:02:03`.
public func elapsedTimeText(seconds: Double) -> String {
    let total = max(0, Int(seconds))
    let hours = total / 3600
    let minutes = total / 60 % 60
    let secondsPart = total % 60
    let paddedSeconds = secondsPart < 10 ? "0\(secondsPart)" : "\(secondsPart)"
    guard hours > 0 else { return "\(minutes):\(paddedSeconds)" }
    let paddedMinutes = minutes < 10 ? "0\(minutes)" : "\(minutes)"
    return "\(hours):\(paddedMinutes):\(paddedSeconds)"
}
