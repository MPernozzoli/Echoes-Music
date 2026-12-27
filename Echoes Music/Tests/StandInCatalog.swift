import Foundation

// The public iTunes Search API stands in for MusicKit, which needs the signed app.
// Synthetic test prompts only; this never runs in the app. Responses are cached on disk
// (ECHOES_CATALOG_CACHE) so a before/after comparison reads the same catalogue.
enum StandInCatalog {
    private struct Response: Decodable {
        let results: [Recording]
        struct Recording: Decodable {
            let trackId: Int?
            let artistName, trackName: String?
            let releaseDate, collectionName, primaryGenreName: String?
        }
    }
    nonisolated(unsafe) static var verbose = false
    nonisolated(unsafe) static var requests = 0

    private static func fetch(_ parameters: [(String, String)], path: String = "search") async throws -> Data {
        var url = URLComponents(string: "https://itunes.apple.com/" + path)!
        url.queryItems = parameters.map { URLQueryItem(name: $0.0, value: $0.1) }
        guard let endpoint = url.url else { throw URLError(.badURL) }
        let cache = ProcessInfo.processInfo.environment["ECHOES_CATALOG_CACHE"].map { URL(fileURLWithPath: $0) }
        let name = (path == "search" ? "" : path + "-") + parameters.map { $0.0 + "=" + $0.1 }.joined(separator: "&")
            .addingPercentEncoding(withAllowedCharacters: .alphanumerics)!.prefix(200) + ".json"
        if let cache, let stored = try? Data(contentsOf: cache.appendingPathComponent(String(name))) { return stored }
        for attempt in 0..<4 {
            try await Task.sleep(for: .seconds(attempt == 0 ? 3.1 : 25))
            requests += 1
            let (data, response) = try await URLSession.shared.data(from: endpoint)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { continue }
            if let cache {
                try? FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
                try? data.write(to: cache.appendingPathComponent(String(name)))
            }
            return data
        }
        throw URLError(.badServerResponse)
    }

    private static func rows(_ data: Data, queryIndex: Int) throws -> [CatalogCandidate] {
        var position = 0
        return try JSONDecoder().decode(Response.self, from: data).results.compactMap { row in
            guard let id = row.trackId, let title = row.trackName, let artist = row.artistName else { return nil }
            defer { position += 1 }
            return CatalogCandidate(id: String(id), title: title, artist: artist,
                album: row.collectionName ?? "", year: row.releaseDate.flatMap { Int($0.prefix(4)) },
                genres: [row.primaryGenreName].compactMap { $0 }, queryIndex: queryIndex, resultIndex: position)
        }
    }

    /// Recordings by id, for "play those again".
    @MainActor static func lookup(_ ids: [String]) async throws -> [CatalogCandidate] {
        try rows(try await fetch([("country", "IT"), ("entity", "song"), ("id", ids.joined(separator: ","))], path: "lookup"), queryIndex: 0)
    }

    private struct Artists: Decodable {
        let results: [Row]
        struct Row: Decodable { let artistName: String? }
    }

    /// The catalogue's spelling of an artist name, nil when it has no such artist.
    @MainActor static func artist(_ name: String) async throws -> String? {
        let data = try await fetch([("country", "IT"), ("entity", "musicArtist"), ("limit", "5"), ("term", name)])
        let names = try JSONDecoder().decode(Artists.self, from: data).results.compactMap(\.artistName)
        let found = names.first { CandidateRanker.artistKey($0) == CandidateRanker.artistKey(name) }
            ?? names.first { CandidateRanker.sameArtist($0, name) }
        if verbose { print("   artist check: \(name) → \(found ?? "not in the catalogue")") }
        return found
    }

    /// Wires every catalogue seam of the engine to the stand-in, named songs, albums and artists included. It has no "similar artists".
    @MainActor static func attach(to engine: NativeDiscoveryEngine) {
        engine.catalogOverride = { queries, offset, base in try await search(queries, offset: offset, indexBase: base) }
        engine.catalogLookupOverride = { ids in try await lookup(ids) }
        engine.artistLookupOverride = { name in try await artist(name) }
        engine.referenceOverride = { request in try await reference(request) }
    }

    private struct Albums: Decodable {
        let results: [Row]
        struct Row: Decodable { let collectionId: Int?; let collectionName, artistName: String? }
    }

