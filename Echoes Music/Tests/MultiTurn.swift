import Foundation
import FoundationModels

// Live multi-turn scenario through the real engine: Apple Intelligence and the Apple Music catalog.
// Usage: MultiTurn "first request" "follow-up" "follow-up" …   (or --surprise N)
//        MultiTurn --known "Artist, Artist, …" "request" …   an invented library; every proposed artist of it is marked KNOWN
// Synthetic prompts only. Asserts that no recording or work is proposed twice in the chat,
// except when the listener asks for an earlier list again: then it must be exactly that list.
@main struct MultiTurn {
    @MainActor static func main() async {
        // Lines appear as they are printed, also when the output goes to a file.
        setvbuf(stdout, nil, _IONBF, 0)
        guard SystemLanguageModel.default.isAvailable else { print("Apple Intelligence unavailable"); exit(2) }
        let engine = NativeDiscoveryEngine()
        StandInCatalog.verbose = true
        StandInCatalog.attach(to: engine)
        var arguments = Array(CommandLine.arguments.dropFirst())
        var library: [String] = []
        if arguments.first == "--known", arguments.count >= 2 {
            library = arguments[1].components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            arguments.removeFirst(2)
        }
        var memory: ConversationMemory?
        var searches: [SearchRecord] = []
        var seen = ProposalIndex()
        var repeats = 0
        let surprise = arguments.first == "--surprise"
        let turns = surprise ? Array(repeating: "", count: Int(arguments.dropFirst().first ?? "3") ?? 3) : arguments
        var taste = UserTasteProfile.empty
        if surprise {
            var learned = UserMemory()
            learned.noteRequest(kind: "Mood or memory", genres: ["Jazz", "Soul", "Folk"], eras: [], languages: [])
            taste.memory = learned
            taste = taste.personalised(favorites: [], history: [])
        }
        var knownHits = 0
        if !library.isEmpty {
            var learned = UserMemory()
            learned.foldLibrary(library.enumerated().map { ListeningSample(artist: $0.element, genres: ["Music"], year: nil, plays: 40 - $0.offset) })
            taste.memory = learned
            taste = taste.personalised(favorites: [], history: [])
            print("Known: \(NativeDiscoveryEngine.knownArtists(memory: learned, chat: nil, recent: nil, listening: true))")
        }
        for (number, prompt) in turns.enumerated() {
            let start = Date()
            var stages: [String] = []
            // ECHOES_TRACE=1 prints the engine's own steps for each turn.
            let trace = ModelTrace()
            defer { if ProcessInfo.processInfo.environment["ECHOES_TRACE"] != nil { trace.steps.forEach { print("   · \($0)") } } }
            do {
                let result = try await ModelTrace.$current.withValue(trace) { try await engine.discover(
                    prompt: prompt, mode: surprise ? .lucky : .search, language: .auto, memory: surprise ? nil : memory, history: surprise ? [] : searches,
                    taste: taste, recent: surprise ? seen : nil,
                    progress: { event in
                        switch event {
                        case .stage(let stage): stages.append(stage.rawValue)
                        case .reading(let reading): stages.append("read(\(reading.mood))")
                        case .understood(let kind): stages.append("kind(\(kind.rawValue))")
                        }
                    }) }
                print("\n[\(number + 1)] \(surprise ? "Surprise me" : prompt)  — \(String(format: "%.1f", Date().timeIntervalSince(start)))s")
                print("   understood as: \(result.resolvedRequest ?? "")")
                print("   kind: \(result.listeningMode.rawValue)\(result.reference.map { " · " + $0 } ?? "")")
                print("   stages: \(stages.joined(separator: " > "))  order: \(result.ordering.rawValue)  withheld: \(result.withheld)  limited: \(result.limitedByExclusion)")
                print("   mood: \(result.emotionalProfile.mood), energy \(result.emotionalProfile.energy)  genres: \(result.insight.genres) eras: \(result.insight.eras) languages: \(result.insight.languages) lyrics checked: \(result.lyricsChecked)")
                print("   reply: \(result.narrativeReply)")
                if !library.isEmpty { print("   wish held by the moment: \(result.conversationMemory.novelty?.rawValue ?? "none")") }
                // A list asked for again is meant to repeat; anything else that repeats is a failure.
                let replay = !surprise && result.ordering == .catalog && ChatRefinement.replayTarget(prompt) != nil
                for song in result.songs {
                    let again = seen.contains(song)
                    if again && !replay { repeats += 1 }
                    if replay && !again { repeats += 1 }
                    let known = library.contains { CandidateRanker.sameArtist(song.artist, $0) }
                    if known { knownHits += 1 }
                    print("   \(again ? (replay ? "AGAIN " : "REPEAT ") : "")\(known ? "KNOWN " : "")\(song.artist) — \(song.title) (\(song.releaseYear ?? 0))")
                }
                var record = SearchRecord(id: "s\(number)", prompt: prompt, timestamp: Date(), emotionalProfile: result.emotionalProfile,
                                          songs: result.songs, adjacentInterpretations: [], narrativeReply: result.narrativeReply)
                // Scripted feedback: the first song of the first turn fits, its last one does not.
                if number == 0, !surprise, result.songs.count > 1 {
                    record.feedback = [result.songs[0].id: .fits, result.songs[result.songs.count - 1].id: .doesNotFit]
                }
                searches.append(record)
                memory = result.conversationMemory.reconciled(with: searches)
                for track in ConversationMemory.blank().reconciled(with: [record]).ledger { seen.insert(track) }
            } catch {
                print("\n[\(number + 1)] \(prompt) FAILED: \(error) → \(DiscoveryFailure(error).map(\.rawValue) ?? "cancelled")  stages: \(stages)")
            }
        }
        if let memory, !surprise {
            let input = ConversationMemory.compactionInput(memory: memory, searches: searches)
            let start = Date()
            let summary = await engine.chatSummary(input: input)
            print("\nChat summary (\(String(format: "%.1f", Date().timeIntervalSince(start)))s): \(summary ?? "unavailable")")
            print("Standing wishes: \(memory.constraints ?? [])  ledger: \(memory.ledger.count) rows, \(memory.turnCount) turns")
        }
        if !library.isEmpty { print("\nKnown artists proposed: \(knownHits)") }
        print("\nRepeats: \(repeats)")
        exit(repeats == 0 ? 0 : 1)
    }
}
