import Foundation

// The moment decides, taste only nudges, much-played songs stay out. Invented library only.
@main struct TasteChecks {
    @MainActor static func main() async throws {
        var memory = UserMemory()
        var samples: [ListeningSample] = []
        for (artist, plays) in [("The Longest Johns", 80), ("Noah Kahan", 60), ("Old Crow Medicine Show", 50)] {
            samples.append(ListeningSample(artist: artist, genres: ["Folk", "Music"], year: 2019, plays: plays))
        }
        memory.foldLibrary(samples)
        memory.foldHistory(samples)
        var empty = UserTasteProfile.empty
        empty.memory = memory
        let taste = empty.personalised(favorites: [], history: [])
        precondition(taste.genreAffinityTags.contains("Folk") && !taste.globalSummary.isEmpty, "the profile holds a taste")

        // Nothing of it reaches the model that chooses what to search.
        let prompt = "Lifting weights at the gym"
        let context = NativeDiscoveryEngine.interpretContext(prompt: prompt, notes: "none", taste: taste, languageName: "English")
        for word in ["Folk", "Longest Johns", "Kahan", "Old Crow", "Taste", "Preferred"] {
            precondition(!context.localizedStandardContains(word), "taste in the interpretation: \(word)")
        }

        func row(_ id: String, _ title: String, _ artist: String, genre: String, query: Int, rank: Int) -> CatalogCandidate {
            CatalogCandidate(id: id, title: title, artist: artist, album: "", year: 2019, genres: [genre],
                             queryIndex: query, resultIndex: rank)
        }
        let intent = TaxonomyFallback.interpret(prompt: "rock for the gym", language: .en, taste: .empty)
        var searching = intent
        searching.catalogQueries = ["Ministry", "Noah Kahan"]
        // Taste does not bring in a row that does not qualify, and does not pass one that fits better.
        let weak = row("1", "Third Song", "Noah Kahan", genre: "Folk", query: 1, rank: 8)
        precondition(CandidateRanker.shortlist([weak], prompt: prompt, intent: searching, taste: taste).isEmpty,
                     "taste admitted a row the request did not")
        let asked = row("2", "Gym Song", "Ministry", genre: "Rock", query: 0, rank: 0)
        let usual = row("3", "Usual Song", "Noah Kahan", genre: "Folk", query: 1, rank: 0)
        precondition(CandidateRanker.shortlist([usual, asked], prompt: prompt, intent: searching, taste: taste).first?.id == "apple_music-2")
        // Between rows that fit equally it still orients.
        let other = row("0", "Other Song", "Someone Else", genre: "Pop", query: 0, rank: 0)
        precondition(CandidateRanker.shortlist([other, usual], prompt: prompt, intent: searching, taste: taste).first?.id == "apple_music-3")

        // A much-played song is not proposed again, in any edition; a named artist keeps theirs.
        var heard = ProposalIndex()
        heard.keys = [Song.workKey(artist: "The Longest Johns", title: "Wellerman")]
        let played = row("4", "Wellerman (Remastered)", "The Longest Johns", genre: "Folk", query: 0, rank: 0)
        let fresh = row("5", "Another Tide", "The Longest Johns", genre: "Folk", query: 0, rank: 1)
        precondition(CandidateRanker.unheard([played, fresh], heard: heard, words: prompt).map(\.id) == ["5"])
        precondition(CandidateRanker.unheard([played, fresh], heard: heard, words: "only The Longest Johns").count == 2)
        let engine = NativeDiscoveryEngine()
        var songs = TaxonomyFallback.interpret(prompt: "folk", language: .en, taste: .empty)
        songs.catalogQueries = ["The Longest Johns"]
        let kept = try await engine.select([played, fresh], prompt: prompt, intent: songs, taste: taste,
                                           useIntelligence: false, heard: heard, words: prompt)
        precondition(kept.map(\.id) == ["apple_music-5"], "a much-played song was proposed: \(kept.map(\.title))")
        engine.mostPlayedOverride = { heard }
        let on = await engine.mostPlayed()
        engine.usesListeningHistory = false
        let off = await engine.mostPlayed()
        precondition(!on.isEmpty && off.isEmpty, "with the history switch off nothing about plays is read")

        // A photo gets one song, by design.
        precondition(CandidateRanker.songLimit(NativeDiscoveryEngine.photoStandIn, scene: true) == 1)
        precondition(CandidateRanker.songLimit("") == CandidateRanker.most)
        precondition(CandidateRanker.songLimit("Just one song for tonight") == 1)

        print("PASS — taste: left out of the interpretation, never admits a row, much-played songs stay out")
    }
}
