import SwiftUI

/// What is playing, 52pt high: artwork, title and artist, play or pause, next. Progress is a thin
/// line along the bottom; seeking and Previous live in the expanded player.
struct PlayerStrip: View {
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.playerSpace) private var playerSpace
    /// Opens the expanded player.
    let onExpand: () -> Void

    var body: some View {
        if let song = player.currentSong {
            HStack(spacing: Space.row) {
                summary(song)
                    .contentShape(.rect)
                    .onTapGesture(perform: onExpand)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Opens the player")
                    .accessibilityAction(named: "Next") { Task { await player.next() } }
                    .accessibilityAction(named: "Previous") { Task { await player.previous() } }
                control(player.isPlaying ? "pause.fill" : "play.fill",
                        label: player.isPlaying ? "Pause" : "Play") { await player.toggleCurrentPlayback() }
                // At the largest sizes the strip drops the artist first, then Next.
                if typeSize < .accessibility3 {
                    control("forward.fill", label: "Next") { await player.next() }
                        .disabled(!player.canGoNext)
                        .opacity(player.canGoNext ? 1 : 0.35)
                }
            }
            .padding(.leading, Space.tight)
            .padding(.trailing, Space.hair)
            .frame(minHeight: 52)
            .overlay(alignment: .bottom) { progress }
            .clipShape(.rect(cornerRadius: Radius.dock, style: .continuous))
            .dockGlass()
            .gesture(DragGesture(minimumDistance: 24).onEnded { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height) * 1.5 else {
                    if drag.translation.height < -24 { onExpand() }
                    return
                }
                Task {
                    if drag.translation.width < 0 { await player.next() } else { await player.previous() }
                }
            })
        }
    }

    private func summary(_ song: Song) -> some View {
        HStack(spacing: Space.row) {
            Artwork(song, side: 36).playerSource(playerSpace)
            VStack(alignment: .leading, spacing: 1) {
                Text(song.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                if !typeSize.isAccessibilitySize {
                    Group {
                        if player.engine == .preview {
                            Text("30-second preview")
                        } else {
                            Text(song.artist)
                        }
                    }
                    .font(.fact)
                    .foregroundStyle(.ink2)
                    .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func control(_ symbol: String, label: LocalizedStringKey, action: @escaping () async -> Void) -> some View {
        Button {
            Task { await action() }
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(.ink)
                .frame(width: Space.target, height: Space.target)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var progress: some View {
        let fraction = player.duration > 0 ? min(1, max(0, player.currentTime / player.duration)) : 0
        return Rectangle()
            .fill(Color.glow)
            .frame(height: 2)
            .scaleEffect(x: fraction, anchor: .leading)
            .padding(.horizontal, Radius.dock)
            .animation(.linear(duration: 0.4), value: fraction)
            .accessibilityHidden(true)
    }
}

private extension View {
    /// The expanded player zooms out of this artwork.
    @ViewBuilder func playerSource(_ space: Namespace.ID?) -> some View {
        if let space {
            matchedTransitionSource(id: PlayerSpace.artwork, in: space)
        } else {
            self
        }
    }
}

extension View {
    /// On screens without a composer the strip stands alone at the bottom, in the safe area.
    func playerStripInset() -> some View { modifier(PlayerStripInset()) }
}

private struct PlayerStripInset: ViewModifier {
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(PageSignals.self) private var signals
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        content.bottomBar {
            if player.hasActivePlayer, !signals.playerBeside {
                PlayerStrip(onExpand: { signals.showsPlayer = true })
                    .frame(maxWidth: 680)
                    .padding(.horizontal, Space.page(sizeClass) - Space.hair)
                    .padding(.vertical, Space.tight)
            }
        }
    }
}
