import Foundation
import MusicKit

extension Song {
    init(musicKitSong item: MusicKit.Song) {
        self.init(
            id: "apple_music-\(item.id.rawValue)",
            title: item.title,
            artist: item.artistName,
            album: item.albumTitle ?? "",
            releaseYear: item.releaseDate.map { Calendar.current.component(.year, from: $0) },
            artwork: item.artwork?.url(width: 600, height: 600)?.absoluteString ?? "",
            emotionalTags: Array(item.genreNames.prefix(3)),
            explanation: "",
            relevanceScore: 100,
            provider: .appleMusic,
            spotifyURI: nil,
            appleMusicID: item.id.rawValue,
            previewURL: item.previewAssets?.first?.url?.absoluteString,
            catalogURL: item.url?.absoluteString
        )
    }
}

enum ListeningMode: String, CaseIterable, Identifiable, Codable {
    case automatic = "Automatic"
    case song = "Song"
    case artist = "Artist"
    case album = "Album"
    case mood = "Mood or memory"
    case melody = "Melody"
    case genre = "Genre"
    case voice = "Voice"
    case lyrics = "Lyrical themes"
    case similar = "Similar music"

    var id: String { rawValue }
    var exact: Bool { [.song, .artist, .album].contains(self) }
    var comparison: Bool { [.melody, .genre, .voice, .lyrics, .similar].contains(self) }
    var hint: String {
        if comparison { return "Reference song by artist" }
        switch self {
        case .song: return "Song by artist"
        case .artist: return "Artist name"
        case .album: return "Album by artist"
        default: return "A song, feeling or memory"
        }
    }
}

struct ListeningRequest {
    let mode: ListeningMode
    let name: String
    let artist: String

