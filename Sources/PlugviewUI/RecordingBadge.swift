import PlugviewCore
import SwiftUI

/// The running length of a recording, ticking once a second.
struct RecordingTime: View {
    let startedAt: Date

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1)) { context in
            let text = elapsedTimeText(seconds: context.date.timeIntervalSince(startedAt))
            Text(text).monospacedDigit().accessibilityLabel(localized("Recording time")).accessibilityValue(text)
        }
    }
}

/// A small "REC 0:12" tag over the video while the controls are hidden, so a recording is never forgotten.
public struct RecordingBadge: View {
    private let startedAt: Date
    @State private var isLit = true
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionOn

    public init(startedAt: Date) {
        self.startedAt = startedAt
    }

    public var body: some View {
        HStack(spacing: 7) {
            Circle().fill(Palette.tally).frame(width: 8, height: 8).opacity(isLit ? 1 : 0.3)
            Text(localized("REC")).tracking(1.4).accessibilityHidden(true)
            RecordingTime(startedAt: startedAt)
        }
        .font(BrandFonts.mono(12, .medium))
        .foregroundStyle(Palette.bone)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .panelChrome(cornerRadius: 15)
        .onAppear {
            // Reduce Motion: a steady light instead of the blink.
            guard !isReduceMotionOn else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever()) { isLit = false }
        }
        .accessibilityElement(children: .combine)
    }
}
