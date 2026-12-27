import SwiftUI

/// The one floating object at the bottom of the moment page: the player strip and the composer in
/// one glass container. It lives in the safe area, so it can never cover content.
struct Dock: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(PageSignals.self) private var signals
    @Environment(\.horizontalSizeClass) private var sizeClass

    @Bindable var photo: PhotoAttachment
    var composing: FocusState<Bool>.Binding
    let working: Bool
    /// A result arrived while the person was reading further up.
    let showsNewSongs: Bool
    let onNewSongs: () -> Void
    let onSend: () -> Void
    let onSurprise: () -> Void

    var body: some View {
        DockGlassContainer {
            VStack(spacing: Space.tight) {
                if showsNewSongs {
                    Button(action: onNewSongs) {
                        Label("New songs", systemImage: "arrow.down")
                            .font(.action)
                            .foregroundStyle(.ink)
                            .padding(.horizontal, Space.block)
                            .frame(minHeight: Space.target)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .dockGlass(cornerRadius: Space.target / 2)
                    .transition(.opacity.combined(with: .offset(y: 8)))
                }
                // With the keyboard up the strip folds into the tools row.
                if player.hasActivePlayer, !signals.playerBeside, !composing.wrappedValue {
                    PlayerStrip(onExpand: { signals.showsPlayer = true }).transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
                }
                Composer(draft: store.draft, photo: photo, composing: composing, working: working,
                         onSend: onSend, onSurprise: onSurprise)
            }
        }
        .frame(maxWidth: 680)
        .padding(.horizontal, Space.page(sizeClass) - Space.hair)
        .padding(.top, Space.tight)
        .padding(.bottom, Space.tight)
        .animation(.dock, value: composing.wrappedValue)
        .animation(.dock, value: player.hasActivePlayer)
        .animation(.dock, value: signals.playerBeside)
        .animation(.echoes, value: showsNewSongs)
    }
}

/// What stands behind a floating bar: the page's own ground, fading in over its top edge, so nothing
/// scrolling underneath stays legible behind the field or between the dock's parts.
private struct ScrollEdgeFade: View {
    private static let reach: CGFloat = 28

    var body: some View {
        Color.ground
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: Self.reach)
                    Color.black
                }
            }
            .padding(.top, -Self.reach / 2)
            .ignoresSafeArea(edges: [.bottom, .horizontal])
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// A bar in the bottom safe area: content can never sit under it unread.
    func bottomBar(@ViewBuilder _ bar: () -> some View) -> some View {
        safeAreaBar(edge: .bottom, spacing: 0) { bar().background { ScrollEdgeFade() } }
    }
}