    private static func same(_ value: String, _ expected: String) -> Bool {
        value.compare(expected, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }

    /// The named song, album or artist, by the rules of `ListeningRequest.resolve`: the claimed kind
    /// first, and only a name the catalogue really has.
    @MainActor static func reference(_ request: ListeningRequest) async throws -> CatalogReference {
        let wanted = request.name.isEmpty ? request.artist : request.name
        guard !wanted.isEmpty, request.term.count <= 100 else { throw NativeDiscoveryError.noCatalogResults }
        var attempts = [(title: wanted, by: request.name.isEmpty ? "" : request.artist)]
        if !request.name.isEmpty, !request.artist.isEmpty, !request.whole.isEmpty { attempts.append((request.whole, "")) }
        func songs(_ rows: [CatalogCandidate]) -> [Song] { rows.map { CandidateRanker.song($0, score: 100) } }
        for attempt in attempts {
            let term = [attempt.title, attempt.by].filter { !$0.isEmpty }.joined(separator: " ")
            for kind in request.lookups {
                switch kind {
                case .artist:
                    guard attempt.by.isEmpty, let name = try await artist(attempt.title) else { continue }
                    let found = try rows(try await fetch([("country", "IT"), ("entity", "song"), ("limit", "25"), ("term", name)]), queryIndex: 0)
                        .filter { CandidateRanker.sameArtist($0.artist, name) }.prefix(12)
                    guard let first = found.first else { continue }
                    if verbose { print("   reference: artist \(name)") }
                    return CatalogReference(kind: .artist, songs: Song.grouped(songs(Array(found))), title: first.title, artist: name,
                                            album: first.album, genres: first.genres, id: first.id)
                case .album:
                    let data = try await fetch([("country", "IT"), ("entity", "album"), ("limit", "15"), ("term", term)])
                    let albums = try JSONDecoder().decode(Albums.self, from: data).results
                        .filter { attempt.by.isEmpty || CandidateRanker.sameArtist($0.artistName ?? "", attempt.by) }
                    let title = Song.workTitle(attempt.title)
                    guard let item = albums.first(where: { same($0.collectionName ?? "", attempt.title) })
                            ?? albums.first(where: { Song.workTitle($0.collectionName ?? "") == title }),
                          let id = item.collectionId else { continue }
                    let tracks = try rows(try await fetch([("country", "IT"), ("entity", "song"), ("id", String(id))], path: "lookup"), queryIndex: 0)
                    guard let first = tracks.first else { continue }
                    if verbose { print("   reference: album \(item.collectionName ?? "") · \(item.artistName ?? "")") }
                    return CatalogReference(kind: .album, songs: songs(tracks), title: first.title, artist: item.artistName ?? first.artist,
                                            album: item.collectionName ?? first.album, genres: first.genres, id: first.id)
                default:
                    let title = Song.workTitle(attempt.title)
                    let recordings = try rows(try await fetch([("country", "IT"), ("entity", "song"), ("limit", "15"), ("term", term)]), queryIndex: 0)
                        .filter { Song.workTitle($0.title) == title && (attempt.by.isEmpty || CandidateRanker.sameArtist($0.artist, attempt.by)) }
                    let exact = recordings.filter { same($0.title, attempt.title) }
                    guard let first = exact.first ?? recordings.first else { continue }
                    if verbose { print("   reference: song \(first.title) · \(first.artist)") }
                    return CatalogReference(kind: .song, songs: Song.grouped(songs(exact + recordings.filter { !same($0.title, attempt.title) })),
                                            title: first.title, artist: first.artist, album: first.album, genres: first.genres, id: first.id)
                }
            }
        }
        throw NativeDiscoveryError.noCatalogResults
    }

    @MainActor static func search(_ queries: [String], offset: Int, indexBase: Int) async throws -> [CatalogCandidate] {
        var candidates: [CatalogCandidate] = []
        if verbose { print("   catalog queries\(offset > 0 ? " (next page)" : ""): \(queries)") }
        for (index, query) in queries.enumerated() {
            var parameters = [("country", "IT"), ("entity", "song"), ("limit", "12"), ("term", query)]
            if offset > 0 { parameters.append(("offset", String(offset))) }
            candidates += try rows(try await fetch(parameters), queryIndex: indexBase + index)
        }
        return candidates
    }
}
