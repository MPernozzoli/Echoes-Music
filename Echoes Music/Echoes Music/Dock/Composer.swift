import PhotosUI
import SwiftUI

/// The writing part of the dock: a photo, the words, send or stop, and "Surprise me" on a blank page.
/// Nothing to choose: what kind of request it is, is for the engine to understand. On a blank page
/// the page itself is the field and this is only the tools row; after the first turn it also holds
/// a field of one to five lines.
struct Composer: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    @Bindable var draft: MomentDraft
    @Bindable var photo: PhotoAttachment
    var composing: FocusState<Bool>.Binding
    /// A request is running in this moment: Send becomes Stop.
    let working: Bool
    let onSend: () -> Void
    let onSurprise: () -> Void

    private var blank: Bool { store.isBlankMoment }
    private var hasWords: Bool { !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var canSend: Bool { photo.isAttached ? photo.cues != nil : hasWords }
    /// After the first turn, an idle composer is one row: photo, field, send.
    /// At accessibility text sizes the field keeps a row of its own.
    private var collapsed: Bool {
        !blank && !composing.wrappedValue && !hasWords && !photo.isAttached && !working
            && !typeSize.isAccessibilitySize
    }
    /// The tools stop growing here, like a system bar; the field above them follows the text size.
    private static let toolsLimit = DynamicTypeSize.accessibility1

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !blank {
                if !collapsed { attachments }
                // One field in one place in both shapes: moving it would drop the focus it has just been given.
                HStack(spacing: 0) {
                    if collapsed { photoButton }
                    field
                        .padding(.horizontal, collapsed ? 0 : Space.block)
                        .padding(.top, collapsed ? 0 : Space.row)
                        .padding(.bottom, collapsed ? 0 : Space.hair)
                    if collapsed {
                        allowance
                        sendButton
                    }
                }
            }
            if !collapsed {
                tools.dynamicTypeSize(...Self.toolsLimit)
            }
        }
        .padding(Space.hair)
        .dockGlass()
    }

    /// One row when it fits. Otherwise the few words about the allowance take a line of their own
    /// above the tools; at the largest sizes "Surprise me" does too.
    private var tools: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) { leadingTools; Spacer(minLength: Space.tight); surprise; allowance; sendButton }
            VStack(alignment: .leading, spacing: 0) {
                allowance.padding(.leading, Space.tight)
                HStack(spacing: 0) { leadingTools; Spacer(minLength: Space.tight); surprise; sendButton }
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) { surprise; Spacer(minLength: Space.tight); allowance }
                    .padding(.leading, Space.tight)
                HStack(spacing: 0) { leadingTools; Spacer(minLength: Space.tight); sendButton }
            }
        }
    }

    // MARK: Field

    private var field: some View {
        TextField("Request", text: working ? .constant("") : $draft.text,
                  prompt: Text(placeholder).foregroundStyle(Color.ink3), axis: .vertical)
        .textFieldStyle(.plain)
        .font(.body)
        .foregroundStyle(.ink)
        .tint(.glow)
        .lineLimit(1...5)
        .focused(composing)
        .disabled(working)
        .onKeyPress(.return, phases: .down) { press in
            // A hardware Return sends. Shift-Return and Option-Return add a line.
            guard !press.modifiers.contains(.shift), !press.modifiers.contains(.option) else { return .ignored }
            if canSend, !working { onSend() }
            return .handled
        }
        .frame(minHeight: collapsed ? Space.target : nil)
    }

    private var placeholder: LocalizedStringResource {
        photo.isAttached ? "What music fits? (optional)" : "Slower, no vocals, more like these…"
    }

    @ViewBuilder private var attachments: some View {
        if photo.isAttached || photo.status == .failed {
            HStack(alignment: .center, spacing: Space.row) {
                PhotoPreview(photo: photo, height: 72) { photo.remove() }
                PhotoStatusLine(photo: photo)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.row)
            .padding(.top, Space.row)
        }
    }

    // MARK: Tools

    private var leadingTools: some View {
        HStack(spacing: 0) {
            if composing.wrappedValue, player.hasActivePlayer { miniPlayer }
            photoButton
        }
    }

    private var photoButton: some View {
        PhotosPicker(selection: $photo.item, matching: .images) {
            Image(systemName: "photo")
                .font(.body.weight(.medium))
                .foregroundStyle(.ink)
                .frame(width: Space.target, height: Space.target)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Photo")
        .accessibilityInputLabels(["Photo", "Choose a photo"])
    }

    /// While the keyboard is up the player strip folds into this: artwork with a play or pause glyph.
    private var miniPlayer: some View {
        Button {
            Task { await player.toggleCurrentPlayback() }
        } label: {
            ZStack {
                if let song = player.currentSong { Artwork(song, side: 32) }
                Color.black.opacity(0.35).frame(width: 32, height: 32)
                    .clipShape(.rect(cornerRadius: Radius.artwork(32), style: .continuous))
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
            }
            .frame(width: Space.target, height: Space.target)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
        .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    @ViewBuilder private var surprise: some View {
        if blank, !photo.isAttached, !working {
            Button(action: onSurprise) {
                Text("Surprise me")
                    .font(.action)
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                    .padding(.horizontal, Space.tight)
                    .frame(minHeight: Space.target)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityShowsLargeContentViewer()
            .disabled(store.isLoadingSearch)
        }
    }

    /// Words only, and only when few are left: no ring, bar or badge.
    @ViewBuilder private var allowance: some View {
        let status = store.allowance
        if !status.isUnlimited, status.remaining <= 3, !working {
            Button {
                store.presentPaywall()
            } label: {
                Group {
                    switch status.remaining {
                    case 0: Text("None left today")
                    case 1: Text("Last one today")
                    default: Text("\(status.remaining) left today")
                    }
                }
                .font(.fact)
                .foregroundStyle(.ink2)
                .lineLimit(1)
                .padding(.horizontal, Space.tight)
                .frame(minHeight: Space.target)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityShowsLargeContentViewer()
            .accessibilityHint("Shows how to remove the limit")
        }
    }

    private var sendButton: some View {
        let enabled = working || (canSend && !store.isLoadingSearch)
        return Button {
            if working { store.cancelSearch() } else { onSend() }
        } label: {
            Image(systemName: working ? "stop.fill" : "arrow.up")
                .font(.system(size: working ? 13 : 16, weight: .semibold))
                .foregroundStyle(enabled ? .onGlow : .ink3)
                .frame(width: 36, height: 36)
                .background {
                    if enabled {
                        Circle().fill(Color.glow)
                    } else {
                        Circle().strokeBorder(Color.edge, lineWidth: 1)
                    }
                }
                .frame(width: Space.target, height: Space.target)
                .contentShape(.circle)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(working ? "Stop" : "Send")
        .accessibilityInputLabels(working ? ["Stop"] : ["Send"])
    }
}
