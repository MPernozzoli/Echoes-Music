import Foundation
import FoundationModels
import MusicKit

enum NativeDiscoveryError: LocalizedError {
    case intelligenceUnavailable(String)
    case musicAuthorizationDenied
    case noCatalogResults

    var errorDescription: String? {
        switch self {
        case .intelligenceUnavailable(let reason): reason
        case .musicAuthorizationDenied: "Apple Music access is required to search and play the catalog."
        case .noCatalogResults: "No verified Apple Music tracks matched this request. Try a broader description."
        }
    }
}

@Generable(description: "A structured musical interpretation of an emotional discovery request")
struct GeneratedMusicIntent {
    var moodLabel: String
    var energy: String
    var intimacy: Int
    var catharsis: String
    var emotionalTension: String
    var themes: [String]
    var genres: [String]
    var eras: [String]
    var languages: [String]
    var catalogQueries: [String]
    var narrativeReply: String
    var adjacentInterpretations: [String]
}

struct CatalogCandidate: Sendable {
    let song: MusicKit.Song
    let queryIndex: Int
    let resultIndex: Int
}

struct NativeDiscoveryResult: Sendable {
    let emotionalProfile: EmotionalProfile
    let songs: [Song]
    let narrativeReply: String
    let adjacentInterpretations: [String]
    let conversationMemory: ConversationMemory
    let tasteUpdate: UserTasteProfileUpdate
}

@MainActor
final class NativeDiscoveryEngine {
    private let model = SystemLanguageModel.default

    func discover(
        prompt: String,
        mode: MusicSearchMode,
        language: DescriptionLanguage,
        memory: ConversationMemory?,
        taste: UserTasteProfile
    ) async throws -> NativeDiscoveryResult {
        let effectivePrompt = mode == .lucky ? luckyPrompt(taste: taste) : prompt
        let intent = try await interpret(
            prompt: effectivePrompt,
            language: language,
            memory: memory,
            taste: taste
        )

        let candidates = try await searchCatalog(queries: normalizedQueries(intent.catalogQueries, fallback: effectivePrompt))
        let ranked = CandidateRanker.rank(candidates, intent: intent, taste: taste)
        guard !ranked.isEmpty else { throw NativeDiscoveryError.noCatalogResults }

        let profile = EmotionalProfile(
            themes: Array(intent.themes.prefix(8)),
            mood: intent.moodLabel,
            energy: normalizedBand(intent.energy).capitalized,
            intimacy: "\(min(5, max(1, intent.intimacy)))/5",
            catharsis: normalizedBand(intent.catharsis).capitalized,
            emotionalTension: normalizedBand(intent.emotionalTension).capitalized
        )
        let axes = StandardAxes(
            moodLabel: String(intent.moodLabel.prefix(120)),
            energy: normalizedBand(intent.energy),
            intimacy: min(5, max(1, intent.intimacy)),
            catharsis: normalizedBand(intent.catharsis),
            emotionalTension: normalizedBand(intent.emotionalTension),
            dominantThemes: Array(intent.themes.prefix(8))
        )
        let summary = [memory?.threadSummary, "Current request: \(effectivePrompt). Mood: \(intent.moodLabel)."]
            .compactMap { $0 }
            .joined(separator: " ")
        let tasteGenres = Array(NSOrderedSet(array: taste.genreAffinityTags + intent.genres).array.compactMap { $0 as? String }.prefix(12))
        let tasteLanguages = Array(NSOrderedSet(array: taste.preferredLanguages + intent.languages).array.compactMap { $0 as? String }.prefix(6))

        return NativeDiscoveryResult(
            emotionalProfile: profile,
            songs: Array(ranked.prefix(8)),
            narrativeReply: intent.narrativeReply,
            adjacentInterpretations: Array(intent.adjacentInterpretations.prefix(3)),
            conversationMemory: ConversationMemory(threadSummary: String(summary.prefix(900)), standardAxes: axes),
            tasteUpdate: UserTasteProfileUpdate(
                globalSummary: taste.globalSummary.isEmpty ? "Prefers \(intent.genres.prefix(3).joined(separator: ", ")) with a \(intent.moodLabel.lowercased()) character." : nil,
                userStandardAxes: axes,
                genreAffinityTags: tasteGenres,
                preferredLanguages: tasteLanguages
            )
        )
    }

