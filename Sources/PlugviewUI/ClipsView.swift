#if os(macOS)
    import AVKit
    import PlugviewCore
    import SwiftUI

    /// The clips window (⌘L): everything plugview saved, to watch, trim, share or delete.
    public struct ClipsView: View {
        @Bindable private var model: ClipsModel
        private let onClose: () -> Void

        public init(model: ClipsModel, onClose: @escaping () -> Void) {
            self.model = model
            self.onClose = onClose
        }

        public var body: some View {
            VStack(spacing: 0) {
                if let clip = model.opened {
                    // A new identity per clip, so the player never keeps the previous movie.
                    ClipDetail(model: model, clip: clip).id(clip.url)
                } else {
                    header
                    if model.shownClips.isEmpty { emptyState } else { grid }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .background {
                // Escape goes back to the grid, then closes the window.
                Button(localized("Close")) { model.opened == nil ? onClose() : (model.opened = nil) }
                    .keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true)
            }
            .foregroundStyle(Palette.bone)
            .background(Palette.surface)
            .tint(Palette.signal)
            .environment(\.colorScheme, .dark)
            .alert(
                model.errorMessage ?? "", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
            ) {}
        }

        private var header: some View {
            HStack(spacing: 14) {
                Text(localized("CLIPS")).font(BrandFonts.mono(13, .medium)).tracking(2.6).foregroundStyle(Palette.signal)
                    .accessibilityAddTraits(.isHeader)
                ChoiceChips(choices: ClipsModel.Filter.allCases, selection: $model.filter) { $0.title }
                Spacer()
                Button(localized("Open folder"), action: model.openFolder).buttonStyle(PanelButtonStyle(isPrimary: false))
            }
            .padding(.horizontal, 20)
            .padding(.top, 40)
            .padding(.bottom, 14)
        }

        private var grid: some View {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 16)], spacing: 18) {
                    ForEach(model.shownClips) { clip in
                        ClipCard(clip: clip, loadThumbnail: model.loadThumbnail) { model.opened = clip }
                            .onDrag { NSItemProvider(contentsOf: clip.url) ?? NSItemProvider() }
                            .contextMenu {
                                Button(localized("Show in Finder")) { model.showInFinder(clip) }
                                ShareLink(item: clip.url) { Text(localized("Share…")) }
                                Divider()
                                // The Trash keeps it, so a right click needs no second question.
                                Button(localized("Move to Trash"), role: .destructive) { model.moveToTrash(clip) }
                            }
                    }
                }
                .padding(20)
            }
        }

        private var emptyState: some View {
            VStack(spacing: 10) {
                if model.hasLoaded {
                    MarkView().frame(width: 56).accessibilityHidden(true)
                    Text(model.clips.isEmpty ? localized("No clips yet") : localized("None of this kind yet")).font(BrandFonts.sans(17, .semibold))
                    Text(localized("Screenshots, recordings and replays you save show up here.")).font(BrandFonts.sans(13)).foregroundStyle(Palette.muted)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private struct ClipCard: View {
        let clip: Clip
        let loadThumbnail: (Clip) async -> CGImage?
        let onOpen: () -> Void
        @State private var thumbnail: CGImage?
        @State private var isHovered = false

        var body: some View {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 8) {
                    Color.black
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .overlay { if let thumbnail { Image(decorative: thumbnail, scale: 1).resizable().scaledToFit() } }
                        .overlay(alignment: .bottomTrailing) {
                            if let seconds = clip.seconds {
                                Text(elapsedTimeText(seconds: seconds)).font(BrandFonts.mono(11, .medium)).monospacedDigit()
                                    .padding(.horizontal, 6).padding(.vertical, 3)
                                    .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 5)).padding(6)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(isHovered ? Palette.signal.opacity(0.6) : Palette.line))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(clip.kind.title).font(BrandFonts.sans(13, .semibold))
                        Text(clip.details).font(BrandFonts.mono(11)).foregroundStyle(Palette.muted).lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .task(id: clip.url) { thumbnail = await loadThumbnail(clip) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        }
    }

    /// One clip, large, with what can be done to it.
    private struct ClipDetail: View {
        let model: ClipsModel
        let clip: Clip
        @State private var player: AVPlayer?
        @State private var trimRequest = 0
        @State private var isConfirmingTrash = false

        var body: some View {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    Button {
                        model.opened = nil
                    } label: {
                        Label(localized("Clips"), systemImage: "chevron.left")
                    }
                    .buttonStyle(PanelButtonStyle(isPrimary: false))
                    Text(clip.kind.title).font(BrandFonts.sans(14, .semibold))
                    Text(clip.details).font(BrandFonts.mono(11)).foregroundStyle(Palette.muted)
                    Spacer()
                }
                picture.clipShape(RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.line))
                HStack(spacing: 8) {
                    if clip.seconds != nil {
                        Button {
                            trimRequest += 1
                        } label: {
                            Label(model.isTrimming ? localized("Saving…") : localized("Trim"), systemImage: "scissors")
                        }
                        .buttonStyle(PanelButtonStyle(isPrimary: true))
                        .disabled(model.isTrimming)
                    }
                    ShareLink(item: clip.url) { Label(localized("Share…"), systemImage: "square.and.arrow.up") }
                    Button(localized("Show in Finder")) { model.showInFinder(clip) }
                    Spacer()
                    Button(localized("Move to Trash")) { isConfirmingTrash = true }
                }
                .buttonStyle(PanelButtonStyle(isPrimary: false))
            }
            .padding(20)
            .padding(.top, 22)
            .onAppear { if clip.seconds != nil { player = AVPlayer(url: clip.url) } }
            .onDisappear { player?.pause() }
            .confirmationDialog(localized("Move this clip to the Trash?"), isPresented: $isConfirmingTrash) {
                Button(localized("Move to Trash"), role: .destructive) {
                    player?.pause()
                    model.moveToTrash(clip)
                }
            }
        }

        @ViewBuilder private var picture: some View {
            if let player {
                TrimmablePlayer(player: player, trimRequest: trimRequest) { model.trim(clip, $0) }
            } else if clip.kind == .screenshot, let image = NSImage(contentsOf: clip.url) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity).background(.black)
                    .accessibilityLabel(localized("Screenshot"))
            } else {
                Text(localized("This file cannot be played.")).foregroundStyle(Palette.muted).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    /// AppKit's player, for its own trimming controls (the yellow handles QuickTime uses).
    private struct TrimmablePlayer: NSViewRepresentable {
        let player: AVPlayer
        /// Goes up by one each time the user asks to trim.
        let trimRequest: Int
        let onTrim: @MainActor @Sendable (ClosedRange<Double>) -> Void

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeNSView(context: Context) -> AVPlayerView {
            let view = AVPlayerView()
            view.controlsStyle = .inline
            view.player = player
            return view
        }

        func updateNSView(_ view: AVPlayerView, context: Context) {
            guard trimRequest != context.coordinator.handledRequest else { return }
            context.coordinator.handledRequest = trimRequest
            guard view.canBeginTrimming else { return }
            view.beginTrimming { [player, onTrim] result in
                MainActor.assumeIsolated {
                    guard result == .okButton, let item = player.currentItem else { return }
                    let start = item.reversePlaybackEndTime.isNumeric ? item.reversePlaybackEndTime.seconds : 0
                    let end = item.forwardPlaybackEndTime.isNumeric ? item.forwardPlaybackEndTime.seconds : item.duration.seconds
                    // The trimmed copy is a new clip; this one plays whole again.
                    item.reversePlaybackEndTime = .invalid
                    item.forwardPlaybackEndTime = .invalid
                    if end > start { onTrim(start...end) }
                }
            }
        }

        final class Coordinator {
            var handledRequest = 0
        }
    }

    extension Clip {
        /// "5 Dec 2026, 19:05 · 48 MB", in the user's formats.
        fileprivate var details: String {
            createdAt.formatted(date: .abbreviated, time: .shortened) + " · " + Int64(byteCount).formatted(.byteCount(style: .file))
        }
    }

    extension ClipKind {
        fileprivate var title: String {
            switch self {
            case .recording: localized("Recording")
            case .replay: localized("Replay")
            case .trim: localized("Trimmed clip")
            case .screenshot: localized("Screenshot")
            }
        }
    }

    extension ClipsModel.Filter {
        fileprivate var title: String {
            switch self {
            case .all: localized("All")
            case .recordings: localized("Recordings")
            case .replays: localized("Replays")
            case .trims: localized("Trimmed")
            case .screenshots: localized("Screenshots")
            }
        }
    }
#endif