    static func parse(_ text: String, mode: ListeningMode = .automatic) -> Self {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        func match(_ pattern: String, in source: String) -> [String]? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let result = regex.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)) else { return nil }
            return (1..<result.numberOfRanges).map { i in
                guard let range = Range(result.range(at: i), in: source) else { return "" }
                return String(source[range]).trimmingCharacters(in: CharacterSet(charactersIn: " \"“”?!"))
            }
        }
        var kind = mode
        var subject = prompt
        if mode == .automatic {
            if let artist = CandidateRanker.exclusiveArtist(prompt) { return Self(mode: .artist, name: artist, artist: "") }
            if let parts = match(#"^.*?\b(similar to|similar (?:in )?(?:melody|genre|voice|lyrics) to|sounds? like|like|simil[ei] a|come|same .{1,20} as)\s+(.+)$"#, in: prompt),
               parts[0].lowercased() != "come" || prompt.contains(" di ") || prompt.contains("\""),
               !prompt.localizedStandardContains("feel like"), !prompt.localizedStandardContains("feels like"),
               !prompt.localizedStandardContains("would like"), !prompt.localizedStandardContains("i'd like"),
               parts[0].lowercased() != "like" || prompt.contains(" by ") || prompt.contains("\"") || prompt.lowercased().hasPrefix("songs like ") {
                let lower = prompt.lowercased()
                let axes: [(ListeningMode, [String])] = [(.melody, ["melod", "tune"]), (.voice, ["voice","vocal","voce"]),
                                                      (.lyrics, ["lyric","testo","testi"]), (.genre, ["genre","genere"])]
                kind = axes.first { $0.1.contains(where: lower.contains) }?.0 ?? .similar
                subject = parts[1].replacingOccurrences(
                    of: #"(?i),?\s+(?:per (?:la |il )?(?:melodia|voce|genere|testo)|in (?:melody|voice|genre|lyrics))$"#,
                    with: "", options: .regularExpression)
            } else if let parts = match(#"^(?:(?:please |can you |i'd like |voglio |vorrei )?(?:play |find |put on |show me |cerca |metti |ascoltare )?)?(?:the |l['’]|il |la )?(album|record|artist|artista|song|track|brano|canzone|songs by|music by|brani di|canzoni di)[: ]+\s*(.+)$"#, in: prompt) {
                let label = parts[0].lowercased()
                kind = ["album","record"].contains(label) ? .album : ["song","track","brano","canzone"].contains(label) ? .song : .artist
                subject = parts[1]
                if kind == .song && match(#"^(?:(?:per|for|da|about|that|to|su|sul|sulla|sugli|sulle)\s+|sull[’'])"#, in: subject) != nil { kind = .mood }
                if label == "music by" && match(#"^(?:the|my|a) (?:lake|river|sea|window|beach|fire)\b"#, in: subject) != nil { kind = .mood }
            } else if let parts = match(#"^(?:(?:please |can you )?(?:play|find|put on|metti|cerca)\s+)(.+)$"#, in: prompt),
                      parts[0].contains(" by ") || parts[0].contains(" di ") || parts[0].first?.isUppercase == true {
                kind = .automatic
                subject = parts[0]
            } else if match(#"\b(?:vibes?|moods?|memor(?:y|ies)|ricord[io]|sottofondo|atmosfera|nostalgi[ac]|by (?:the|my|a) (?:lake|river|sea|window|beach|fire))\b"#, in: prompt) != nil {
                kind = .mood
            } else if prompt.contains(" by ") && prompt.split(separator: " ").count <= 10 &&
                        match(#"\b(?:remember|sitting|walking|standing|driving|passing|memories|vibe|mood|night|sunset)\b"#, in: prompt) == nil {
                kind = .song
            } else if !prompt.isEmpty && prompt.split(separator: " ").count <= 5 && prompt.split(separator: " ").allSatisfy({ $0.first?.isUppercase == true || ["of", "the", "and", "in"].contains($0) }) {
                kind = .automatic
            } else {
                kind = .mood
            }
        }
        if kind == .mood { return Self(mode: kind, name: "", artist: "") }
        if kind != .artist, let pair = match(#"^(.+?)\s+(?:by|di|[-–—])\s+(.+?)$"#, in: subject) {
            return Self(mode: kind == .automatic ? .song : kind, name: pair[0], artist: pair[1])
        }
        return Self(mode: kind, name: subject.trimmingCharacters(in: CharacterSet(charactersIn: " \"“”?!")), artist: "")
    }

    var term: String { [name, artist].filter { !$0.isEmpty }.joined(separator: " ") }

    func resolve() async throws -> (ListeningMode, [MusicKit.Song]) {
        guard !name.isEmpty, term.count <= 100, !term.contains("@"), !term.contains("://") else {
            throw NativeDiscoveryError.noCatalogResults
        }
        guard await MusicAuthorization.request() == .authorized else { throw NativeDiscoveryError.musicAuthorizationDenied }
        var search = MusicCatalogSearchRequest(term: term, types: [MusicKit.Song.self, MusicKit.Artist.self, MusicKit.Album.self])
        search.limit = 15
        let result = try await CatalogAccess.read { try await search.response() }
        func matches(_ value: String, _ expected: String) -> Bool {
            let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
            return value.compare(expected, options: options) == .orderedSame
        }
        if mode == .artist || mode == .automatic,
           let item = result.artists.first(where: { matches($0.name, name) }) {
            let detailed = try await item.with([.topSongs])
            return (.artist, Array((detailed.topSongs?.prefix(12) ?? []).filter { matches($0.artistName, item.name) }))
        }
        if mode != .album && mode != .artist {
            let title = Song.workTitle(name)
            let recordings = result.songs.filter {
                Song.workTitle($0.title) == title && (artist.isEmpty || matches($0.artistName, artist))
            }
            let exact = recordings.filter { matches($0.title, name) }
            if !exact.isEmpty || (matches(name, title) && !recordings.isEmpty) {
                return (.song, exact + recordings.filter { !matches($0.title, name) })
            }
        }
        if mode == .album || mode == .automatic,
           let item = result.albums.first(where: { matches($0.title, name) && (artist.isEmpty || matches($0.artistName, artist)) }) {
            let detailed = try await item.with([.tracks])
            let songs = detailed.tracks?.compactMap { track -> MusicKit.Song? in
                if case .song(let song) = track { return song }
                return nil
            } ?? []
            return (.album, songs)
        }
        throw NativeDiscoveryError.noCatalogResults
    }
}