    private func interpret(
        prompt: String,
        language: DescriptionLanguage,
        memory: ConversationMemory?,
        taste: UserTasteProfile
    ) async throws -> GeneratedMusicIntent {
        guard model.isAvailable else {
            return TaxonomyFallback.interpret(prompt: prompt, language: language, taste: taste)
        }

        let instructions = """
        You are Echoes, a privacy-first music discovery interpreter. Convert the request into musical intent.
        Never claim that a song exists and do not output song recommendations. Catalog queries must be short,
        useful Apple Music searches based on genres, eras, moods, instruments, languages or artist directions.
        Return 3 to 5 varied queries. Use low, medium or high for energy, catharsis and emotional tension.
        Intimacy is an integer from 1 to 5. Keep themes concise. Write narrativeReply in the requested language,
        as one warm paragraph of 2 to 4 sentences. Produce 2 or 3 short adjacent interpretations.
        """
        let session = LanguageModelSession(model: model, instructions: instructions)
        let context = """
        User request: \(prompt)
        Output language: \(language.rawValue == "auto" ? "same as the user" : language.rawValue)
        Conversation memory: \(memory?.threadSummary ?? "none")
        Taste summary: \(taste.globalSummary.isEmpty ? "none" : taste.globalSummary)
        Preferred genres: \(taste.genreAffinityTags.joined(separator: ", "))
        Preferred languages: \(taste.preferredLanguages.joined(separator: ", "))
        The current request always overrides memory and taste.
        """
        return try await session.respond(to: context, generating: GeneratedMusicIntent.self).content
    }

    private func searchCatalog(queries: [String]) async throws -> [CatalogCandidate] {
        let authorization = await MusicAuthorization.request()
        guard authorization == .authorized else { throw NativeDiscoveryError.musicAuthorizationDenied }

        var all: [CatalogCandidate] = []
        for (queryIndex, query) in queries.enumerated() {
            var request = MusicCatalogSearchRequest(term: query, types: [MusicKit.Song.self])
            request.limit = 12
            let response = try await request.response()
            for (resultIndex, song) in response.songs.enumerated() {
                all.append(CatalogCandidate(song: song, queryIndex: queryIndex, resultIndex: resultIndex))
            }
        }
        return all
    }

    private func normalizedQueries(_ queries: [String], fallback: String) -> [String] {
        let clean = queries.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return Array((clean.isEmpty ? [fallback] : clean).prefix(5))
    }

    private func normalizedBand(_ value: String) -> String {
        let band = value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["low", "medium", "high"].contains(band) ? band : "medium"
    }

    private func luckyPrompt(taste: UserTasteProfile) -> String {
        let tasteText = taste.globalSummary.isEmpty ? "an emotionally resonant discovery" : taste.globalSummary
        return "Surprise me with a coherent but not obvious musical path based on this taste: \(tasteText)"
    }
}

