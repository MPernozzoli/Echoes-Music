import SwiftUI

/// The menu bar on the Mac, and the same shortcuts on an iPad with a hardware keyboard.
struct EchoesCommands: Commands {
    @ObservedObject var store: EchoesStore
    @ObservedObject var player: PreviewPlayerStore
    let signals: PageSignals
    let prompter: FeedbackPrompter
    @Environment(\.openURL) private var openURL

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New moment", systemImage: "square.and.pencil") {
                store.selectedSection = .moment
                store.newMoment()
                signals.focus += 1
            }
            .keyboardShortcut("n")
            Button("Write", systemImage: "character.cursor.ibeam") {
                store.selectedSection = .moment
                signals.focus += 1
            }
            .keyboardShortcut("l")
            Button("Search moments", systemImage: "magnifyingglass") { signals.searchMoments += 1 }
                .keyboardShortcut("f")
        }
#if !os(macOS)
        CommandGroup(replacing: .appSettings) {
            Button("Settings…", systemImage: "gearshape") { signals.showsSettings = true }
                .keyboardShortcut(",")
        }
#endif
        CommandMenu("Controls") {
            // Space and the arrows belong to the text while something is being typed.
            Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill") {
                Task { await player.toggleCurrentPlayback() }
            }
            .keyboardShortcut(.space, modifiers: [])
            .disabled(!player.hasActivePlayer || signals.isTyping)
            Button("Next", systemImage: "forward.fill") { Task { await player.next() } }
                .keyboardShortcut(.rightArrow)
                .disabled(!player.canGoNext || signals.isTyping)
            Button("Previous", systemImage: "backward.fill") { Task { await player.previous() } }
                .keyboardShortcut(.leftArrow)
                .disabled(!player.hasActivePlayer || !player.canGoPrevious || signals.isTyping)
            Divider()
            Button(signals.showsPlayer ? "Hide player" : "Show player", systemImage: "rectangle.righthalf.inset.filled") {
                signals.showsPlayer.toggle()
            }
            .keyboardShortcut("p", modifiers: [.command, .option])
            .disabled(!player.hasActivePlayer)
        }
        CommandMenu("Song") { song }
    }

    /// What a row's menu offers, for the song that is playing.
    @ViewBuilder private var song: some View {
        let playing = player.currentSong
        let origin = player.currentItem.flatMap { PlayerOrigin.find($0, in: store) }
        if let origin, origin.takesFeedback {
            Toggle(isOn: Binding(get: { origin.verdict == .fits }, set: { answer($0 ? .fits : nil, origin) })) {
                Label("This is it", systemImage: "checkmark")
            }
            Toggle(isOn: Binding(get: { origin.verdict == .doesNotFit }, set: { answer($0 ? .doesNotFit : nil, origin) })) {
                Label("Not this", systemImage: "xmark")
            }
            Divider()
        }
        let kept = playing.map(store.isFavorite) ?? false
        Button(kept ? "Remove from kept" : "Keep", systemImage: kept ? "bookmark.fill" : "bookmark") {
            guard let playing else { return }
            store.toggleFavorite(playing, origin: origin.map {
                MomentReference(conversationID: $0.conversationID, searchID: $0.searchID, phrase: $0.phrase)
            })
        }
        .keyboardShortcut("d")
        .disabled(playing == nil)
#if !os(macOS)
        Button("Add to Apple Music library", systemImage: "plus") {
            guard let playing else { return }
            Task {
                if !player.appleIsAuthorized { await player.authorizeAppleMusic() }
                if player.appleIsAuthorized { await player.saveToAppleLibrary(song: playing) }
            }
        }
        .disabled(playing?.appleMusicID == nil)
#endif
        Divider()
        Button("Open in Apple Music", systemImage: "arrow.up.forward.app") {
            if let url = playing?.deepLinkURL { openURL(url) }
        }
        .disabled(playing?.deepLinkURL == nil)
        if let url = playing?.deepLinkURL {
            ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
        }
    }

    private func answer(_ verdict: SongVerdict?, _ origin: PlayerOrigin) {
        let first = !(store.conversations.first { $0.id == origin.conversationID }?.searches ?? [])
            .contains { !($0.feedbackDates ?? [:]).isEmpty }
        store.setFeedback(verdict, for: origin.row, searchID: origin.searchID, conversationID: origin.conversationID)
        if verdict != nil {
            prompter.answered(QuestionRule.Target(conversationID: origin.conversationID, searchID: origin.searchID,
                                                  songID: origin.row.id), firstInMoment: first)
        }
    }
}
