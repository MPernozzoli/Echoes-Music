import MusicKit
import SwiftUI

struct MusicHomeScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @State private var showsSettings = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 30) {
                discoverySection

                if !store.favorites.isEmpty {
                    mediaSection(title: "Recently Added", songs: Array(store.favorites.prefix(8)))
                }

                if !store.listenHistory.isEmpty {
                    mediaSection(title: "Listen Again", songs: recentSongs)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 120)
        }

        .navigationTitle("Home")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showsSettings = true } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.title2)
                }
                .accessibilityLabel("Account and settings")
            }
        }
        .sheet(isPresented: $showsSettings) {
            NavigationStack {
                ProfileScreen()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showsSettings = false }
                        }
                    }
            }
        }
    }

    private func discoveryAction(_ title: LocalizedStringKey, subtitle: LocalizedStringKey,
                                 icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.bold()).foregroundStyle(.tertiary)
            }
            .padding(.vertical, 15)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func mediaSection(title: String, songs: [Song]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title2.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 16) {
                    ForEach(songs) { song in
                        MusicArtworkCard(song: song) {
                            player.play(songs: songs, startingAt: song)
                        }
                    }
                }
            }
            .contentMargins(.horizontal, 0, for: .scrollContent)
        }
    }

    private var discoverySection: some View {
        VStack(spacing: 0) {
            discoveryAction("Find music", subtitle: "Describe a mood or choose a photo.", icon: "waveform") {
                store.selectedSection = .history
            }
            Divider().padding(.leading, 46)
            discoveryAction("Surprise Me", subtitle: "Based on your listening history.", icon: "shuffle") {
                Task { await store.runSearch(prompt: "", mode: .lucky) }
                store.selectedSection = .history
            }
            .disabled(store.isLoadingSearch)
        }
        .padding(.horizontal, 16)
        .background(Color.secondary.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
    }

    private var recentSongs: [Song] {
        var seen = Set<String>()
        return store.listenHistory.compactMap { entry in
            seen.insert(entry.song.id).inserted ? entry.song : nil
        }.prefix(8).map { $0 }
    }
}

struct MusicLibraryScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore

    var body: some View {
        List {
            Section {
                NavigationLink {
                    NativeSongList(title: String(localized: "Favorites"), songs: store.favorites)
                } label: {
                    libraryRow(String(localized: "Favorites"), systemImage: "heart.fill", tint: .pink, count: store.favorites.count)
                }

                NavigationLink {
                    NativeSongList(title: "Recently Played", songs: recentSongs)
                } label: {
                    libraryRow("Recently Played", systemImage: "clock.fill", tint: .red, count: recentSongs.count)
                }

                NavigationLink {
                    ConversationLibraryScreen()
                } label: {
                    libraryRow("Echoes Conversations", systemImage: "bubble.left.and.bubble.right.fill", tint: .purple, count: store.conversations.count)
                }
            }

            if !store.favorites.isEmpty {
                Section("Recently Added") {
                    ForEach(store.favorites.prefix(12)) { song in
                        NativeSongRow(song: song, isPlaying: player.isPlaying(song: song)) {
                            player.play(songs: store.favorites, startingAt: song)
                        }
                    }
                }
            }
        }
#if !os(macOS)
        .listStyle(.insetGrouped)
#endif
        .navigationTitle("Library")
    }

    private func libraryRow(_ title: String, systemImage: String, tint: Color, count: Int) -> some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)
            Text(title)
            Spacer()
            Text("\(count)")
                .foregroundStyle(.secondary)
        }
    }

    private var recentSongs: [Song] {
        var seen = Set<String>()
        return store.listenHistory.compactMap { entry in
            seen.insert(entry.song.id).inserted ? entry.song : nil
        }
    }
}

struct MusicSearchScreen: View {
    @EnvironmentObject private var player: PreviewPlayerStore
    @State private var query = ""
    @State private var results: [Song] = []
    @State private var isSearching = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if query.isEmpty {
                ContentUnavailableView(
                    "Search Apple Music",
                    systemImage: "music.note.list",
                    description: Text("Find songs, artists and albums in the Apple Music catalog.")
                )
            } else if isSearching {
                ProgressView("Searching Apple Music…")
            } else if results.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                List(results) { song in
                    SongResultRow(song: song, queue: results)
                        .padding(.vertical, 3)
                        .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Search")
        .searchable(text: $query, prompt: "Songs, Artists and Albums")
        .onSubmit(of: .search) { Task { await search() } }
        .onChange(of: query) { _, value in
            if value.isEmpty { results = []; errorMessage = nil }
        }
        .alert("Search unavailable", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) { Button("OK", role: .cancel) {} } message: { Text(errorMessage ?? "") }
    }

