import Foundation

// Deterministic checks for "music I don't know yet": how the wish is read in the six languages,
// what it is not (recent releases, titles, strangers), how it stays in the moment, and what it
// keeps out of a result. Synthetic prompts and an invented taste only.
@main struct NoveltyChecks {
    @MainActor static func main() throws {
        func row(_ id: String, _ title: String, _ artist: String, genre: String = "Jazz", query: Int = 0, rank: Int = 0) -> CatalogCandidate {
            CatalogCandidate(id: id, title: title, artist: artist, album: "", year: 1972, genres: [genre],
                             queryIndex: query, resultIndex: rank)
        }

        // Said in so many words, as a first request.
        let unknown = [
            "fammi scoprire artisti jazz che non conosco", "fammi scoprire qualcosa", "brani nuovi per me", "musica che non ho mai sentito",
            "qualcosa di nuovo per stasera", "niente che già conosco, per una cena tranquilla", "jazz che non conosco", "un brano che non conosco ancora",
            "Rock per correre, ma non i soliti nomi", "nuova musica per studiare",
            "something new for a late night drive, nothing I already know", "something I haven't heard", "artists I've never heard of",
            "help me discover some soul", "music that's new to me", "songs I don't know yet for a road trip", "Bands I have never heard, loud and fast",
            "artistes que je ne connais pas", "fais-moi découvrir du jazz", "quelque chose de nouveau pour ce soir", "des chansons que je n'ai jamais entendues",
            "artistas que no conozco", "quiero descubrir música tranquila", "algo nuevo para esta noche", "canciones que nunca he escuchado",
            "Künstler, die ich noch nicht kenne", "ich möchte neue Musik entdecken", "etwas Neues für den Abend", "Lieder, die ich noch nie gehört habe",
            "artistas que ainda não conheço", "quero descobrir música calma", "algo novo para esta noite", "músicas que nunca ouvi"
        ]
        for text in unknown {
            precondition(NoveltyWish.read(text).wish == .unknown, "unknown: \(text) → \(NoveltyWish.read(text))")
        }
        // Lesser-known music is the same wish, and more.
        let obscure = [
            "artisti meno famosi", "jazz di nicchia per la sera", "gemme nascoste del soul", "cantautori poco conosciuti", "artisti sconosciuti, voce e chitarra",
            "hidden gems for a rainy afternoon", "underground hip hop", "lesser-known folk singers", "deep cuts, nothing too famous", "more obscure ones",
            "des artistes moins connus", "des pépites de la chanson française", "artistas menos conocidos", "joyas ocultas del flamenco",
            "weniger bekannte Bands", "Geheimtipps für den Abend", "artistas menos conhecidos", "joias escondidas da bossa nova"
        ]
        for text in obscure {
            precondition(NoveltyWish.read(text).wish == .obscure, "obscure: \(text) → \(NoveltyWish.read(text))")
        }
        // What just came out is another wish; "new" in a name is no wish at all; a stranger is not a song.
        let none = [
            "le novità", "le novità della settimana", "new releases", "uscite di quest'anno", "le nuove uscite del pop italiano", "new songs released this year",
            "musica nuova del 2026", "the latest new music", "nouveautés rap", "Neuerscheinungen dieses Jahr", "novedades de esta semana", "lançamentos recentes",
            "New Order", "Brand New", "Something New", "New York jazz for the evening", "Velvet Underground", "The Velvet Underground", "New Rules by Dua Lipa",
            "new songs by Nina Simone", "brani nuovi dei Subsonica", "Hidden Gems", "new wave for dancing", "new year's eve party",
            "una canzone per una persona che non conosco", "a song for a girl I don't know", "canzoni in una lingua che non conosco",
            "music for a city I have never seen", "calm jazz for the evening", "jazz lento per dormire", "Dreams by Fleetwood Mac", "slower", "più lento",
            "una canzone per uno sconosciuto", "notte in una città sconosciuta"
        ]
        for text in none {
            precondition(NoveltyWish.read(text).wish == nil, "no wish: \(text) → \(NoveltyWish.read(text))")
        }
        // None of them changes what kind of request a message is.
        for text in unknown + obscure {
            precondition(ListeningRequest.parse(text).mode == .mood, "kind: \(text) → \(ListeningRequest.parse(text).mode.rawValue)")
        }
        precondition(ListeningRequest.parse("New Order").mode == .automatic)

        // As a follow-up: little more than the wish itself refines what came before.
        for text in ["altri che non conosco", "che non conosco", "ma che non conosco ancora", "meno famosi", "more obscure ones", "others I don't know",
                     "but ones I haven't heard", "d'autres que je ne connais pas", "otros que no conozco", "andere, die ich noch nicht kenne",
                     "outros que não conheço", "weniger bekannte", "moins connus", "menos conocidos"] {
            let reading = NoveltyWish.read(text)
            precondition(reading.wish != nil && (reading.bare || ChatRefinement.isFollowUp(text)), "follow-up: \(text) → \(reading)")
        }
        precondition(!NoveltyWish.read("fammi scoprire artisti jazz che non conosco").bare, "a whole request is not a refinement")

        // The wish stays in the moment until the person says otherwise.
        func after(_ held: NoveltyWish?, _ text: String) -> NoveltyWish? { NoveltyWish.standing(held, after: NoveltyWish.read(text)) }
        precondition(after(nil, "jazz per la sera") == nil)
        precondition(after(nil, "artisti che non conosco") == .unknown)
        precondition(after(.unknown, "più lento") == .unknown && after(.unknown, "in italiano") == .unknown)
        precondition(after(.unknown, "Rock per correre") == .unknown, "a new subject in the same moment keeps it")
        precondition(after(.unknown, "meno famosi") == .obscure)
        precondition(after(.obscure, "altri che non conosco") == .obscure, "the stronger wish stays")
        precondition(after(.obscure, "più famosi, ma che non conosco") == .unknown)
        for text in ["anche quelli che conosco", "vanno bene anche artisti famosi", "più famosi", "i classici", "the big hits", "more famous ones",
                     "songs I already know", "les classiques", "los clásicos", "die Klassiker", "os clássicos", "mis favoritos", "i miei preferiti"] {
            precondition(NoveltyWish.read(text).release && after(.obscure, text) == nil, "release: \(text) → \(NoveltyWish.read(text))")
        }
        // Asking for a list again touches nothing: the engine returns it before the wish is read.
        precondition(ChatRefinement.replayTarget("quali erano i primi?") == .first && NoveltyWish.read("quali erano i primi?") == NoveltyWish.Reading())

        // Saved moments: older ones decode, the wish is kept, rebuilt memories keep it.
        let old = #"{"threadSummary":"","standardAxes":{"moodLabel":"calm","energy":"low","intimacy":3,"catharsis":"low","emotionalTension":"low","dominantThemes":[]}}"#
        var stored = try JSONDecoder().decode(ConversationMemory.self, from: Data(old.utf8))
        precondition(stored.novelty == nil)
        stored.novelty = .obscure
        stored.note(request: "jazz che non conosco", refinement: nil, continues: false)
        let again = try JSONDecoder().decode(ConversationMemory.self, from: try JSONEncoder().encode(stored))
        precondition(again.novelty == .obscure && again.reconciled(with: []).bounded().novelty == .obscure)
        let blank = String(decoding: try JSONEncoder().encode(ConversationMemory.blank()), as: UTF8.self)
        precondition(!blank.contains("novelty"), "nothing is written when there is no wish")

        // Whom the person knows: the memory (library and Apple Music listening included), this moment and recent ones.
        var learned = UserMemory()
        let now = Date()
        learned.foldLibrary([("Bill Evans", 40), ("Miles Davis", 25), ("Chet Baker", 10)].map {
            ListeningSample(artist: $0.0, genres: ["Jazz"], year: 1960, plays: $0.1)
        }, now: now)
        learned.foldHistory([ListeningSample(artist: "John Coltrane", genres: ["Jazz"], year: 1964, plays: 12)], now: now)
        let kept = Song(id: "apple_music-90", title: "Alone Together", artist: "Kenny Dorham", album: "", releaseYear: 1959, artwork: "",
                        emotionalTags: ["Jazz"], explanation: "", relevanceScore: 90, provider: .appleMusic, appleMusicID: "90", previewURL: nil)
        learned.noteKept(kept, added: true, now: now)
        learned.noteRequest(kind: "Mood or memory", genres: ["Jazz"], eras: [], languages: [], now: now)
        var chat = ProposalIndex(), recent = ProposalIndex()
        chat.insert(ProposedTrack(id: "apple_music-70", key: Song.workKey(artist: "Ahmad Jamal", title: "Poinciana"), turn: 1, verdict: nil))
        recent.insert(ProposedTrack(id: "apple_music-71", key: Song.workKey(artist: "Bobby Timmons", title: "Moanin'"), turn: 0, verdict: nil))
        let known = NativeDiscoveryEngine.knownArtists(memory: learned, chat: chat, recent: recent, listening: true, now: now)
        precondition(Set(known) == ["bill evans", "miles davis", "chet baker", "john coltrane", "kenny dorham", "ahmad jamal", "bobby timmons"], "\(known)")
        precondition(known.first == "bill evans" && known.suffix(2) == ["ahmad jamal", "bobby timmons"], "best known first, proposals last: \(known)")
        // The listening-history switch off: only what Echoes itself has learned.
        let own = NativeDiscoveryEngine.knownArtists(memory: learned, chat: chat, recent: recent, listening: false, now: now)
        precondition(Set(own) == ["kenny dorham", "ahmad jamal", "bobby timmons"], "\(own)")
        precondition(NativeDiscoveryEngine.knownArtists(memory: UserMemory(), chat: nil, recent: nil, listening: true).isEmpty)

        // What the interpreting model is told: the wish and whom to leave out, never an artist the message names.
        let note = NativeDiscoveryEngine.noveltyNote(known: known, words: "jazz che non conosco, tipo Chet Baker")
        precondition(note.contains("new to them") && note.contains("Bill Evans") && !note.contains("Chet Baker"), note)
        precondition(!NativeDiscoveryEngine.noveltyNote(known: [], words: "meno famosi").contains("already know"), "nobody to leave out: no list")
        // With the wish, a word is looked up as a name only when it is written as one.
        precondition(!NativeDiscoveryEngine.writtenAsName(ListeningRequest(mode: .artist, name: "jazz", artist: ""), in: "fammi scoprire artisti jazz che non conosco"))
        precondition(NativeDiscoveryEngine.writtenAsName(ListeningRequest(mode: .artist, name: "Radiohead", artist: ""), in: "fammi scoprire i Radiohead"))
        precondition(NativeDiscoveryEngine.writtenAsName(ListeningRequest(mode: .song, name: "Dreams", artist: "Fleetwood Mac"), in: "discover Dreams by Fleetwood Mac"))
        precondition(NativeDiscoveryEngine.writtenAsName(ListeningRequest(mode: .album, name: "The Dark Side of the Moon", artist: ""), in: "fammi scoprire The Dark Side of the Moon"))
        for (name, text) in [("Synthwave for a late night drive", "Synthwave for a late night drive, artists I haven't heard"),
                             ("Künstler, die ich noch nicht kenne", "Künstler, die ich noch nicht kenne, ruhiger Indie-Folk"),
                             ("rock italiano, artisti meno famosi", "rock italiano, artisti meno famosi")] {
            precondition(!NativeDiscoveryEngine.writtenAsName(ListeningRequest(mode: .song, name: name, artist: ""), in: text), name)
        }

        // The same catalogue rows, with and without the wish.
        let intent = TaxonomyFallback.interpret(prompt: "jazz", language: .en, taste: .empty)
        var taste = UserTasteProfile.empty
        taste.memory = learned
        let rows = [row("1", "Peace Piece", "Bill Evans", rank: 0), row("2", "So What", "Miles Davis", rank: 1),
                    row("3", "Poinciana", "Ahmad Jamal", rank: 2), row("4", "Moanin'", "Bobby Timmons", rank: 3),
                    row("5", "Cristo Redentor", "Donald Byrd", rank: 4), row("6", "Idle Moments", "Grant Green", rank: 5),
                    row("7", "My Funny Valentine", "Chet Baker & Paul Bley", rank: 6), row("8", "Song for My Father", "Horace Silver", rank: 7)]
        let plain = CandidateRanker.shortlist(rows, prompt: "calm jazz for the evening", intent: intent, taste: taste)
        precondition(plain.first?.artist == "Bill Evans" && plain.contains { $0.artist == "Miles Davis" }, "without the wish, known artists may lead")
        var steering = FeedbackSteering()
        steering.familiar = Set(known)
        let surprised = CandidateRanker.shortlist(rows, prompt: "calm jazz for the evening", intent: intent, taste: taste, steering: steering)
        precondition(surprised.contains { $0.artist == "Bill Evans" }, "familiar alone only ranks lower, as in a surprise")
        steering.novelty = .unknown
        let fresh = CandidateRanker.shortlist(rows, prompt: "calm jazz I don't know", intent: intent, taste: taste, steering: steering)
        precondition(Set(fresh.map(\.artist)) == ["Donald Byrd", "Grant Green", "Horace Silver"], "\(fresh.map(\.artist))")
        // An artist the message names is never held back, and a shared credit does not let a known one through.
        let named = CandidateRanker.shortlist(rows, prompt: "jazz I don't know, around Bill Evans", intent: intent, taste: taste, steering: steering)
        precondition(named.contains { $0.artist == "Bill Evans" } && !named.contains { $0.artist.contains("Chet Baker") } && !named.contains { $0.artist == "Miles Davis" })
        // The follow-up "altri che non conosco" after an ordinary request: the wish begins there.
        var moment = ConversationMemory.blank()
        moment.note(request: "calm jazz for the evening", refinement: nil, continues: false)
        let asked = NoveltyWish.read("altri che non conosco")
        moment.novelty = NoveltyWish.standing(moment.novelty, after: asked)
        var next = FeedbackSteering()
        next.novelty = moment.novelty
        next.familiar = Set(NativeDiscoveryEngine.knownArtists(memory: learned, chat: chat, recent: nil, listening: true, now: now))
        let others = CandidateRanker.shortlist(rows, prompt: ChatRefinement.compose(previous: "calm jazz for the evening", current: "altri che non conosco"),
                                               intent: intent, taste: taste, steering: next)
        precondition(asked.bare && moment.novelty == .unknown && !others.isEmpty
                     && others.allSatisfy { !next.familiar.contains(Song.primaryArtist($0.artist)) }, "\(others.map(\.artist))")
        precondition(others.contains { $0.artist == "Bobby Timmons" }, "not proposed in this moment, and no other moment was given")

        // The wish never empties a result by itself. The pool is used up: only artists the person knows are
        // left, some of them only proposed in another moment. Eased in steps, something comes back, the
        // songs of this moment stay out, and the friend does not claim to have left known names out.
        let pool = [row("20", "Blue in Green", "Miles Davis", rank: 0), row("21", "Waltz for Debby", "Bill Evans", rank: 1),
                    row("22", "Dat Dere", "Bobby Timmons", rank: 2), row("70", "Poinciana", "Ahmad Jamal", rank: 3),
                    row("23", "But Not for Me", "Ahmad Jamal", rank: 4)]
        var strict = FeedbackSteering()
        strict.novelty = .unknown
        strict.familiar = Set(known)
        let elsewhere = Set(known).subtracting(NativeDiscoveryEngine.knownArtists(memory: learned, chat: chat, recent: nil, listening: true, now: now))
        precondition(elsewhere == ["bobby timmons"], "\(elsewhere)")
        let unheard = NativeDiscoveryEngine.fresh(pool, excluding: chat).kept
        precondition(unheard.count == 4, "the song this moment proposed stays out at every step")
        func chosen(_ steering: FeedbackSteering) -> [Song] {
            CandidateRanker.shortlist(unheard, prompt: "calm jazz, others I haven't heard", intent: intent, taste: .empty, steering: steering)
        }
        precondition(chosen(strict).isEmpty, "the wish as asked leaves nothing here")
        let first = chosen(strict.eased(1, elsewhere: elsewhere))
        precondition(first.map(\.artist) == ["Bobby Timmons"], "first the artists only other moments proposed: \(first.map(\.artist))")
        let second = chosen(strict.eased(2, elsewhere: elsewhere))
        precondition(Set(second.map(\.artist)) == ["Bobby Timmons", "Miles Davis", "Bill Evans", "Ahmad Jamal"] && second.first?.artist == "Bobby Timmons"
                     && !second.contains { $0.title == "Poinciana" }, "then known artists, ranked below: \(second.map(\.artist))")
        let lone = CandidateRanker.shortlist(unheard + [row("24", "Idle Moments", "Grant Green", rank: 6)], prompt: "calm jazz", intent: intent,
                                             taste: .empty, steering: strict.eased(2, elsewhere: elsewhere))
        precondition(lone.map(\.artist).firstIndex(of: "Grant Green") ?? 9 < lone.map(\.artist).firstIndex(of: "Miles Davis") ?? 0,
                     "an unknown artist still comes before a known one found higher: \(lone.map(\.artist))")
        precondition(!FriendVoice.keptToUnknown(asked: true, held: false, relaxed: true, known: Set(known), songs: second), "no claim once eased")
        precondition(!FriendVoice.keptToUnknown(asked: true, held: false, relaxed: false, known: Set(known), songs: second), "no claim with a known artist in the list")
        precondition(FriendVoice.keptToUnknown(asked: true, held: false, relaxed: false, known: Set(known), songs: fresh))
        precondition(!FriendVoice.keptToUnknown(asked: true, held: true, relaxed: false, known: Set(known), songs: fresh), "said once")
        precondition(!FriendVoice.keptToUnknown(asked: true, held: false, relaxed: false, known: [], songs: fresh), "nobody to leave out")

        // Lesser-known: each search's most played come after the rest; nothing else changes.
        let deep = (0..<8).map { row("d\($0)", "Track \($0)", "Grant Green", rank: $0) }
        steering.novelty = .obscure
        let cuts = CandidateRanker.shortlist(deep, prompt: "lesser-known jazz", intent: intent, taste: .empty, steering: steering)
        let usual = CandidateRanker.shortlist(deep, prompt: "jazz", intent: intent, taste: .empty)
        precondition(usual.first?.title == "Track 0" && cuts.first?.title == "Track 3" && cuts.count == usual.count, "\(cuts.map(\.title))")

        // What the friend may add, in the six languages.
        for code in ["it", "en", "es", "fr", "de", "pt"] {
            let line = FriendVoice.line(.keptToUnknown, code: code)
            precondition(!line.isEmpty && !line.contains("!") && line.count < 70, line)
        }
        precondition(FriendVoice.reply("Jazz che va piano, per una sera così.", asides: [.keptToUnknown], code: "it")
                     == "Jazz che va piano, per una sera così. E ho lasciato fuori i nomi che conosci già.")
        print("PASS — music they do not know: six languages, releases and titles left alone, follow-ups, the moment keeps it, known artists left out, never empty by the wish, lesser-known order, saved data")
    }
}
