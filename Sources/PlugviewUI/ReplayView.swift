import AVKit
import PlugviewCore
import SwiftUI

/// The instant replay screen: the last seconds play once, with Save to Photos and Close.
///
/// The live picture keeps running underneath, muted by the app while this is open.
public struct ReplayView: View {
    private let url: URL
    private let saveDestination: String
    private let length: ReplayLength
    private let onSave: () async -> Void
    private let onClose: () -> Void
    @State private var player: AVPlayer
    @State private var isSaving = false

    /// `saveDestination` names where Save puts it, translated: "Photos" on the iPad, the recordings folder on the Mac.
    public init(
        url: URL, saveDestination: String = localized("Photos"), length: ReplayLength = .seconds30, onSave: @escaping () async -> Void,
        onClose: @escaping () -> Void
    ) {
        self.url = url
        self.length = length
        self.saveDestination = saveDestination
        self.onSave = onSave
        self.onClose = onClose
        _player = State(initialValue: AVPlayer(url: url))
    }

    public var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text(localized("INSTANT REPLAY")).font(BrandFonts.mono(13, .medium)).tracking(2.6).foregroundStyle(Palette.signal)
                    .shadow(color: Palette.signal.opacity(0.5), radius: 6)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(localized("Last \(length.rawValue) seconds")).font(BrandFonts.mono(11)).foregroundStyle(Palette.muted)
            }
            VideoPlayer(player: player)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.line))
            HStack(spacing: 12) {
                Button(localized("Close"), action: onClose).buttonStyle(BrandButtonStyle(isPrimary: false)).keyboardShortcut(.cancelAction)
                Button {
                    isSaving = true
                    Task {
                        await onSave()
                        isSaving = false
                    }
                } label: {
                    Label(isSaving ? localized("Saving…") : localized("Save to \(saveDestination)"), systemImage: "square.and.arrow.down")
                }
                .buttonStyle(BrandButtonStyle(isPrimary: true))
                .disabled(isSaving)
            }
        }
        .padding(28)
        .frame(maxWidth: 980)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.surface)
        .foregroundStyle(Palette.bone)
        .environment(\.colorScheme, .dark)
        .onAppear { player.play() }
        .onDisappear { player.pause() }
    }
}
