import SwiftUI

/// Kept songs, each with the moment it came from: the reason to keep them here and not only in Apple Music.
struct KeptSongsScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(PageSignals.self) private var signals
    @Environment(\.horizontalSizeClass) private var sizeClass

    enum Order: String, CaseIterable {
        case newest, title, artist

        var name: LocalizedStringKey {
            switch self {
            case .newest: "Newest"
            case .title: "Title"
            case .artist: "Artist"
            }
        }
    }

    @AppStorage("echoes.kept.order") private var order = Order.newest
    /// Taken away, with five seconds to change one's mind. The store hears of it only afterwards.
    @State private var removed: KeptSong?
    @State private var removals = 0

    private var kept: [KeptSong] {
        let visible = store.keptSongs.filter { $0.id != removed?.id }
        switch order {
        case .newest: return visible
        case .title: return visible.sorted { $0.song.title.localizedStandardCompare($1.song.title) == .orderedAscending }
        case .artist: return visible.sorted {
            let byArtist = $0.song.artist.localizedStandardCompare($1.song.artist)
            return byArtist == .orderedSame ? $0.song.title.localizedStandardCompare($1.song.title) == .orderedAscending
                : byArtist == .orderedAscending
        }
        }
    }

    var body: some View {
        let kept = kept
        let songs = kept.map(\.song)
        SongListFrame(empty: kept.isEmpty && removed == nil
                      ? "Keep a song and find it here, along with the moment it came from." : nil,
                      showsNotice: removed != nil) {
            ForEach(kept) { item in
                SongRow(song: item.song, queue: songs,
                        origin: item.origin.flatMap { origin in
                            // The phrase stays with the song also after its moment is deleted; then it leads nowhere.
                            store.origin(conversationID: origin.conversationID, searchID: origin.searchID, signals: signals)
                                ?? (origin.phrase, nil)
                        },
                        onRemoveKept: { remove(item) })
                    .songListRow(sizeClass)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button("Remove", systemImage: "bookmark.slash") { remove(item) }.tint(.edge)
                    }
            }
        } notice: {
            if let removed {
                UndoNotice(text: "Removed from kept") {
                    withAnimation(.echoes) { self.removed = nil }
                }
                .task(id: removed.id) {
                    guard (try? await Task.sleep(for: .seconds(5))) != nil else { return }
                    commit()
                }
                .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .animation(.echoes, value: removed?.id)
        .navigationTitle("Kept songs")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Play", systemImage: "play.fill") {
                    if let first = songs.first(where: player.canPlay) { player.play(songs: songs, startingAt: first) }
                }
                .disabled(!songs.contains(where: player.canPlay))
                Menu("Sort", systemImage: "arrow.up.arrow.down") {
                    Picker("Sort", selection: $order) {
                        ForEach(Order.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                }
            }
        }
        .tint(.ink)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: removals)
        .onDisappear(perform: commit)
    }

    private func remove(_ item: KeptSong) {
        commit()
        removals += 1
        withAnimation(.echoes) { removed = item }
        AccessibilityNotification.Announcement(String(localized: "Removed from kept")).post()
    }

    /// The five seconds are over, or another song is being removed, or the screen is left.
    private func commit() {
        guard let item = removed else { return }
        removed = nil
        if store.isFavorite(item.song) { store.toggleFavorite(item.song) }
    }
}

/// A short notice above the player strip with a way back: floating, so on glass.
struct UndoNotice: View {
    let text: LocalizedStringKey
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: Space.row) {
            Text(text).font(.subheadline).foregroundStyle(.ink)
            Spacer(minLength: Space.tight)
            Button(action: onUndo) {
                Text("Undo")
                    .font(.action)
                    .foregroundStyle(.ink)
                    .padding(.horizontal, Space.tight)
                    .frame(minHeight: Space.target)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, Space.block)
        .padding(.trailing, Space.tight)
        .frame(minHeight: 52)
        .dockGlass()
    }
}