enum CandidateRanker {
    static func rank(
        _ candidates: [CatalogCandidate],
        intent: GeneratedMusicIntent,
        taste: UserTasteProfile
    ) -> [Song] {
        var bestByWork: [String: (CatalogCandidate, Int)] = [:]
        let desiredTerms = Set((intent.genres + intent.themes + intent.eras + intent.languages + taste.genreAffinityTags)
            .flatMap(tokens))

        for candidate in candidates {
            let song = candidate.song
            let workKey = canonical("\(song.title)|\(song.artistName)")
            let metadataTerms = Set((song.genreNames + [song.title, song.artistName, song.albumTitle ?? ""]).flatMap(tokens))
            let overlap = desiredTerms.intersection(metadataTerms).count
            let catalogScore = max(0, 30 - candidate.resultIndex * 2 - candidate.queryIndex)
            let semanticScore = min(30, overlap * 6)
            let noveltyScore = candidate.queryIndex > 1 ? 8 : 4
            let exactPreference = taste.genreAffinityTags.contains { tag in song.genreNames.joined(separator: " ").localizedCaseInsensitiveContains(tag) } ? 12 : 0
            let versionPenalty = isVersion(song.title) ? 8 : 0
            let score = min(100, max(65, 48 + catalogScore + semanticScore + noveltyScore + exactPreference - versionPenalty))
            if score > (bestByWork[workKey]?.1 ?? -1) { bestByWork[workKey] = (candidate, score) }
        }

        var artistCounts: [String: Int] = [:]
        return bestByWork.values
            .sorted { lhs, rhs in lhs.1 > rhs.1 }
            .compactMap { candidate, score -> Song? in
                let item = candidate.song
                let artistKey = canonical(item.artistName)
                guard artistCounts[artistKey, default: 0] < 2 else { return nil }
                artistCounts[artistKey, default: 0] += 1
                let tags = Array((item.genreNames + intent.themes).uniqued().prefix(3))
                let artwork = item.artwork?.url(width: 600, height: 600)?.absoluteString ?? ""
                let year = item.releaseDate.map { Calendar.current.component(.year, from: $0) }
                return Song(
                    id: "apple_music-\(item.id.rawValue)", title: item.title, artist: item.artistName,
                    album: item.albumTitle ?? "", releaseYear: year, artwork: artwork,
                    emotionalTags: tags,
                    explanation: explanation(for: item, intent: intent), relevanceScore: score,
                    provider: .appleMusic, spotifyURI: nil, appleMusicID: item.id.rawValue,
                    previewURL: item.previewAssets?.first?.url?.absoluteString
                )
            }
    }

    private static func explanation(for song: MusicKit.Song, intent: GeneratedMusicIntent) -> String {
        let theme = intent.themes.first ?? intent.moodLabel
        let genre = song.genreNames.first ?? "sound"
        return "Its \(genre.lowercased()) character gives \(theme.lowercased()) a distinct place in this emotional arc."
    }

    private static func isVersion(_ title: String) -> Bool {
        let lower = title.lowercased()
        return [" live", "remaster", " remix", "acoustic", "demo"].contains { lower.contains($0) }
    }

    private static func canonical(_ value: String) -> String {
        tokens(value).joined(separator: " ")
    }

    private static func tokens(_ value: String) -> [String] {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 2 }
    }
}

enum TaxonomyFallback {
    static func interpret(prompt: String, language: DescriptionLanguage, taste: UserTasteProfile) -> GeneratedMusicIntent {
        let lower = prompt.lowercased()
        let energetic = ["energia", "dance", "party", "corsa", "workout", "euforia"].contains { lower.contains($0) }
        let quiet = ["calma", "quiet", "sleep", "pace", "triste", "nostalgia", "malincon"].contains { lower.contains($0) }
        let energy = energetic ? "high" : (quiet ? "low" : "medium")
        let themes = lower.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count > 4 }.prefix(6)
        let genres = taste.genreAffinityTags.isEmpty ? ["indie", "alternative", "singer-songwriter"] : Array(taste.genreAffinityTags.prefix(4))
        return GeneratedMusicIntent(
            moodLabel: quiet ? "Reflective" : (energetic ? "Euphoric" : "Open-ended"),
            energy: energy, intimacy: quiet ? 4 : 3, catharsis: energetic ? "high" : "medium",
            emotionalTension: quiet ? "medium" : "low", themes: Array(themes), genres: genres,
            eras: [], languages: language == .auto ? taste.preferredLanguages : [language.rawValue],
            catalogQueries: [prompt, "\(genres.prefix(2).joined(separator: " ")) \(energy) mood"],
            narrativeReply: "A selection shaped locally from the emotional temperature of your request, balancing familiarity with room for discovery.",
            adjacentInterpretations: ["A more intimate variation", "A more cathartic direction"]
        )
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
