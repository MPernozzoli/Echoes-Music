import Foundation

@main struct Checks {
    @MainActor static func main() async throws {
        let engine = NativeDiscoveryEngine()
        let secret = "Il mio diario personale parla di jazz"
        let fallback = TaxonomyFallback.interpret(prompt: secret, language: .it, taste: .empty)
        precondition(fallback.genres == ["jazz"] && !fallback.catalogQueries.contains(secret))
        precondition(engine.normalizedQueries([" Bill   Evans ", "bill evans", secret, "", "a@b"], prompt: secret) == ["Bill Evans"])
        precondition(CandidateRanker.requestedDecades("Anni '70, anni ottanta, 1990s") == [1970, 1980, 1990])
        precondition(CandidateRanker.requestedDecades("primi anni duemila") == [2000])
        precondition(CandidateRanker.requestedDecades("jazz") == [])
        precondition(CandidateRanker.requestedDecades("the '90s, seventies and noughties") == [1970, 1990, 2000])
        for (text, expected) in [("Only songs by Nina Simone", "Nina Simone"), ("Just The Beatles, please", "The Beatles"),
                                 ("Bill Evans only", "Bill Evans"), ("Only tracks by David Bowie", "David Bowie")] {
            let request = ListeningRequest.parse(text)
            precondition(request.mode == .artist && request.name == expected, text)
        }
        let album = ListeningRequest.parse("Play the album Kind of Blue by Miles Davis")
        precondition(album.mode == .album && album.name == "Kind of Blue" && album.artist == "Miles Davis")
        let exact = ListeningRequest.parse("Play the song Dreams by Fleetwood Mac")
        precondition(exact.mode == .song && exact.name == "Dreams" && exact.artist == "Fleetwood Mac")
        for (text, mode) in [("Songs like Dreams by Fleetwood Mac", ListeningMode.similar),
                             ("Similar in melody to Dreams by Fleetwood Mac", .melody),
                             ("The same voice as Dreams by Fleetwood Mac", .voice),
                             ("Similar lyrics to Dreams by Fleetwood Mac", .lyrics),
                             ("Qualcosa di simile a Dreams di Fleetwood Mac per la melodia", .melody),
                             ("Music that feels like summer", .mood),
                             ("Come il mare piatto, un sottofondo calmo", .mood),
                             ("Summer Memories", .mood), ("Music by the lake at sunset", .mood),
                             ("I remember sitting by the lake", .mood)] {
            let parsed = ListeningRequest.parse(text)
            precondition(parsed.mode == mode, text)
            if mode.comparison { precondition(parsed.name == "Dreams" && parsed.artist == "Fleetwood Mac", text) }
        }
        // Nobody chooses a kind of request: the words alone say it, in the languages the app speaks.
        for (text, mode, name, artist) in [
            ("Qualcosa di simile a Dreams dei Fleetwood Mac ma più lento", ListeningMode.similar, "Dreams", "Fleetwood Mac"),
            ("Algo parecido a Dreams de Fleetwood Mac pero más lento", .similar, "Dreams", "Fleetwood Mac"),
            ("Qualcosa che somigli a Dreams dei Fleetwood Mac", .similar, "Dreams", "Fleetwood Mac"),
            ("Quelque chose comme Dreams de Fleetwood Mac", .similar, "Dreams", "Fleetwood Mac"),
            ("Etwas Ähnliches wie Dreams von Fleetwood Mac", .similar, "Dreams", "Fleetwood Mac"),
            ("Algo parecido com Dreams dos Fleetwood Mac", .similar, "Dreams", "Fleetwood Mac"),
            ("A voice like Billie Holiday in Strange Fruit", .voice, "Strange Fruit", "Billie Holiday"),
            ("L’album Kind of Blue di Miles Davis", .album, "Kind of Blue", "Miles Davis"),
            ("La canzone Dreams dei Fleetwood Mac", .song, "Dreams", "Fleetwood Mac"),
            ("Qualcosa dei Radiohead", .artist, "Radiohead", "")
        ] {
            let parsed = ListeningRequest.parse(text)
            precondition(parsed.mode == mode && parsed.name == name && parsed.artist == artist,
                         "\(text) → \(parsed.mode.rawValue) · \(parsed.name) · \(parsed.artist)")
        }
        // A comparing word inside a title, or a description that only looks like a name, is not a comparison.
        for text in ["Smells Like Teen Spirit", "Come Together", "Like a Prayer", "Musica come quando piove",
                     "Something for a slow Sunday", "Qualcosa per una domenica lenta", "Artisti emergenti italiani"] {
            precondition(!ListeningRequest.parse(text).mode.comparison, text)
        }
        // What the model read is used only as far as the message itself bears it out.
        func read(_ kind: String, _ title: String, _ artist: String, axis: String = "overall", _ prompt: String) -> ListeningRequest {
            NativeDiscoveryEngine.checked(RequestReading(kind: kind, title: title, artist: artist, axis: axis),
                                          prompt: prompt, rules: ListeningRequest.parse(prompt))
        }
        precondition(read("album", "Kind of Blue", "", "Kind of Blue") == ListeningRequest(mode: .album, name: "Kind of Blue", artist: ""))
        precondition(read("artist", "", "Radiohead", "Radiohead").mode == .artist)
        // Music the message never named is not looked up.
        precondition(read("song", "Clair de Lune", "Debussy", "Something calm for the evening").mode == .mood)
        precondition(read("similar", "Dreams", "Fleetwood Mac", "Dreams by Fleetwood Mac").mode == .song)
        precondition(read("similar", "Smells Like Teen Spirit", "", "Smells Like Teen Spirit").mode == .song)
        let slower = read("similar", "Dreams", "Fleetwood Mac", "Qualcosa di simile a Dreams dei Fleetwood Mac ma più lento")
        precondition(slower.mode == .similar && slower.name == "Dreams" && slower.artist == "Fleetwood Mac")
        precondition(read("similar", "Strange Fruit", "Billie Holiday", axis: "voice", "A voice like Billie Holiday in Strange Fruit").mode == .voice)
        precondition(read("mood", "", "", "Qualcosa di simile a Dreams dei Fleetwood Mac").mode == .mood, "the model's reading of a description wins")
        precondition(read("song", "Un brano sull'amicizia in francese", "", "Un brano sull'amicizia in francese").mode == .mood)
        // The friend's voice: no exclamation marks, no emoji, in the person's language.
        precondition(FriendVoice.clean("Perfetto! Ecco qui 🎶 qualcosa di caldo!!") == "Perfetto. Ecco qui qualcosa di caldo.", FriendVoice.clean("Perfetto! Ecco qui 🎶 qualcosa di caldo!!"))
        precondition(FriendVoice.clean("¡Claro! Algo lento.") == "Claro. Algo lento.")
        for code in ["it", "en", "es", "fr", "de", "pt"] {
            for aside in FriendVoice.Aside.allCases {
                let line = FriendVoice.line(aside, code: code)
                precondition(!line.isEmpty && !line.contains("!"), line)
                for word in ["keyword", "metadata", "catalog", "parole chiave", "metadati", "interpret"] {
                    precondition(!line.lowercased().contains(word), "machinery in the friend's voice: \(line)")
                }
            }
        }
        // A name alone says nothing about the person's language: only the words around it do.
        precondition(NativeDiscoveryEngine.handoverLanguage(prompt: "L’album Kind of Blue di Miles Davis", names: ["Kind of Blue", "Miles Davis"], language: .auto) == "it")
        precondition(NativeDiscoveryEngine.handoverLanguage(prompt: "Play the album Kind of Blue by Miles Davis", names: ["Kind of Blue", "Miles Davis"], language: .auto) == "en")
        precondition(NativeDiscoveryEngine.handoverLanguage(prompt: "Radiohead", names: ["Radiohead"], language: .auto)
                     == (Locale.current.language.languageCode?.identifier ?? "en"))
        precondition(NativeDiscoveryEngine.handoverLanguage(prompt: "Radiohead", names: ["Radiohead"], language: .fr) == "fr")
        precondition(engine.normalizedQueries(["Blur"], prompt: "Britpop, no UK garage please") == ["Blur"])
        let garage = engine.normalizedQueries(["The Prodigy"], prompt: "Lively UK garage!")
        precondition(garage.contains("MJ Cole") && !garage.contains("The Prodigy"))
        precondition(engine.normalizedQueries(["Blur"], prompt: "Avoid UK garage") == ["Blur"])
        precondition(NativeDiscoveryEngine.scenePrompt("Only jazz", cues: "sky, mountain").contains("Only jazz"))
        precondition(NativeDiscoveryEngine.scenePrompt("", cues: "ocean, warm colours").contains("bossa nova"))
        precondition(!NativeDiscoveryEngine.asksForTopic("Upbeat Britpop for a bank holiday weekend"))
        precondition(NativeDiscoveryEngine.asksForTopic("A song about friendship"))
        precondition(NativeDiscoveryEngine.asksForTopic("Un brano sull’amicizia in francese"))
        var attempts = 0
        let answer = try await CatalogAccess.read {
            attempts += 1
            if attempts == 1 { throw NSError(domain: NSCocoaErrorDomain, code: 4864) }
            return 42
        }
        precondition(answer == 42 && attempts == 2)
        precondition(CandidateRanker.exclusiveArtist("Solo Jazz") == nil)
        precondition(CandidateRanker.exclusiveArtist("Solo musica per dormire") == nil)
        let rows = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8).split(separator: "\n")
        precondition(rows.count == 50)
        for (index, artist) in ["Bill Evans", "Nina Simone", "Fabrizio De André", "Daft Punk", "Ennio Morricone"].enumerated() {
            let prompt = rows[index + 40].components(separatedBy: "\t")[2]
            precondition(engine.normalizedQueries(["Unrelated"], prompt: prompt) == [artist])
        }
        func track(_ id: String, _ title: String, _ artist: String = "Bill Evans",
                   year: Int = 1972, genre: String = "Jazz", rank: Int = 0) -> CatalogCandidate {
            CatalogCandidate(id: id, title: title, artist: artist, album: "", year: year,
                             genres: [genre], queryIndex: 0, resultIndex: rank)
        }
        precondition(ListeningRequest.parse("Brano sull'amicizia in francese").mode == .mood)
        precondition(CandidateRanker.requestedPerformer("Un brano in francese di Nome Cognome") == "Nome Cognome")
        precondition(CandidateRanker.requestedPerformer("A song about childhood by Example Singer") == "Example Singer")
        precondition(CandidateRanker.requestedPerformer("Una canzone sulla nostalgia") == nil)
        precondition(LyricResearch.matchesSubject("Enduring companionship through hardship", labels: ["friendship", "companionship"]))
        precondition(!LyricResearch.matchesSubject("Romantic attachment", labels: ["friendship", "companionship"]))
        precondition(!LyricResearch.matchesSubject("Heartbreak", labels: ["art"]))
        precondition(NativeDiscoveryEngine.explicitSubject("Un pezzo sulla paura di volare", languages: []) == "paura di volare")
        precondition(NativeDiscoveryEngine.explicitSubject("Un pezzo sull’indipendenza in polacco", languages: ["polacco"]) == "indipendenza")
        precondition(NativeDiscoveryEngine.explicitSubject("A song about finding a new home by Example Singer", languages: []) == "finding a new home")
        precondition(NativeDiscoveryEngine.explicitSubject("Music for a road trip", languages: []) == nil)
        precondition(NativeDiscoveryEngine.explicitSubject("Songs about test@example.com", languages: []) == nil)
        let friendship = "Un brano sull’amicizia in francese"
        precondition(ListeningRequest.parse(friendship).mode == .mood)
        let french = "Chaque fois que nous nous retrouvons, nous marchons ensemble au bord de la rivière et nous parlons de nos souvenirs."
        precondition(LyricResearch.languageMatches(french, requested: ["francese"], prompt: friendship))
        precondition(!LyricResearch.languageMatches(french, requested: ["inglese"], prompt: friendship))
        precondition(!LyricResearch.languageMatches("", requested: ["French"], prompt: friendship))
        for (language, topic, term) in [("francese", "amicizia", "amitié"),
                                        ("español", "libertà", "libertad"),
                                        ("Japanese", "first love", "初恋")] {
            var intent = fallback
            intent.languages = [language]
            intent.lyricalTopics = [topic]
            intent.catalogQueries = [term, "Artist Another Title"]
            let candidates = [track("en", "On the Sunny Side of the Street", "Ella Fitzgerald & Count Basie"),
                              track("a", term, "Singer", genre: "Pop", rank: 11),
                              track("b", "Another Title", "Artist", genre: "Pop")]
            let prompt = "Music in \(language) about \(topic)"
            let matches = CandidateRanker.shortlist(candidates, prompt: prompt, intent: intent, taste: .empty)
            precondition(Set(matches.map(\.id)) == ["apple_music-a", "apple_music-b", "apple_music-en"])
            let source = LyricRecord(artistName: "Singer", trackName: term, plainLyrics: nil, instrumental: false)
            precondition(matches.filter(source.matches).map(\.id) == ["apple_music-a"])
            precondition(source.matches(artist: "Singer, Guest", title: term))
            precondition(!source.matches(artist: "Guest, Singer", title: term))
            precondition(!source.matches(artist: "Singer, Guest", title: "Another Title"))
            let cover = LyricRecord(artistName: "Someone Else", trackName: term, plainLyrics: nil, instrumental: false)
            precondition(!matches.contains(where: cover.matches))
            let unchecked = try await engine.select(candidates, prompt: prompt, intent: intent, taste: .empty, useIntelligence: false)
            precondition(unchecked.isEmpty)
        }
        let tracks = [track("1","My"), track("mix","My (Stereo Mix)"), track("2","My (Remastered 2020)"), track("3","Me"),
                      track("4","Two"), track("5","Song", "Nina Simone", year: 1962),
                      track("6","Irrelevant", "X", genre: "Metal", rank: 11), track("1","Duplicate")]
        func shortlist(_ prompt: String) -> [Song] {
            CandidateRanker.shortlist(tracks, prompt: prompt, intent: fallback, taste: .empty)
        }
        let pool = shortlist("jazz")
        precondition(pool.first?.alternateVersions?.count == 2)
        precondition(Song.workTitle("Oceano (Live 1988 / Remastered 2021)") == "oceano")
        precondition(Song.workTitle("Oceano - 2020 Remaster") == "oceano")
        precondition(Song.workTitle("Live Forever") == "live forever")
        precondition(Song.workTitle("La Pianta Del Tè") == Song.workTitle("La Pianta Del Te'"))
        precondition(Song.grouped(pool) == pool)
        let context = UserTasteProfile.empty.personalised(favorites: [pool[3]], history: [
            ListenEntry(id: "1", listenedAt: Date(), conversationID: "", searchID: "", prompt: "", song: pool[0])
        ])
        precondition(context.globalSummary.hasSuffix("Nina Simone, Bill Evans") && context.genreAffinityTags == ["Jazz"])
        let encodedSong = try JSONEncoder().encode(pool[0])
        let restored = try JSONDecoder().decode(Song.self, from: encodedSong)
        precondition(restored == pool[0] && restored.deepLinkURL?.path.contains("/us/") == false)
        let holiday = [track("X", "Santa Claus Is Coming to Town")]
        precondition(CandidateRanker.shortlist(holiday, prompt: "summer memories", intent: fallback, taste: .empty).isEmpty)
        precondition(CandidateRanker.shortlist(holiday, prompt: "Christmas jazz", intent: fallback, taste: .empty).count == 1)
        precondition(pool.compactMap(\.appleMusicID) == ["1", "3", "4", "5"])
        precondition(shortlist("anni settanta").count == 3)
        precondition(shortlist("Solo Nina Simone").map(\.artist) == ["Nina Simone"])
        precondition(CandidateRanker.finalize(pool, choices: [0, -1, 99, 2, 2, 1, 3, 4]).compactMap(\.appleMusicID) == ["3", "1", "5"])
        precondition(CandidateRanker.finalize(pool, choices: []).isEmpty)
        let local = try await engine.select(tracks, prompt: "jazz", intent: fallback, taste: .empty, useIntelligence: false)
        precondition(local.count == 3)
        print("PASS — fallback, catalog queries, decade, exclusive artists, cutoff, duplicates, artist cap, invalid rows")
    }
}
