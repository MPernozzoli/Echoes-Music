import Foundation
import FoundationModels

// Opt-in public catalog test. Use synthetic prompts only. No MusicKit account required.
@main struct LiveLyrics {
    private struct Response: Decodable {
        let results: [Recording]
        struct Recording: Decodable {
            let trackId: Int
            let artistName, trackName: String
            let releaseDate, collectionName, primaryGenreName: String?
        }
    }

    @MainActor static func main() async {
        do {
            try await run()
        } catch {
            print("Test interrupted:", error)
            exit(2)
        }
    }

    @MainActor private static func run() async throws {
        guard SystemLanguageModel.default.isAvailable else { print("Apple Intelligence unavailable"); exit(2) }
        guard CommandLine.arguments.count == 2 else { print("Supply one test prompt"); exit(2) }
        let prompt = CommandLine.arguments[1]
        let engine = NativeDiscoveryEngine()
        let research = LyricResearch()
        var intent = try await engine.interpret(prompt: prompt, language: .it, memory: nil, taste: .empty)
        guard !intent.lyricalTopics.isEmpty else { print("No lyrical topic detected"); exit(1) }
        let initial = engine.normalizedQueries(intent.catalogQueries, prompt: prompt, specific: true)
        let terms = try await research.expandedQueries(initial, prompt: prompt, languages: intent.languages)
        intent.catalogQueries = engine.normalizedQueries(terms, prompt: prompt, specific: true)
        print("Languages", intent.languages, "topics", intent.lyricalTopics, "queries", intent.catalogQueries)
        var candidates: [CatalogCandidate] = []
        for (index, query) in intent.catalogQueries.enumerated() {
            if index > 0 { try await Task.sleep(for: .seconds(3)) }
            var url = URLComponents(string: "https://itunes.apple.com/search?country=IT&entity=song&limit=12")!
            url.queryItems?.append(URLQueryItem(name: "term", value: query))
            guard let endpoint = url.url else { continue }
            let (data, response) = try await URLSession.shared.data(from: endpoint)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let rows = try JSONDecoder().decode(Response.self, from: data).results
            for (position, row) in rows.enumerated() {
                candidates.append(CatalogCandidate(id: String(row.trackId), title: row.trackName, artist: row.artistName,
                    album: row.collectionName ?? "", year: row.releaseDate.flatMap { Int($0.prefix(4)) },
                    genres: [row.primaryGenreName].compactMap { $0 }, queryIndex: index, resultIndex: position))
            }
        }
        let songs = try await engine.select(candidates, prompt: prompt, intent: intent, taste: .empty,
                                            useIntelligence: true, research: research)
        print(candidates.count, "catalog rows,", songs.count, "ranked tracks before display limit")
        for song in songs {
            precondition(candidates.contains { $0.id == song.appleMusicID })
            print(song.appleMusicID ?? "", song.artist, "-", song.title)
        }
        if songs.isEmpty { exit(1) }
    }
}
