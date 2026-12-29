import Foundation
import MusicKit

/// Reads the person's Apple Music library and listening, reduced to artist,
/// genre, year and play count. Nothing here leaves the device: the samples are
/// folded into the on-device user memory and discarded.
///
/// Every source is bounded (fixed limits, no paging through a whole library) and
/// optional: when one of the additional requests fails the others still count.
enum MusicLibraryInsight {
    /// Never prompts: analysis only runs once access was already granted.
    static var authorised: Bool { MusicAuthorization.currentStatus == .authorized }

    private static func year(_ date: Date?) -> Int? {
        date.map { Calendar.current.component(.year, from: $0) }
    }

    private static func sample(_ song: MusicKit.Song, plays: Bool = true) -> ListeningSample {
        ListeningSample(artist: song.artistName, genres: song.genreNames, year: year(song.releaseDate),
                        plays: plays ? song.playCount ?? 0 : 0)
    }

    private static func sample(_ album: MusicKit.Album, plays: Int) -> ListeningSample? {
        // "Various Artists" says nothing about whom the person listens to.
        guard !album.artistName.isEmpty, album.isCompilation != true else { return nil }
        return ListeningSample(artist: album.artistName, genres: album.genreNames, year: year(album.releaseDate), plays: plays)
    }

    /// The library: recently added songs and albums and the artists collected most. With
    /// `listening` (the person's "use my listening history" switch) also what the library knows
    /// about playing: the most and the most recently played songs, their play counts, the albums
    /// in rotation and the playlists played lately. Without it nothing about when or how often
    /// something was played is asked for or kept.
    static func library(listening: Bool) async throws -> [ListeningSample] {
        var played = MusicLibraryRequest<MusicKit.Song>()
        played.limit = 200
        played.sort(by: \.playCount, ascending: false)
        var added = MusicLibraryRequest<MusicKit.Song>()
        added.limit = listening ? 100 : 200
        added.sort(by: \.libraryAddedDate, ascending: false)
        var seen = Set<MusicItemID>()
        var samples: [ListeningSample] = []
        for request in listening ? [played, added] : [added] {
            try Task.checkCancellation()
            for song in try await request.response().items where seen.insert(song.id).inserted {
                samples.append(sample(song, plays: listening))
            }
        }
        // The requests above decide whether the analysis succeeded. The rest add signal when available.
        if listening {
            var current = MusicLibraryRequest<MusicKit.Song>()
            current.limit = 100
            current.sort(by: \.lastPlayedDate, ascending: false)
            if let songs = try? await current.response().items {
                for song in songs where song.lastPlayedDate != nil && seen.insert(song.id).inserted {
                    samples.append(sample(song))
                }
            }
        }
        try Task.checkCancellation()
        samples += await albums(listening: listening)
        try Task.checkCancellation()
        samples += await artists()
        try Task.checkCancellation()
        if listening { samples += await playlists(excluding: seen) }
        return samples
    }

    /// The recordings played most, by work (artist and title, any edition), so they are not proposed
    /// again. Three plays or more, the top 500. Held in memory by the caller, never stored.
    static func mostPlayed() async -> ProposalIndex {
        guard authorised else { return ProposalIndex() }
        var request = MusicLibraryRequest<MusicKit.Song>()
        request.limit = 500
        request.sort(by: \.playCount, ascending: false)
        var index = ProposalIndex()
        guard let songs = try? await request.response().items else { return index }
        for song in songs where (song.playCount ?? 0) >= 3 {
            index.keys.insert(Song.workKey(artist: song.artistName, title: song.title))
        }
        return index
    }

    /// Library albums added lately and, with `listening`, played lately. An album counts more than a single song.
    private static func albums(listening: Bool) async -> [ListeningSample] {
        var recent = MusicLibraryRequest<MusicKit.Album>()
        recent.limit = 60
        recent.sort(by: \.lastPlayedDate, ascending: false)
        var added = MusicLibraryRequest<MusicKit.Album>()
        added.limit = 40
        added.sort(by: \.libraryAddedDate, ascending: false)
        var seen = Set<MusicItemID>()
        var samples: [ListeningSample] = []
        for (request, playedOnly) in listening ? [(recent, true), (added, false)] : [(added, false)] {
            guard !Task.isCancelled, let albums = try? await request.response().items else { continue }
            for album in albums where !playedOnly || album.lastPlayedDate != nil {
                guard seen.insert(album.id).inserted, let entry = sample(album, plays: playedOnly ? 3 : 1) else { continue }
                samples.append(entry)
            }
        }
        return samples
    }

