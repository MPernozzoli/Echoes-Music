import SwiftUI

/// The whole app in one split view. It opens on the moment page; everything else is one step
/// behind it, in the Collection. Layout follows the size class and the measured width only.
struct RootSplitView: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(PageSignals.self) private var signals
    @Environment(FeedbackPrompter.self) private var prompter
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var compactColumn = NavigationSplitViewColumn.detail
    @State private var visibility = NavigationSplitViewVisibility.automatic
    @Namespace private var playerSpace

    var body: some View {
        @Bindable var signals = signals
        NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: $compactColumn) {
            CollectionSidebar(compactColumn: $compactColumn)
                .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 340)
        } detail: {
            NavigationStack {
                switch store.selectedSection {
                case .moment: MomentPage()
                case .kept: KeptSongsScreen()
                case .recent: RecentSongsScreen()
                case .catalogue: CatalogueSearchScreen()
                }
            }
#if !os(visionOS)
            // Beside the page, so the moment stays visible.
            .inspector(isPresented: inspector) {
                ExpandedPlayer(onClose: { signals.showsPlayer = false })
                    .inspectorColumnWidth(min: 340, ideal: 380, max: 420)
            }
#endif
        }
        .environment(\.playerSpace, playerSpace)
        .sheet(isPresented: sheet) {
            ExpandedPlayer(onClose: { signals.showsPlayer = false })
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color.ground)
#if os(iOS)
                .navigationTransition(.zoom(sourceID: PlayerSpace.artwork, in: playerSpace))
#endif
                .environment(signals)
                .environment(prompter)
        }
#if !os(macOS)
        .sheet(isPresented: $signals.showsSettings) {
            SettingsRoot { Button("Done") { signals.showsSettings = false } }
                .environment(signals)
        }
#endif
        .onChange(of: sizeClass, initial: true) { _, new in
            signals.isCompact = new == .compact
#if os(visionOS)
            signals.playerIsSheet = true
#else
            signals.playerIsSheet = new == .compact
#endif
        }
        .onChange(of: signals.leaveCollection) { _, _ in compactColumn = .detail }
        .onChange(of: signals.focus) { _, _ in compactColumn = .detail }
        .onChange(of: signals.searchMoments) { _, _ in
            compactColumn = .sidebar
            if visibility == .detailOnly { visibility = .automatic }
        }
        .onChange(of: player.hasActivePlayer) { _, active in
            if !active { signals.showsPlayer = false }
        }
        .onChange(of: player.currentTime) { _, _ in followPlayback() }
        .onChange(of: player.currentItem?.id) { _, _ in followPlayback() }
#if os(macOS)
        .frame(minWidth: 560, minHeight: 520)
#endif
#if DEBUG
        .task { loadSamplePlayback() }
#endif
    }

#if os(visionOS)
    /// visionOS has no inspector column: the player is always a sheet there.
    private var sheet: Binding<Bool> {
        Binding(get: { signals.showsPlayer }, set: { signals.showsPlayer = $0 })
    }
#else
    private var sheet: Binding<Bool> {
        Binding(get: { signals.showsPlayer && sizeClass == .compact }, set: { signals.showsPlayer = $0 })
    }

    private var inspector: Binding<Bool> {
        Binding(get: { signals.showsPlayer && sizeClass != .compact }, set: { signals.showsPlayer = $0 })
    }
#endif

    /// Tells the prompter what is playing, so the question opens after 20 seconds of a proposed song.
    private func followPlayback() {
        guard let item = player.currentItem, let context = item.context,
              let record = store.conversations.first(where: { $0.id == context.conversationID })?
                .searches.first(where: { $0.id == context.searchID }),
              record.listeningMode?.exact != true,
              let row = Song.grouped(record.songs).first(where: { row in
                  row.id == item.song.id || (row.alternateVersions ?? []).contains { $0.id == item.song.id }
              }) else {
            prompter.playing(nil, seconds: 0, answered: false)
            return
        }
        prompter.playing(QuestionRule.Target(conversationID: context.conversationID, searchID: context.searchID, songID: row.id),
                         seconds: player.currentTime, answered: record.feedback?[row.id] != nil)
    }

#if DEBUG
    private func loadSamplePlayback() {
        guard SampleScene.isActive else { return }
        player.useSampleMode()
        if ["settings", "memory", "privacy", "about", "acknowledgements", "report"].contains(SampleScene.shown ?? "") {
            signals.showsSettings = true
        }
        if SampleScene.shown == "collection" { compactColumn = .sidebar }
        guard SampleScene.isPlaying, let moment = store.activeConversation ?? store.conversations.first,
              let record = moment.searches.last else { return }
        let songs = Song.grouped(record.songs)
        let playing = songs.first { record.feedback?[$0.id] == nil } ?? songs[0]
        // No animation: the sample opens as a screen that was already playing.
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet) {
            player.loadSample(songs, playing: playing,
                              context: PlaybackQueueContext(prompt: record.prompt, conversationID: moment.id, searchID: record.id), at: 21)
            followPlayback()
            if SampleScene.shown == "player" { signals.showsPlayer = true }
        }
    }
#endif
}

/// The strip's artwork is where the expanded player grows from.
enum PlayerSpace {
    static let artwork = "player-artwork"
}

extension EnvironmentValues {
    @Entry var playerSpace: Namespace.ID?
}
