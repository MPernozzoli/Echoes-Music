import Foundation
import FoundationModels

// On-device integration test with original lyrics and no network dependency.
@main struct LyricMeaning {
    @MainActor static func main() async throws {
        guard SystemLanguageModel.default.isAvailable else { print("Apple Intelligence unavailable"); exit(2) }
        let prompt = "Un brano sull’amicizia in francese"
        var intent = TaxonomyFallback.interpret(prompt: prompt, language: .it, taste: .empty)
        intent.languages = ["francese"]
        intent.lyricalTopics = ["amicizia"]
        intent.catalogQueries = ["amitié"]
        let records = [
            LyricRecord(artistName: "A", trackName: "Le banc bleu", plainLyrics: """
            Depuis la cour de récréation, on partage nos secrets et nos goûters.
            Quand les autres se moquaient de moi, tu prenais ma défense.
            Vingt ans plus tard, quand tu as perdu ton travail, je suis venu chaque soir.
            On est comme deux frères qui se sont choisis, toujours là l’un pour l’autre.
            """, instrumental: false),
            LyricRecord(artistName: "B", trackName: "Amitié", plainLyrics: """
            Je mesure la température de la mer et la vitesse du vent.
            Le bulletin annonce une tempête sur toute la côte cette nuit.
            Les vagues dépassent la digue et la pluie inonde le port.
            """, instrumental: false)
        ]
        let candidates = records.enumerated().map { index, row in
            CatalogCandidate(id: row.artistName, title: row.trackName, artist: row.artistName,
                album: "", year: nil, genres: [], fromTopicPlaylist: index == 0,
                queryIndex: index, resultIndex: index == 0 ? 11 : 0)
        }
        let selected = try await NativeDiscoveryEngine().select(candidates, prompt: prompt, intent: intent,
            taste: .empty, useIntelligence: true, research: LyricResearch(records: records))
        print("Selected", selected.map(\.title))
        guard selected.map(\.artist) == ["A"] else { exit(1) }
    }
}
