import MusicKit
import SwiftUI

/// A lookup, deliberately plain: exact titles, names and albums. For a feeling there is the page.
struct CatalogueSearchScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(PageSignals.self) private var signals
    @Environment(\.horizontalSizeClass) private var sizeClass

#if DEBUG
    /// Sample data: `--ui-term` opens the screen with a search already typed.
    @State private var query = SampleScene.isActive ? SampleScene.argument("--ui-term") ?? "" : ""
#else
    @State private var query = ""
#endif
    @State private var results = CatalogueResults()
    /// The term the results on screen answer.
    @State private var answered = ""
    @State private var isSearching = false
    @State private var problem: DiscoveryFailure?
    @State private var attempts = 0
    @FocusState private var searching: Bool

    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SongListFrame(empty: nil) {
            if let problem {
                failure(problem)
            } else if term.isEmpty {
                idle
            } else if !results.isEmpty {
                found
            }
        } notice: {
            EmptyView()
        }
        .overlay {
            if problem == nil, !term.isEmpty, results.isEmpty {
                if isSearching || answered != term {
                    ProgressView().accessibilityLabel("Searching Apple Music")
                } else {
                    ContentUnavailableView.search(text: term)
                }
            }
        }
        .navigationTitle("Apple Music catalogue")
        .searchable(text: $query, prompt: "Songs, artists and albums")
        .searchFocused($searching)
        .onSubmit(of: .search) { attempts += 1 }
        // Search as you type, 300ms after the last key. Submitting or "Try again" searches at once.
        .task(id: SearchKey(term: term, attempt: attempts)) {
            let term = term
            guard !term.isEmpty else {
                results = CatalogueResults()
                answered = ""
                problem = nil
                return
            }
            if answered == term, problem == nil { return }
            guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
            await search(term)
        }
        .onChange(of: searching) { _, active in signals.setTyping("catalogue", active) }
        .onDisappear { signals.setTyping("catalogue", false) }
    }

    private struct SearchKey: Hashable {
        let term: String
        let attempt: Int
    }

    // MARK: States

    private var idle: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Look up an exact title.")
                .font(.reading)
                .foregroundStyle(.ink2)
            Button {
                store.selectedSection = .moment
                store.newMoment()
                signals.focus += 1
            } label: {
                Text("For a feeling, write a moment.")
                    .font(.reading.weight(.medium))
                    .foregroundStyle(.ink)
                    .underline()
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: Space.target, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, Space.section)
        .songListRow(sizeClass)
    }

    private func failure(_ problem: DiscoveryFailure) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(problem.message)
                .font(.reading)
                .foregroundStyle(.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                self.problem = nil
                attempts += 1
            } label: {
                Text("Try again")
                    .font(.action)
                    .foregroundStyle(.glow)
                    .frame(minHeight: Space.target)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, Space.section)
        .songListRow(sizeClass)
    }

    @ViewBuilder private var found: some View {
        if !results.songs.isEmpty {
            Section {
                ForEach(results.songs) { song in
                    SongRow(song: song, queue: results.songs, onStartFrom: { start(PhraseText.similar(to: song.title, by: song.artist)) })
                        .songListRow(sizeClass)
                }
            } header: {
                Text("Songs").songListHeader()
            }
        }
        if !results.artists.isEmpty {
            Section {
                ForEach(results.artists) { artist in
                    entry(artist, round: true) { start(artist.title) }
                }
            } header: {
                Text("Artists").songListHeader()
            }
        }
        if !results.albums.isEmpty {
            Section {
                ForEach(results.albums) { album in
                    entry(album, round: false) { start(PhraseText.album(album.title, by: album.detail)) }
                }
            } header: {
                Text("Albums").songListHeader()
            }
        }
    }

    /// An artist or an album: choosing it writes it on a new page, in plain words. It never sends.
    private func entry(_ item: CatalogueEntry, round: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Space.row) {
                Artwork(source: item.artwork, side: 52, round: round)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.song).foregroundStyle(.ink).lineLimit(2)
                    if !item.detail.isEmpty {
                        Text(item.detail).font(.meta).foregroundStyle(.ink2).lineLimit(1)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: Space.tight)
                Image(systemName: "square.and.pencil")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.ink3)
                    .frame(width: Space.target, height: Space.target)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
            .hoverRow()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Writes it on a new page")
        .songListRow(sizeClass)
    }

    // MARK: Actions

    /// The bridge back to the product: a blank page with the words written, as anyone would say them. It never sends.
    private func start(_ text: String) {
        store.selectedSection = .moment
        store.newMoment()
        store.draft.text = text
        signals.focus += 1
    }

    private func search(_ term: String) async {
        isSearching = true
        defer { isSearching = false }
        do {
            let found = try await CatalogueResults.search(term)
            guard !Task.isCancelled else { return }
            results = found
            problem = nil
        } catch {
            guard !Task.isCancelled else { return }
            results = CatalogueResults()
            problem = DiscoveryFailure(error) ?? .catalogUnavailable
        }
        answered = term
    }
}

/// An artist or an album as the catalogue lists it.
struct CatalogueEntry: Identifiable, Hashable {
    let id: String
    let title: String
    /// The artist of an album; nothing for an artist.
    let detail: String
    let artwork: String
}

struct CatalogueResults {
    var songs: [Song] = []
    var artists: [CatalogueEntry] = []
    var albums: [CatalogueEntry] = []

    var isEmpty: Bool { songs.isEmpty && artists.isEmpty && albums.isEmpty }

    static func search(_ term: String) async throws -> CatalogueResults {
#if DEBUG
        if SampleScene.isActive { return try SampleData(scene: .result).catalogue(term) }
#endif
        guard await MusicAuthorization.request() == .authorized else { throw NativeDiscoveryError.musicAuthorizationDenied }
        var request = MusicCatalogSearchRequest(term: term, types: [MusicKit.Song.self, MusicKit.Artist.self, MusicKit.Album.self])
        request.limit = 25
        let response = try await CatalogAccess.read { try await request.response() }
        return CatalogueResults(
            songs: Song.grouped(response.songs.map(Song.init(musicKitSong:))),
            artists: response.artists.prefix(5).map {
                CatalogueEntry(id: $0.id.rawValue, title: $0.name, detail: "",
                               artwork: $0.artwork?.url(width: 160, height: 160)?.absoluteString ?? "")
            },
            albums: response.albums.prefix(8).map {
                CatalogueEntry(id: $0.id.rawValue, title: $0.title, detail: $0.artistName,
                               artwork: $0.artwork?.url(width: 160, height: 160)?.absoluteString ?? "")
            })
    }
}
