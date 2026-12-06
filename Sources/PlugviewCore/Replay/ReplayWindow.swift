/// How many of the oldest encoded frames instant replay can drop while still keeping at least `seconds` of video
/// that starts on a keyframe (a replay cannot start on any other frame).
///
/// `timestamps` are presentation times in seconds, oldest first; `isKeyframe` matches them one to one.
public func replayFramesToDrop(timestamps: [Double], isKeyframe: [Bool], keepingSeconds seconds: Double) -> Int {
    guard let newest = timestamps.last, timestamps.count == isKeyframe.count else { return 0 }
    var drop = 0
    for index in timestamps.indices where isKeyframe[index] {
        guard newest - timestamps[index] >= seconds else { break }
        drop = index
    }
    return drop
}
