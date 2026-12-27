import Foundation

// Deterministic checks for the chat memory, feedback, user memory and Surprise Me paths.
@main struct MemoryChecks {
    @MainActor static func main() async throws {
        func song(_ id: String, _ title: String, _ artist: String, genre: String = "Jazz", year: Int? = 1972) -> Song {
            Song(id: "apple_music-" + id, title: title, artist: artist, album: "", releaseYear: year, artwork: "",
                 emotionalTags: [genre], explanation: "", relevanceScore: 90, provider: .appleMusic,
                 appleMusicID: id, previewURL: nil)
        }
        func row(_ id: String, _ title: String, _ artist: String, genre: String = "Jazz", query: Int = 0, rank: Int = 0) -> CatalogCandidate {
            CatalogCandidate(id: id, title: title, artist: artist, album: "", year: 1972, genres: [genre],
                             queryIndex: query, resultIndex: rank)
        }
        let fallback = TaxonomyFallback.interpret(prompt: "jazz", language: .en, taste: .empty)

        // Other editions and credits are the same work.
        let work = Song.workKey(artist: "M83", title: "Midnight City")
        for (artist, title) in [("M83", "Midnight City (Live)"), ("M83", "Midnight City - 2011 Remaster"),
                                ("M83, Guest", "Midnight City (feat. Guest) [Radio Edit]"),
                                ("M83 feat. Guest", "Midnight City (Single Version)"), ("m83", "MIDNIGHT CITY")] {
            precondition(Song.workKey(artist: artist, title: title) == work, title)
        }
        precondition(Song.workKey(artist: "M83", title: "Midnight") != work)
        precondition(Song.workKey(artist: "Kavinsky", title: "Midnight City") != work)
        precondition(Song.workKey(artist: "Simon & Garfunkel", title: "America") != Song.workKey(artist: "Simon", title: "America"))

        // Exclusion of what the chat already proposed, other editions included.
        var memory = ConversationMemory.blank()
        memory.note(request: "calm jazz for the evening", refinement: nil, continues: false)
        var first = song("1", "Peace Piece", "Bill Evans")
        first.alternateVersions = [song("1b", "Peace Piece (Live)", "Bill Evans")]
        memory.record([first, song("2", "Blue in Green", "Miles Davis")])
        precondition(memory.ledger.count == 3 && memory.turnCount == 1)
        let catalog = [row("1", "Peace Piece", "Bill Evans", rank: 0), row("9", "Peace Piece (Remastered 2018)", "Bill Evans", rank: 1),
                       row("3", "Waltz for Debby", "Bill Evans", rank: 2), row("2", "Blue in Green", "Miles Davis", query: 1, rank: 0),
                       row("8", "Blue In Green (feat. John Coltrane)", "Miles Davis, John Coltrane", query: 1, rank: 1),
                       row("4", "So What", "Miles Davis", query: 1, rank: 2)]
        let (kept, removed) = NativeDiscoveryEngine.fresh(catalog, excluding: memory.index)
        precondition(kept.map(\.id) == ["3", "4"] && removed.count == 4)
        precondition(kept.map(\.resultIndex) == [0, 0], "unheard rows move up")
        precondition(NativeDiscoveryEngine.fresh(catalog, excluding: ProposalIndex()).kept.count == 6)
        let again = try await NativeDiscoveryEngine().select(kept, prompt: "jazz", intent: fallback, taste: .empty, useIntelligence: false)
        precondition(Set(again.map(\.id)).isDisjoint(with: memory.index.ids) && again.count == 2)
        precondition(again.allSatisfy { !memory.index.contains($0) })

        // Explicit wish to hear proposed songs again, and refinements.
        for text in ["Play those again", "Fammi riascoltare quelle di prima", "le stesse canzoni, per favore", "di nuovo quel brano"] {
            precondition(ChatRefinement.asksForRepeats(text), text)
        }
        for text in ["Not those again", "non di nuovo le stesse", "Same but in Italian", "ancora più lento", "Something new"] {
            precondition(!ChatRefinement.asksForRepeats(text), text)
        }
        for text in ["Slower", "più lento", "same but in Italian", "not this, more acoustic", "in italiano", "Ma più acustico",
                     "meno elettronica", "another one", "qualcosa di diverso"] {
            precondition(ChatRefinement.isFollowUp(text), text)
        }
        for text in ["Techno ad alta energia per la corsa", "A summer evening I still remember", "Jazz al pianoforte"] {
            precondition(!ChatRefinement.isFollowUp(text), text)
        }
        precondition(ChatRefinement.compose(previous: "Calm jazz for the evening.", current: "slower") == "Calm jazz for the evening. slower")
        precondition(ChatRefinement.compose(previous: String(repeating: "a ", count: 400), current: "slower").count <= ChatMemoryLimits.request)

        // Feedback steers the next turn: verdicts live in the chat and are rebuilt from it.
        var search = SearchRecord(id: "s1", prompt: "calm jazz", timestamp: Date(),
                                  emotionalProfile: EmotionalProfile(themes: [], mood: "calm", energy: "Low", intimacy: "", catharsis: "", emotionalTension: ""),
                                  songs: [first, song("2", "Blue in Green", "Miles Davis"), song("5", "Naima", "John Coltrane"),
                                          song("6", "Giant Steps", "John Coltrane")],
                                  adjacentInterpretations: [], narrativeReply: "")
        search.feedback = ["apple_music-1": .fits, "apple_music-5": .doesNotFit, "apple_music-6": .doesNotFit, "apple_music-2": .doesNotFit]
        var judged = ConversationMemory.blank().reconciled(with: [search])
        precondition(judged.liked.count == 2, "both editions of the approved work")
        precondition(judged.steering.liked == ["bill evans"] && judged.steering.avoided == ["john coltrane"]
                     && judged.steering.doubted == ["miles davis"])
        let next = [row("3", "Waltz for Debby", "Bill Evans", rank: 6), row("4", "So What", "Miles Davis", rank: 0),
                    row("7", "Alabama", "John Coltrane", rank: 0), row("10", "Round Midnight", "Thelonious Monk", rank: 3)]
        let steered = CandidateRanker.shortlist(next, prompt: "jazz", intent: fallback, taste: .empty, steering: judged.steering)
        let neutral = CandidateRanker.shortlist(next, prompt: "jazz", intent: fallback, taste: .empty)
        precondition(neutral.contains { $0.artist == "John Coltrane" })
        precondition(!steered.contains { $0.artist == "John Coltrane" }, "repeatedly rejected artist is left out")
        func score(_ list: [Song], _ artist: String) -> Int { list.first { $0.artist == artist }?.relevanceScore ?? 0 }
        precondition(score(steered, "Bill Evans") == score(neutral, "Bill Evans") + 8)
        precondition(score(steered, "Miles Davis") == score(neutral, "Miles Davis") - 12)
        let named = CandidateRanker.shortlist(next, prompt: "jazz by John Coltrane", intent: fallback, taste: .empty, steering: judged.steering)
        precondition(named.contains { $0.artist == "John Coltrane" }, "the current message wins over earlier verdicts")
        search.feedback = ["apple_music-1": .fits]
        judged = judged.reconciled(with: [search])
        precondition(judged.rejected.isEmpty && judged.steering.avoided.isEmpty, "cleared answers are forgotten")
        precondition(judged.promptContext(includeSummary: true).contains("Judged a good fit: bill evans – peace piece"))

        // Listening is a weak signal for the chat, below explicit answers, and never bars an artist.
        var heard = SearchRecord(id: "h1", prompt: "calm jazz", timestamp: Date(), emotionalProfile: search.emotionalProfile,
                                 songs: [first, song("2", "Blue in Green", "Miles Davis"), song("4", "So What", "Miles Davis"),
                                         song("5", "Naima", "John Coltrane"), song("6", "Giant Steps", "John Coltrane"),
                                         song("10", "Round Midnight", "Thelonious Monk"), song("11", "Ruby, My Dear", "Thelonious Monk")],
                                 adjacentInterpretations: [], narrativeReply: "")
        heard.listening = ["apple_music-10": .listened, "apple_music-11": .skipped, "apple_music-2": .skipped, "apple_music-4": .skipped,
                           "apple_music-5": .skipped]
        var listening = ConversationMemory.blank().reconciled(with: [heard]).steering
        precondition(listening.heard == ["thelonious monk"], "a listen wins over a skip of the same artist")
        precondition(listening.skipped == ["miles davis"], "two skips lean away, one says nothing")
        precondition(listening.avoided.isEmpty && listening.doubted.isEmpty && listening.liked.isEmpty, "skips alone never bar an artist")
        let leaning = CandidateRanker.shortlist(next, prompt: "jazz", intent: fallback, taste: .empty, steering: listening)
        precondition(score(leaning, "Thelonious Monk") == score(neutral, "Thelonious Monk") + 3)
        precondition(score(leaning, "Miles Davis") == score(neutral, "Miles Davis") - 4, "a skipped artist is lowered, still proposed")
        var many = heard
        many.listening = Dictionary(uniqueKeysWithValues: heard.songs.map { ($0.id, ListeningSignal.skipped) })
        precondition(ConversationMemory.blank().reconciled(with: [many]).steering.avoided.isEmpty)
        heard.feedback = ["apple_music-10": .doesNotFit, "apple_music-2": .fits]
        listening = ConversationMemory.blank().reconciled(with: [heard]).steering
        precondition(listening.heard.isEmpty && listening.skipped.isEmpty, "an answer about the artist replaces what listening suggested")
        precondition(listening.doubted == ["thelonious monk"] && listening.liked == ["miles davis"])
        let hints = ConversationMemory.compactionInput(memory: .blank(), searches: [heard])
        precondition(hints.contains("Verdict: Miles Davis fit.") && hints.contains("Verdict: Thelonious Monk did not fit."))
        precondition(hints.contains("Weak hint: skipped John Coltrane early.") && !hints.contains("listened through"), hints)
        heard.feedback = nil
        precondition(ConversationMemory.compactionInput(memory: .blank(), searches: [heard]).contains("Weak hint: listened through Thelonious Monk."))
        precondition(ListeningSignal.merged(["a": .skipped, "b": .listened], ["a": .listened, "b": .skipped, "c": .skipped])
                     == ["a": .listened, "b": .listened, "c": .skipped])
        let olderRow = try JSONDecoder().decode(ProposedTrack.self, from: Data(#"{"i":"1","k":"a|b","t":0}"#.utf8))
        precondition(olderRow.heard == nil, "rows saved before still decode")

        // Everything stays bounded however long the chat gets.
        var long = ConversationMemory.blank()
        for turn in 0..<60 {
            long.note(request: "Turn \(turn) " + String(repeating: "very long request ", count: 40),
                      refinement: "wish \(turn) " + String(repeating: "x", count: 300), continues: true)
            var batch = (0..<8).map { song("\(turn)-\($0)", "Title \(turn) \($0)", "Artist \(turn % 7)") }
            batch[0].alternateVersions = [song("\(turn)-alt", "Title \(turn) 0 (Live)", "Artist \(turn % 7)")]
            long.record(batch, feedback: turn < 3 ? ["apple_music-\(turn)-1": .fits] : [:])
        }
        long = long.bounded()
        precondition(long.threadSummary.count <= ChatMemoryLimits.summary && !long.threadSummary.isEmpty)
        precondition(long.recentRequests!.count == ChatMemoryLimits.requests
                     && long.recentRequests!.allSatisfy { $0.count <= ChatMemoryLimits.request })
        precondition(long.constraints!.count == ChatMemoryLimits.constraints
                     && long.constraints!.allSatisfy { $0.count <= ChatMemoryLimits.constraint })
        precondition(long.ledger.count == ChatMemoryLimits.ledger && long.turnCount == 60)
        precondition(long.liked.count == 3, "judged rows outlive unjudged ones")
        precondition(long.ledger.contains { $0.id == "apple_music-59-7" })
        let size = try JSONEncoder().encode(long).count
        precondition(size < 24_000, "memory payload \(size) bytes")
        precondition(long.promptContext(includeSummary: true).count < 1_400)
        precondition(ConversationMemory.compactionInput(memory: long, searches: Array(repeating: search, count: 30)).count < 2_600)
        long.note(request: "a new subject", refinement: nil, continues: false)
        precondition(long.constraints == nil, "a new subject drops the old wishes")

        // Data saved before these fields existed still decodes, and gains a memory.
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let saved = """
        {"id":"c1","title":"Late-night city walks","updatedAt":"2026-11-02T21:40:00Z",
         "conversationMemory":{"threadSummary":"Current request: night walk. Mood: reflective.",
           "standardAxes":{"moodLabel":"reflective","energy":"medium","intimacy":4,"catharsis":"medium","emotionalTension":"medium","dominantThemes":["neon"]}},
         "searches":[{"listeningMode":"Mood or memory","hadPhoto":false,"usedIntelligence":true,"id":"s1","prompt":"Music for walking alone at night",
           "timestamp":"2026-11-02T21:40:00Z",
           "emotionalProfile":{"themes":["neon"],"mood":"reflective","energy":"Medium","intimacy":"4/5","catharsis":"Medium","emotionalTension":"Medium"},
           "songs":[{"id":"apple_music-11","title":"Midnight City","artist":"M83","album":"Hurry Up","releaseYear":2011,"artwork":"","emotionalTags":["Electronic"],
             "explanation":"","relevanceScore":120,"provider":"apple_music","appleMusicId":"11",
             "alternateVersions":[{"id":"apple_music-12","title":"Midnight City (Live)","artist":"M83","album":"Live","artwork":"","emotionalTags":[],"explanation":"","relevanceScore":90}]}],
           "adjacentInterpretations":["More intimate"],"narrativeReply":"A steady beat."}]}
        """
        let thread = try decoder.decode(ConversationThread.self, from: Data(saved.utf8))
        precondition(thread.searches[0].feedback == nil && thread.searches[0].ordering == nil
                     && thread.conversationMemory?.proposed == nil && thread.conversationMemory?.turns == nil)
        let rebuilt = thread.conversationMemory!.reconciled(with: thread.searches)
        precondition(rebuilt.ledger.map(\.id) == ["apple_music-11", "apple_music-12"] && rebuilt.turnCount == 1)
        precondition(rebuilt.index.contains(id: "apple_music-99", artist: "M83", title: "Midnight City - Remastered"))
        precondition(rebuilt.lastRequest == "Music for walking alone at night")
        precondition(rebuilt.threadSummary == "Current request: night walk. Mood: reflective.")
        var upgraded = thread
        upgraded.conversationMemory = rebuilt
        upgraded.searches[0].feedback = ["apple_music-11": .fits]
        upgraded.searches[0].ordering = .intelligence
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let round = try decoder.decode(ConversationThread.self, from: try encoder.encode(upgraded))
        precondition(round == upgraded)
        let oldTaste = try decoder.decode(UserTasteProfile.self, from: Data("""
        {"globalSummary":"Jazz","userStandardAxes":{"moodLabel":"","energy":"medium","intimacy":3,"catharsis":"medium","emotionalTension":"medium","dominantThemes":[]},
         "genreAffinityTags":["jazz"],"preferredLanguages":[]}
        """.utf8))
        precondition(oldTaste.memory == nil && oldTaste.leaning(artist: "Bill Evans", genres: ["Jazz"]) == 0)
        let oldSettings = try decoder.decode(UserSettingsRecord.self, from: Data("""
        {"id":"local-settings","allow_anonymized_improvement_data":true,"sync_favorites_echoes_playlist":false,"theme":"dark"}
        """.utf8))
        precondition(oldSettings.useAppleMusicHistory == nil && oldSettings.theme == "dark")

        // User memory: bounded weights, decay, undo, sources, merge.
        let day = 86_400.0
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var user = UserMemory()
        let evans = song("1", "Peace Piece", "Bill Evans, Jim Hall")
        for _ in 0..<10 { user.noteVerdict(from: nil, to: .fits, song: evans, mood: "calm", now: now) }
        precondition(user.weight(.artist, "bill evans", now: now) == UserMemory.Limits.weight, "capped")
        precondition(user.weight(.genre, "Jazz", now: now) == UserMemory.Limits.weight && user.weight(.era, "1970s", now: now) == 5)
        let later = now.addingTimeInterval(120 * day)
        precondition(abs(user.weight(.artist, "Bill Evans", now: later) - 3) < 0.001, "half after one half-life")
        var undo = UserMemory()
        undo.noteVerdict(from: nil, to: .doesNotFit, song: evans, mood: "calm", now: now)
        precondition(undo.weight(.artist, "Bill Evans", now: now) == -2 && undo.avoidedArtists(now: now) == ["Bill Evans"])
        undo.noteVerdict(from: .doesNotFit, to: nil, song: evans, mood: "calm", now: now)
        precondition(undo.entries.isEmpty, "a cleared answer leaves nothing behind")
        undo.noteVerdict(from: nil, to: .fits, song: evans, mood: "calm", now: now)
        undo.noteVerdict(from: .fits, to: .doesNotFit, song: evans, mood: "calm", now: now)
        precondition(undo.weight(.artist, "Bill Evans", now: now) == -2)
        var crowded = UserMemory()
        for index in 0..<400 {
            crowded.noteKept(song("p\(index)", "T", "Artist \(index)", genre: "Genre \(index)", year: 1900 + index % 120), added: true, now: now)
        }
        crowded.noteRequest(kind: "Mood or memory", genres: ["jazz"], eras: ["1970s"], languages: ["Italian"], now: now)
        for kind in UserMemory.Entry.Kind.allCases {
            precondition(crowded.entries.filter { $0.kind == kind }.count <= UserMemory.Limits.entries(kind), kind.rawValue)
        }
        let crowdedSize = try JSONEncoder().encode(crowded).count
        precondition(crowdedSize < 30_000, "user memory payload \(crowdedSize) bytes")
        precondition(crowded.promptSummary(now: now).count <= 320 && crowded.fallbackSummary(now: now).count <= UserMemory.Limits.summary)
        crowded.compact(now: now.addingTimeInterval(3_000 * day))
        precondition(crowded.entries.isEmpty, "old signals fade away")

        let samples = (0..<300).map { ListeningSample(artist: "Lib \($0 % 40)", genres: ["Music", $0 % 2 == 0 ? "Soul" : "Folk"], year: 1960 + $0 % 50, plays: $0 % 40 == 0 ? 80 : 1) }
        user.foldLibrary(samples, now: now)
        user.foldHistory([ListeningSample(artist: "Radio Artist", genres: ["House"], year: 2024)], now: now)
        let library = user.entries.filter { $0.source == .library }
        precondition(library.filter { $0.kind == .artist }.count == 20 && library.filter { $0.kind == .genre }.count == 2
                     && library.filter { $0.kind == .era }.count == 5)
        precondition(library.allSatisfy { $0.weight <= 3 && $0.weight >= 0.3 } && !library.contains { $0.name == "Music" })
        precondition(library.first { $0.kind == .artist }?.name == "Lib 0" && user.librarySongCount == 300)
        precondition(user.weight(.artist, "Radio Artist", now: now) == 2 && user.historyImportedAt == now)
        user.remove(source: .appleMusic)
        precondition(user.weight(.artist, "Radio Artist", now: now) == 0 && user.historyImportedAt == nil
                     && !user.entries.contains { $0.source == .appleMusic }, "turning the history off removes what it imported")
        user.foldLibrary([], now: now)
        precondition(!user.entries.contains { $0.source == .library })

        var phone = UserMemory(), mac = UserMemory()
        phone.noteKept(evans, added: true, now: now)
        mac.noteKept(evans, added: true, now: now.addingTimeInterval(60))
        mac.noteKept(evans, added: true, now: now.addingTimeInterval(90))
        mac.noteVerdict(from: nil, to: .fits, song: song("7", "Alabama", "John Coltrane"), mood: "", now: now)
        phone.summary = "old"; phone.summaryUpdatedAt = now
        mac.summary = "new"; mac.summaryUpdatedAt = now.addingTimeInterval(10)
        let merged = phone.merged(with: mac, now: now.addingTimeInterval(100))
        precondition(merged.entries.filter { $0.kind == .artist && $0.source == .kept }.count == 1, "one entry per signal")
        precondition(merged.entries.first { $0.kind == .artist && $0.source == .kept }!.weight > 2.9, "newer entry wins")
        precondition(merged.weight(.artist, "John Coltrane", now: now) > 0 && merged.summary == "new")
        precondition(Set(merged.entries.map(\.id)) == Set(mac.merged(with: phone, now: now.addingTimeInterval(100)).entries.map(\.id)))
        var wiped = merged
        wiped.clear(now: now.addingTimeInterval(200))
        let afterClear = wiped.merged(with: mac, now: now.addingTimeInterval(300))
        precondition(afterClear.entries.isEmpty && afterClear.summary == nil, "a clear is not undone by another device")
        var fresh = afterClear
        fresh.noteKept(evans, added: true, now: now.addingTimeInterval(400))
        precondition(fresh.merged(with: mac, now: now.addingTimeInterval(500)).entries.count == fresh.entries.count)
        let tolerant = try decoder.decode(UserMemory.self, from: Data("""
        {"entries":[{"k":"artist","s":"feedback","n":"Nina Simone","w":2,"d":"2026-12-01T10:00:00Z"},
                    {"k":"instrument","s":"future","n":"Oud","w":1,"d":"2026-12-01T10:00:00Z"}],"summary":"Soul."}
        """.utf8))
        precondition(tolerant.entries.map(\.name) == ["Nina Simone"] && tolerant.summary == "Soul.")
        let userRound = try decoder.decode(UserMemory.self, from: try encoder.encode(merged))
        precondition(userRound.entries.count == merged.entries.count && userRound.summary == merged.summary)

        // The shared memory nudges ranking within a small, fixed range and feeds a compact prompt summary.
        var taste = UserTasteProfile.empty
        var learned = UserMemory()
        let stamp = Date()
        for _ in 0..<5 { learned.noteVerdict(from: nil, to: .fits, song: evans, mood: "calm", now: stamp) }
        for _ in 0..<5 { learned.noteVerdict(from: nil, to: .doesNotFit, song: song("m", "Loud", "Metal Band", genre: "Metal"), mood: "", now: stamp) }
        taste.memory = learned
        precondition(taste.leaning(artist: "Bill Evans", genres: ["Jazz"], now: stamp) == 6)
        precondition(taste.leaning(artist: "Metal Band", genres: ["Metal"], now: stamp) == -6)
        precondition(taste.leaning(artist: "Unknown", genres: ["Pop"], now: stamp) == 0)
        let personal = taste.personalised(favorites: [], history: [], now: stamp)
        precondition(personal.genreAffinityTags == ["Jazz"] && personal.globalSummary.contains("Usually enjoys: Jazz")
                     && personal.globalSummary.contains("Rarely fits: Metal"))

        // Surprise Me: a different coherent direction each time, away from rejected and familiar artists.
        var steering = FeedbackSteering()
        steering.avoided = ["metal band"]
        steering.familiar = ["bill evans"]
        var paths = Set<Int>(), recentPaths: [Int] = []
        for seed in 0..<12 {
            let surprise = NativeDiscoveryEngine.luckyPrompt(taste: taste, variation: UInt64(seed), steering: steering, recentPaths: recentPaths)
            precondition(!recentPaths.suffix(8).contains(surprise.path), "no direction repeats within eight surprises")
            precondition(surprise.prompt.contains(NativeDiscoveryEngine.surprisePaths[surprise.path].direction))
            precondition(surprise.prompt.contains("Do not choose: metal band, bill evans") && surprise.prompt.contains("Jazz"))
            precondition(!NativeDiscoveryEngine.asksForTopic(surprise.prompt), "never mistaken for a lyric request")
            precondition(CandidateRanker.exclusiveArtist(surprise.prompt) == nil)
            paths.insert(surprise.path)
            recentPaths.append(surprise.path)
        }
        precondition(paths.count >= 9, "at least nine different directions in twelve surprises")
        steering.familiar = ["bill evans", "chet baker"]
        let known = (0..<400).map { NativeDiscoveryEngine.luckyPrompt(taste: taste, variation: UInt64($0), steering: steering) }
        precondition(known.contains { $0.prompt.contains("Ahmad Jamal") } && !known.contains { $0.prompt.contains("include Chet Baker")
            || $0.prompt.contains(", Chet Baker") }, "a direction never suggests artists the listener already knows")
        let one = NativeDiscoveryEngine.luckyPrompt(taste: taste, variation: 7), two = NativeDiscoveryEngine.luckyPrompt(taste: taste, variation: 7)
        precondition(one.prompt == two.prompt && one.path == two.path, "a variation is reproducible")
        precondition(NativeDiscoveryEngine.luckyPrompt(taste: .empty, variation: 3).prompt.contains("Direction for this time"))
        let old = Date().addingTimeInterval(-40 * day)
        var stale = thread
        stale.searches[0] = SearchRecord(id: "old", prompt: "x", timestamp: old, emotionalProfile: search.emotionalProfile,
                                         songs: [song("77", "Old", "Old Artist")], adjacentInterpretations: [], narrativeReply: "")
        let recent = ProposalIndex.recent(in: [stale, ConversationThread(id: "c2", title: "", updatedAt: Date(), searches: [search], conversationMemory: nil)],
                                          since: Date().addingTimeInterval(-30 * day))
        precondition(recent.contains(first) && recent.contains(id: "x", artist: "Bill Evans", title: "Peace Piece (Live)")
                     && !recent.contains(song("77", "Old", "Old Artist")) && recent.artists.first == "bill evans")

        // "Play those again" returns the list it points at; a named artist or song is a normal request.
        for (text, target) in [("Play those again", ChatRefinement.Replay.previous), ("Fammi riascoltare quelle di prima", .previous),
                               ("le stesse canzoni, per favore", .previous), ("again", .previous), ("Di nuovo", .previous),
                               ("Play the ones I liked again", .liked), ("Rimetti quelle che mi sono piaciute", .liked),
                               ("riproponi i brani adatti", .liked), ("Fammi riascoltare le prime", .first),
                               ("the first ones again", .first)] {
            precondition(ChatRefinement.replayTarget(text) == target, text)
        }
        for text in ["Fammi riascoltare Bill Evans", "di nuovo quel brano", "Play Blue in Green again", "Not those again",
                     "Slower", "Something new", "Play Beatles songs again"] {
            precondition(ChatRefinement.replayTarget(text) == nil, text)
        }
        var chatted = ConversationMemory.blank()
        chatted.note(request: "calm jazz", refinement: nil, continues: false)
        chatted.record([first, song("2", "Blue in Green", "Miles Davis")])
        chatted.note(request: "calm jazz, slower", refinement: "slower", continues: true)
        chatted.record([song("5", "Naima", "John Coltrane"), song("6", "Lonnie's Lament", "John Coltrane")],
                       feedback: ["apple_music-5": .fits])
        precondition(chatted.replayTracks(.previous).map(\.id) == ["apple_music-5", "apple_music-6"])
        precondition(chatted.replayTracks(.first).map(\.id) == ["apple_music-1", "apple_music-2"], "one row per work, not its other editions")
        precondition(chatted.replayTracks(.liked).map(\.id) == ["apple_music-5"])
        // A list shown again has no answers of its own and must not erase the ones already given.
        var shownTwice = search
        shownTwice.feedback = ["apple_music-1": .fits, "apple_music-5": .doesNotFit]
        let again2 = SearchRecord(id: "s2", prompt: "play those again", timestamp: Date(), emotionalProfile: search.emotionalProfile,
                                  songs: search.songs, adjacentInterpretations: [], narrativeReply: "")
        let kept2 = ConversationMemory.blank().reconciled(with: [shownTwice, again2])
        precondition(kept2.liked.map(\.id).contains("apple_music-1") && kept2.rejected.map(\.id) == ["apple_music-5"])
        precondition(kept2.replayTracks(.previous).count == 4, "a replay adds no new rows, so the latest list stays the same")

        // Asking about an earlier list without "again", in the six languages.
        for (text, target) in [("which were the first ones?", ChatRefinement.Replay.first), ("What were the first songs you gave me?", .first),
                               ("go back to the first list", .first), ("show me what we started with", .first),
                               ("quali erano i primi?", .first), ("Quali erano le prime?", .first), ("torniamo a quelle dell'inizio", .first),
                               ("fammi rivedere i primi brani", .first), ("le prime che mi hai proposto", .first),
                               ("¿cuáles eran las primeras?", .first), ("vuelve a las del principio", .first),
                               ("quelles étaient les premières ?", .first), ("remets-moi celles du début", .first),
                               ("Welche waren die ersten?", .first), ("zeig mir nochmal die vom Anfang", .first),
                               ("quais eram as primeiras?", .first), ("volta às do início", .first),
                               ("which were the last ones?", .previous), ("the previous list", .previous), ("the ones from before", .previous),
                               ("quali erano le ultime?", .previous), ("quelle di prima", .previous), ("rimetti le precedenti", .previous),
                               ("¿cuáles eran las anteriores?", .previous), ("otra vez las de antes", .previous),
                               ("les précédentes", .previous), ("encore une fois celles d'avant", .previous),
                               ("die von vorhin nochmal", .previous), ("welche waren die letzten?", .previous),
                               ("as anteriores de novo", .previous), ("mais uma vez as mesmas", .previous),
                               ("which ones did I like?", .liked), ("quali mi erano piaciute?", .liked), ("las que me gustaron", .liked),
                               ("celles que j'ai aimées", .liked), ("die, die mir gefallen haben", .liked), ("as que gostei", .liked)] {
            precondition(ChatRefinement.replayTarget(text) == target, text)
        }
        // A request of its own, however close its words are.
        for text in ["first love songs", "le prime luci dell'alba", "primo ballo al matrimonio", "the last dance of the night", "music from before the war",
                     "quali erano i primi dischi dei Genesis?", "which were the first Beatles songs?", "prima era più lento", "the first one",
                     "L'ultimo bacio", "Di Nuovo", "the same but slower", "le stesse ma più lente", "ancora", "more like the first ones",
                     "not the first ones", "canzoni di prima mattina", "die ersten Sonnenstrahlen", "premier amour", "las primeras lluvias",
                     "First Aid Kit", "the last songs", "ultimi brani", "earlier music", "le ultime canzoni",
                     "the latest songs", "die letzten Lieder", "premières chansons"] {
            precondition(ChatRefinement.replayTarget(text) == nil, text)
        }

        // A long chat: 25 turns of 10 songs, more than the ledger holds. The first and the latest
        // list are the ones the chat showed, and rows that fell out do not come back as new.
        var turns: [SearchRecord] = []
        var longMemory = ConversationMemory.blank()
        for turn in 1...25 {
            let songs = (0..<10).map { song("\(turn * 100 + $0)", "Title \(turn)-\($0)", "Artist \(turn)") }
            turns.append(SearchRecord(id: "t\(turn)", prompt: "request \(turn)", timestamp: Date(), emotionalProfile: search.emotionalProfile,
                                      songs: songs, adjacentInterpretations: [], narrativeReply: ""))
            longMemory.note(request: "request \(turn)", refinement: nil, continues: false)
            longMemory = longMemory.reconciled(with: turns)
        }
        precondition(longMemory.ledger.count == ChatMemoryLimits.ledger && longMemory.turnCount == 25)
        precondition(longMemory.ledger.allSatisfy { $0.id == "apple_music-\($0.turn * 100 + (Int($0.id.suffix(1)) ?? 0))" },
                     "every row carries the turn that showed it")
        precondition(!longMemory.ledger.contains { $0.turn < 6 }, "the oldest rows fell out and stay out")
        precondition(longMemory.replayTracks(.previous, history: turns).map(\.id) == (0..<10).map { "apple_music-\(2500 + $0)" })
        precondition(longMemory.replayTracks(.first, history: turns).map(\.id) == (0..<10).map { "apple_music-\(100 + $0)" })
        precondition(longMemory.replayTracks(.previous).map(\.id) == (0..<10).map { "apple_music-\(2500 + $0)" }, "the ledger alone agrees on the latest")
        // The latest list shown again is a turn too: "the previous ones" after it is still a list of ten.
        turns.append(SearchRecord(id: "t26", prompt: "the first ones again", timestamp: Date(), emotionalProfile: search.emotionalProfile,
                                  songs: turns[0].songs, adjacentInterpretations: [], narrativeReply: ""))
        longMemory = longMemory.reconciled(with: turns)
        precondition(longMemory.replayTracks(.first, history: turns).count == 10 && longMemory.replayTracks(.previous, history: turns).count == 10)

        // With a reference, a sung language counts only when the person's words name it.
        for (language, words) in [("Italian", "Qualcosa di simile a Dreams ma in italiano"), ("italiano", "something like Dreams, but Italian"),
                                  ("French", "wie Dreams, aber auf Französisch"), ("Spanish", "parecido a Dreams pero en español"),
                                  ("it", "comme Dreams mais en italien")] {
            precondition(NativeDiscoveryEngine.names(language: language, in: words), words)
        }
        for (language, words) in [("Italian", "Qualcosa di simile a Dreams dei Fleetwood Mac ma più lento"), ("English", "Something like Dreams but slower"),
                                  ("Italian", "Musica come Teardrop dei Massive Attack"), ("Spanish", "algo parecido a Dreams de Fleetwood Mac")] {
            precondition(!NativeDiscoveryEngine.names(language: language, in: words), words)
        }

        // What the friend may say with the songs: the sentences that were wrong are refused.
        for (text, kind, code) in [("Hai sentito qualcosa di dolce e tranquillo per te oggi.", FriendVoice.Kind.surprise, "it"),
                                   ("Ho scelto musica calma, giusta per quello che hai detto.", .surprise, "it"),
                                   ("Picked the right stuff: slow, warm songs for the evening.", .words, "en"),
                                   ("Ho scelto musica jazz e ambient per la sensazione di calma che cerchi.", .words, "it"),
                                   ("Ho messo musica jazz, calma e energia media per la tua cena.", .refinement, "it"),
                                   ("These are perfect for a rainy Sunday at home.", .words, "en"),
                                   ("Slow songs for the picture you said you liked so much.", .photo, "en"),
                                   ("Do you want something slower for tonight, maybe?", .words, "en"),
                                   ("Three slow songs and 2 fast ones for the road ahead.", .words, "en"),
                                   ("Slow and warm music for a quiet evening at home with friends.", .words, "it")] {
            precondition(!FriendVoice.acceptable(text, kind: kind, captioned: false, genres: ["jazz", "ambient"], code: code), text)
        }
        for (text, kind, code) in [("Musica che va piano, come la pioggia sui vetri. Lasciala andare senza guardare l’orologio.", FriendVoice.Kind.words, "it"),
                                   ("Oggi ti porto lontano dal solito, tra ritmi caldi e fiati che non hanno fretta.", .surprise, "it"),
                                   ("Same slow evening, with a little more light in it now.", .refinement, "en"),
                                   ("Light like that wants unhurried songs, the kind that sound like the end of a warm day.", .photo, "en"),
                                   ("Piano jazz that keeps you company without pulling you away from the page.", .words, "en")] {
            precondition(FriendVoice.acceptable(text, kind: kind, captioned: false, genres: ["jazz", "ambient"], code: code), text)
        }
        for kind in FriendVoice.Kind.allCases {
            for code in ["en", "it", "es", "fr", "de", "pt"] {
                precondition(FriendVoice.acceptable(FriendVoice.plain(kind, code: code), kind: kind, captioned: false, code: code), "\(kind) \(code)")
            }
        }

        // The catalogue confirms artists: credits, spellings, composers and invented names.
        precondition(CandidateRanker.sameArtist("The Clash", "Clash") && CandidateRanker.sameArtist("Belle & Sebastian", "Belle and Sebastian"))
        precondition(CandidateRanker.sameArtist("Diplo & SIDEPIECE", "Diplo") && CandidateRanker.sameArtist("Stan Getz, João Gilberto", "Joao Gilberto"))
        precondition(CandidateRanker.sameArtist("El Gran Combo de Puerto Rico", "El Gran Combo"))
        precondition(!CandidateRanker.sameArtist("Blurred Vision", "Blur") && !CandidateRanker.sameArtist("Simon & Garfunkel", "Paul Simon")
                     && !CandidateRanker.sameArtist("Various", ""))
        var found: [CatalogCandidate] = (0..<8).map { row("e\($0)", "Tune \($0)", $0 < 6 ? "Bill Evans" : "Bill Evans Trio", rank: $0) }
        found += (0..<12).map { row("i\($0)", "Lucia \($0)", "Somebody \($0)", query: 1, rank: $0) }
        found += (0..<6).map { row("m\($0)", "Modal \($0)", $0 % 2 == 0 ? "Miles Davis" : "Miles Davis & John Coltrane", query: 2, rank: $0) }
        var opera = (0..<6).map { row("o\($0)", "Aria \($0)", "Some Orchestra \($0)", genre: "Classical", query: 3, rank: $0) }
        for index in opera.indices { opera[index].composer = "Giacomo Puccini" }
        found += opera
        let asked = ["Bill Evans", "Lucia Invented", "Miles Davis", "Giacomo Puccini"]
        let confirmed = CandidateRanker.established(asked, in: found)
        precondition(confirmed == ["Bill Evans", "Miles Davis", "Giacomo Puccini"], "\(confirmed)")
        var jazz = fallback
        jazz.catalogQueries = asked
        let strict = CandidateRanker.shortlist(found, prompt: "calm jazz", intent: jazz, taste: .empty, artists: confirmed)
        precondition(!strict.contains { $0.title.hasPrefix("Lucia") }, "a title that resembles an invented name is not a match")
        precondition(strict.contains { $0.title.hasPrefix("Aria") } && strict.contains { $0.artist == "Miles Davis & John Coltrane" })
        let loose = CandidateRanker.shortlist(found, prompt: "calm jazz", intent: jazz, taste: .empty)
        precondition(loose.contains { $0.title.hasPrefix("Lucia") }, "the keyword path is unchanged")

        // The list is built from the artists judged fitting: one each, then a second, never the others.
        let judgedPool = [song("a1", "A1", "Artist A"), song("a2", "A2", "Artist A"), song("a3", "A3", "Artist A"),
                          song("b1", "B1", "Artist B, Guest"), song("c1", "C1", "Artist C"), song("c2", "C2", "Artist C"),
                          song("d1", "D1", "Artist D")]
        let built = CandidateRanker.assemble(judgedPool, artists: ["Artist C", "Artist A", "Artist B"])
        precondition(built.map(\.title) == ["C1", "A1", "B1", "C2", "A2"], "\(built.map(\.title))")
        precondition(CandidateRanker.assemble(judgedPool, artists: []).isEmpty, "nothing judged fitting is nothing, not a filled list")
        precondition(built.count >= CandidateRanker.aim && CandidateRanker.assemble(judgedPool, artists: ["Artist D"]).count == 1)
        let joined = CandidateRanker.merged([song("a1", "A1", "Artist A"), song("a2", "A2", "Artist A")],
                                            [song("a3", "A3", "Artist A"), song("a9", "A1 (Live)", "Artist A"), song("d1", "D1", "Artist D")])
        precondition(joined.map(\.title) == ["A1", "A2", "D1"], "two per artist, one work once")
        precondition(CandidateRanker.merged((0..<12).map { song("x\($0)", "T\($0)", "Artist \($0)") }, []).count == CandidateRanker.most)
        let lister = NativeDiscoveryEngine()
        precondition(lister.normalizedQueries(["Earth, Soulful, Larry Young", "Earth, Wind & Fire", "Crosby, Stills, Nash & Young"], prompt: "funk")
                     == ["Earth", "Soulful", "Larry Young", "Earth, Wind & Fire", "Crosby, Stills, Nash & Young"])

        // Surprise Me from the person's memory and the catalogue: every name is confirmed before it is searched.
        let catalogue = ["bill evans": "Bill Evans", "nina simone": "Nina Simone", "ahmad jamal": "Ahmad Jamal", "red garland": "Red Garland",
                         "wynton kelly": "Wynton Kelly", "sonny clark": "Sonny Clark", "chet baker": "Chet Baker", "paul desmond": "Paul Desmond"]
        var lookups = 0
        lister.catalogOverride = { _, _, _ in [] }
        lister.artistLookupOverride = { name in
            lookups += 1
            return catalogue[CandidateRanker.artistKey(name)]
        }
        lister.relatedOverride = { name in name == "Bill Evans" ? ["Ahmad Jamal", "Red Garland", "Nina Simone", "Wynton Kelly", "Sonny Clark", "Metal Band"] : [] }
        let checked = try await lister.verifiedArtists(["Ahmad Jamal", "Invented Quartet", "ahmad jamal", "Chet Baker", "Paul Desmond"], limit: 2)
        precondition(checked == ["Ahmad Jamal", "Chet Baker"], "\(checked)")
        _ = try await lister.verifiedArtists(["Invented Quartet", "Ahmad Jamal"], limit: 3)
        precondition(lookups == 3, "each name is looked up once: \(lookups)")
        let link = try await lister.catalogArtist("https://example.com"), blank = try await lister.catalogArtist("")
        precondition(link == nil && blank == nil)
        var fan = UserTasteProfile.empty
        var fanMemory = UserMemory()
        for _ in 0..<3 { fanMemory.noteVerdict(from: nil, to: .fits, song: evans, mood: "calm", now: stamp) }
        fanMemory.noteVerdict(from: nil, to: .fits, song: song("n", "Sinnerman", "Nina Simone", genre: "Soul"), mood: "", now: stamp)
        fan.memory = fanMemory
        var away = FeedbackSteering()
        away.avoided = ["metal band"]
        away.familiar = ["red garland"]
        UserDefaults.standard.removeObject(forKey: "echoes.surprise.recentSeeds")
        var derived = 0
        for seed in 0..<24 {
            guard let lead = try await lister.surpriseLead(taste: fan, variation: UInt64(seed), steering: away) else { continue }
            derived += 1
            precondition(lead.origin == .neighbours(of: "Bill Evans"))
            precondition(Set(lead.examples) == ["Ahmad Jamal", "Wynton Kelly", "Sonny Clark"], "never shown, rejected or already enjoyed: \(lead.examples)")
            let prompt = NativeDiscoveryEngine.luckyPrompt(taste: fan, variation: UInt64(seed), steering: away, lead: lead)
            precondition(prompt.path == -1 && prompt.prompt.contains("next to Bill Evans") && prompt.examples == lead.examples)
            precondition(!NativeDiscoveryEngine.asksForTopic(prompt.prompt) && CandidateRanker.exclusiveArtist(prompt.prompt) == nil)
        }
        precondition(derived >= 12 && derived < 24, "mostly from the person's own listening, sometimes further away: \(derived)")
        let cold = try await lister.surpriseLead(taste: .empty, variation: 1, steering: FeedbackSteering())
        precondition(cold == nil, "cold start uses the fixed directions")
        // Cold-start directions lean towards the genres next to what the person enjoys.
        let near = (0..<400).filter { seed in
            let path = NativeDiscoveryEngine.luckyPrompt(taste: taste, variation: UInt64(seed)).path
            return NativeDiscoveryEngine.surpriseNeighbours[path].contains("jazz")
        }.count
        precondition(near > 240, "jazz listener: \(near) of 400 directions next to jazz")
        precondition(NativeDiscoveryEngine.surpriseNeighbours.count == NativeDiscoveryEngine.surprisePaths.count)
        lister.catalogLookupOverride = { ids in ids.reversed().filter { $0 != "gone" }.map { row($0, "Title " + $0, "Artist") } }
        let looked = try await lister.lookupCatalog(ids: ["3", "gone", "1"])
        precondition(looked.map(\.id) == ["3", "1"], "in the order asked, missing ones left out")

        // Typed failures and the keyword fallback, which claims no interpretation.
        precondition(DiscoveryFailure(CancellationError()) == nil && DiscoveryFailure(URLError(.cancelled)) == nil)
        precondition(DiscoveryFailure(URLError(.notConnectedToInternet)) == .offline)
        precondition(DiscoveryFailure(URLError(.timedOut)) == .catalogUnavailable)
        precondition(DiscoveryFailure(NativeDiscoveryError.nothingNew) == .nothingNew)
        precondition(DiscoveryFailure(NativeDiscoveryError.noCatalogResults) == .noResults)
        precondition(DiscoveryFailure(NativeDiscoveryError.musicAuthorizationDenied) == .musicNotAuthorised)
        precondition(DiscoveryFailure(NativeDiscoveryError.lyricsNeedIntelligence) == .lyricsNeedIntelligence)
        precondition(DiscoveryFailure(NativeDiscoveryError.intelligenceUnavailable("x")) == .modelFailed)
        let keyword = TaxonomyFallback.interpret(prompt: "jazz lento per dormire", language: .it, taste: .empty, code: "it")
        precondition(keyword.narrativeReply.isEmpty && keyword.adjacentInterpretations == ["Più intimo", "Più liberatorio"]
                     && keyword.energy == "low" && keyword.moodLabel == "Riflessivo")
        precondition(NativeDiscoveryEngine.replyLanguage(prompt: "Slower", language: .auto, previous: "Jazz lento al pianoforte per addormentarmi stasera") == "it")
        precondition(NativeDiscoveryEngine.replyLanguage(prompt: "", language: .fr) == "fr")
        var stages: [String] = []
        DiscoveryProgress.$current.withValue(DiscoveryProgress { event in
            switch event {
            case .stage(let stage): stages.append(stage.rawValue)
            case .reading(let reading): stages.append("read:" + reading.mood + ":" + String(reading.themes.count))
            case .understood(let kind): stages.append("kind:" + kind.rawValue)
            }
        }) {
            DiscoveryProgress.enter(.interpreting)
            DiscoveryProgress.enter(.interpreting)
            DiscoveryProgress.understood(.album)
            DiscoveryProgress.read(mood: "calm", themes: ["a", "b", "c", "d", "e"])
            DiscoveryProgress.enter(.searchingCatalog)
        }
        precondition(stages == ["interpreting", "kind:Album", "read:calm:4", "searchingCatalog"], "a stage is reported once, when entered")
        print("PASS — work keys, exclusion, repeats, replay, refinement, feedback steering, listening hints, bounds, saved data, user memory, artist confirmation, list building, surprise leads and paths, failures, stages")
    }
}