    private func search() async {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        isSearching = true
        defer { isSearching = false }
        do {
            let status = await MusicAuthorization.request()
            guard status == .authorized else { throw NativeDiscoveryError.musicAuthorizationDenied }
            var request = MusicCatalogSearchRequest(term: term, types: [MusicKit.Song.self])
            request.limit = 25
            let response = try await CatalogAccess.read { try await request.response() }
            results = Song.grouped(response.songs.map(Song.init(musicKitSong:)))
        } catch {
            results = []
            errorMessage = error.localizedDescription
        }
    }
}

struct NativeSongList: View {
    @EnvironmentObject private var player: PreviewPlayerStore
    let title: String
    let songs: [Song]

    var body: some View {
        List(songs) { song in
            NativeSongRow(song: song, isPlaying: player.isPlaying(song: song)) {
                player.play(songs: songs, startingAt: song)
            }
        }
        .listStyle(.plain)
        .navigationTitle(title)
        .overlay {
            if songs.isEmpty {
                ContentUnavailableView("Nothing Here Yet", systemImage: "music.note", description: Text("Songs you save or play will appear here."))
            }
        }
    }
}

struct ConversationLibraryScreen: View {
    @EnvironmentObject private var store: EchoesStore

    var body: some View {
        List(store.conversations.sorted { $0.updatedAt > $1.updatedAt }) { conversation in
            Button {
                store.selectConversation(conversation.id)
                store.selectedSection = .history
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(conversation.title)
                        .foregroundStyle(.primary)
                    Text(conversation.updatedAt, format: .dateTime.day().month().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Echoes Conversations")
    }
}

struct MusicArtworkCard: View {
    let song: Song
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                AsyncImage(url: song.artworkURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ZStack {
                        Color.secondary.opacity(0.15)
                        Image(systemName: "music.note").font(.largeTitle).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 164, height: 164)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text(song.title).font(.subheadline).lineLimit(1)
                Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: 164, alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}

struct SongResultRow: View {
    @EnvironmentObject private var player: PreviewPlayerStore
    let song: Song
    let queue: [Song]
    var context: PlaybackQueueContext? = nil
    var scored = false
#if DEBUG
    @State private var expanded = CommandLine.arguments.contains("--ui-expanded")
#else
    @State private var expanded = false
#endif

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            recording(song, main: true)
            if let versions = song.alternateVersions, !versions.isEmpty {
                DisclosureGroup(isExpanded: $expanded) {
                    ForEach(versions) { version in
                        recording(version, main: false)
                            .padding(.vertical, 6)
                    }
                } label: {
                    Text("Other versions (\(versions.count))")
                        .font(.subheadline)
                        .frame(minHeight: 44)
                }
                .padding(.leading, 32)
                .tint(.secondary)
            }
        }
    }

    private func recording(_ item: Song, main: Bool) -> some View {
        NativeSongRow(song: item, isPlaying: player.isPlaying(song: item),
                      score: main && scored ? item.matchPercent : nil, edition: !main) {
            let selection = queue.map { $0.id == song.id ? item : $0 }
            player.toggle(song: item, queue: selection, context: context)
        }
    }
}

struct NativeSongRow: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    let song: Song
    let isPlaying: Bool
    var score: Int? = nil
    var edition = false
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: action) {
                HStack(spacing: 12) {
                    AsyncImage(url: song.artworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ZStack { Color.secondary.opacity(0.15); Image(systemName: "music.note") }
                    }
                    .frame(width: edition ? 40 : 52, height: edition ? 40 : 52)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(song.title)
                            .foregroundStyle(isPlaying ? .pink : .primary)
                            .lineLimit(edition ? 3 : 2)
                        Text(edition && !song.album.isEmpty ? song.album : song.artist)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if let score {
                        Text(Double(score) / 100, format: .percent.precision(.fractionLength(0)))
                            .font(.subheadline.weight(.medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .fixedSize()
                            .accessibilityLabel("Match \(score)%")
                    }
                    if isPlaying { Image(systemName: "speaker.wave.2.fill").foregroundStyle(.pink) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isPlaying ? "Pause" : "Play")
            Menu {
                Button(store.isFavorite(song) ? String(localized: "Remove from Favorites") : String(localized: "Add to Favorites"),
                       systemImage: store.isFavorite(song) ? "heart.slash" : "heart") {
                    store.toggleFavorite(song)
                }
                if song.appleMusicID != nil {
                    Button("Add to Apple Music Library", systemImage: "plus") {
                        Task {
                            if !player.appleIsAuthorized { await player.authorizeAppleMusic() }
                            if player.appleIsAuthorized { await player.saveToAppleLibrary(song: song) }
                        }
                    }
                    if let url = song.deepLinkURL { Link("Open in Apple Music", destination: url) }
                }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
            }
#if os(macOS)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
#endif
            .accessibilityLabel("Song options")
        }
    }
}