    /// The artists with the most albums in the library: whom the person collects.
    private static func artists() async -> [ListeningSample] {
        var request = MusicLibraryRequest<MusicKit.Artist>()
        request.limit = 60
        request.sort(by: \.albumCount, ascending: false)
        guard let artists = try? await request.response().items else { return [] }
        return artists.compactMap { artist in
            guard !artist.name.isEmpty else { return nil }
            return ListeningSample(artist: artist.name, genres: artist.genreNames ?? [], year: nil, plays: 1)
        }
    }

    /// Tracks of the few playlists played most recently, a bounded sample of each.
    private static func playlists(excluding known: Set<MusicItemID>) async -> [ListeningSample] {
        var request = MusicLibraryRequest<MusicKit.Playlist>()
        request.limit = 4
        request.sort(by: \.lastPlayedDate, ascending: false)
        guard let playlists = try? await request.response().items else { return [] }
        var seen = known
        var samples: [ListeningSample] = []
        for playlist in playlists where playlist.lastPlayedDate != nil {
            guard !Task.isCancelled,
                  let tracks = try? await playlist.with([.tracks], preferredSource: .library).tracks else { continue }
            for track in tracks.prefix(40) where seen.insert(track.id).inserted {
                guard case .song(let song) = track else { continue }
                samples.append(sample(song))
            }
        }
        return samples
    }

    /// What was played recently in Apple Music, on any device and outside Echoes:
    /// songs, the albums they came from and what Apple Music reports as heavy rotation.
    static func recentlyPlayed() async throws -> [ListeningSample] {
        var samples: [ListeningSample] = []
        for offset in [0, 30] {
            try Task.checkCancellation()
            var request = MusicRecentlyPlayedRequest<MusicKit.Song>()
            request.limit = 30
            if offset > 0 { request.offset = offset }
            do {
                let items = try await request.response().items
                samples += items.map { ListeningSample(artist: $0.artistName, genres: $0.genreNames,
                    year: year($0.releaseDate), plays: 1) }
                if items.count < 30 { break }
            } catch {
                try Task.checkCancellation()
                if samples.isEmpty { throw error }
                break
            }
        }
        try Task.checkCancellation()
        var containers = MusicRecentlyPlayedContainerRequest()
        containers.limit = 25
        if let items = try? await containers.response().items {
            for item in items {
                // Playlists and stations carry a curator, not an artist.
                if case .album(let album) = item, let entry = sample(album, plays: 2) { samples.append(entry) }
            }
        }
        try Task.checkCancellation()
        samples += await heavyRotation()
        return samples
    }

    private struct HeavyRotation: Decodable {
        struct Resource: Decodable {
            struct Attributes: Decodable {
                let artistName: String?
                let genreNames: [String]?
                let releaseDate: String?
            }
            let type: String
            let attributes: Attributes?
        }
        let data: [Resource]
    }

    /// Apple Music's own "heavy rotation" list. MusicKit has no typed request for it,
    /// so this reads the documented endpoint; any failure simply adds nothing.
    private static func heavyRotation() async -> [ListeningSample] {
        guard let url = URL(string: "https://api.music.apple.com/v1/me/history/heavy-rotation?limit=10"),
              let response = try? await MusicDataRequest(urlRequest: URLRequest(url: url)).response(),
              let list = try? JSONDecoder().decode(HeavyRotation.self, from: response.data) else { return [] }
        return list.data.compactMap { item in
            guard item.type.hasSuffix("albums"), let artist = item.attributes?.artistName, !artist.isEmpty,
                  artist.caseInsensitiveCompare("Various Artists") != .orderedSame else { return nil }
            return ListeningSample(artist: artist, genres: item.attributes?.genreNames ?? [],
                                   year: item.attributes?.releaseDate.flatMap { Int($0.prefix(4)) }, plays: 6)
        }
    }

    /// Artists of the albums Apple Music currently recommends to this person. These are
    /// suggestions, not listening: they never enter the taste memory, they only give
    /// Surprise Me real directions next to what the person already plays.
    static func recommendedArtists() async -> [ListeningSample] {
        guard authorised else { return [] }
        var request = MusicPersonalRecommendationsRequest()
        request.limit = 12
        guard let recommendations = try? await request.response().recommendations else { return [] }
        var seen = Set<String>()
        var samples: [ListeningSample] = []
        for recommendation in recommendations {
            for album in recommendation.albums.prefix(6) {
                guard let entry = sample(album, plays: 0),
                      seen.insert(CandidateRanker.canonical(entry.artist)).inserted else { continue }
                samples.append(entry)
            }
        }
        return Array(samples.prefix(40))
    }
}
