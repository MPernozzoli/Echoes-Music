import Foundation
import FoundationModels

struct Sample: Decodable {
    let id: Int
    let index: Int
    let term: String
    let tracks: [Track]
    struct Track: Decodable {
        let id, title, artist, album: String
        let year: Int?
        let genres: [String]
    }
}

struct Interpretation: Decodable {
    let id: Int
    let queries, genres, topics, languages: [String]?
    let energy, mood: String?
}

@main struct Selection {
    @MainActor static func main() async throws {
        guard SystemLanguageModel.default.isAvailable else { exit(2) }
        let engine = NativeDiscoveryEngine()
        func lines(_ arg: Int) throws -> [String] {
            try String(contentsOfFile: CommandLine.arguments[arg], encoding: .utf8).split(separator: "\n").map(String.init)
        }
        let prompts = try lines(1)
        let intents = try lines(2).map { try JSONDecoder().decode(Interpretation.self, from: Data($0.utf8)) }
        let catalog = try lines(3).map { try JSONDecoder().decode(Sample.self, from: Data($0.utf8)) }
        var failed = false
        for test in intents.prefix(5) {
            let prompt = prompts[test.id - 1].components(separatedBy: "\t")[2]
            let data = catalog.filter { $0.id == test.id }
            let queries = test.queries ?? []
            guard !queries.isEmpty, data.map(\.term) == queries else { failed = true; continue }
            let candidates = data.flatMap { group in
                group.tracks.enumerated().map { index, row in
                    CatalogCandidate(id: row.id, title: row.title, artist: row.artist, album: row.album,
                                     year: row.year, genres: row.genres, queryIndex: group.index, resultIndex: index)
                }
            }
            let intent = GeneratedMusicIntent(moodLabel: test.mood ?? "", energy: test.energy ?? "", intimacy: 3,
                catharsis: "medium", emotionalTension: "medium", themes: [], genres: test.genres ?? [],
                eras: [], languages: test.languages ?? [], lyricalTopics: test.topics ?? [], catalogQueries: queries, narrativeReply: "", adjacentInterpretations: [])
            let start = Date()
            let result = try await engine.select(candidates, prompt: prompt, intent: intent, taste: .empty, useIntelligence: true)
            print(test.id, prompt, "seconds", Date().timeIntervalSince(start))
            if result.isEmpty { failed = true }
            for song in result {
                precondition(candidates.contains { $0.id == song.appleMusicID })
                print(song.appleMusicID ?? "", song.artist, "-", song.title, song.releaseYear ?? 0)
            }
            fflush(stdout)
        }
        if failed || intents.count < 5 { exit(1) }
    }
}
