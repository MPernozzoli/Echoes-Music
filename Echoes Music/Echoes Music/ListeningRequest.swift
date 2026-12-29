import Foundation
import MusicKit

extension Song {
    init(musicKitSong item: MusicKit.Song) {
        self.init(
            id: "apple_music-\(item.id.rawValue)",
            title: item.title,
            artist: item.artistName,
            album: item.albumTitle ?? "",
            releaseYear: item.releaseDate.map { Calendar.current.component(.year, from: $0) },
            artwork: item.artwork?.url(width: 600, height: 600)?.absoluteString ?? "",
            emotionalTags: Array(item.genreNames.prefix(3)),
            explanation: "",
            relevanceScore: 100,
            provider: .appleMusic,
            appleMusicID: item.id.rawValue,
            previewURL: item.previewAssets?.first?.url?.absoluteString,
            catalogURL: item.url?.absoluteString
        )
    }
}

/// The kind of a request, as the engine works it out. Stored in moments: the raw values never change.
/// Nobody chooses one: `ListeningRequest.parse` and `NativeDiscoveryEngine.classify` read it from the words.
enum ListeningMode: String, CaseIterable, Identifiable, Codable, Sendable {
    /// A name that may be a song, an artist or an album: the catalogue says which.
    case automatic = "Automatic"
    case song = "Song"
    case artist = "Artist"
    case album = "Album"
    case mood = "Mood or memory"
    case melody = "Melody"
    case genre = "Genre"
    case voice = "Voice"
    case lyrics = "Lyrical themes"
    case similar = "Similar music"

    var id: String { rawValue }
    var exact: Bool { [.song, .artist, .album].contains(self) }
    var comparison: Bool { [.melody, .genre, .voice, .lyrics, .similar].contains(self) }
}

/// What the catalogue has for a name the request gave: the song, album or artist itself.
struct CatalogReference: Sendable {
    /// `.song`, `.album` or `.artist`.
    let kind: ListeningMode
    /// The recordings: the song in its editions, the album's tracks, the artist's most played songs.
    let songs: [Song]
    let title: String
    let artist: String
    let album: String
    let genres: [String]
    /// Catalogue id of the first recording.
    let id: String
    /// Artists the catalogue lists as similar, when it was asked for them.
    var neighbours: [String] = []
    var catalogSong: MusicKit.Song? = nil
    var catalogArtist: MusicKit.Artist? = nil
}

struct ListeningRequest: Equatable, Sendable {
    let mode: ListeningMode
    /// The title; for `.artist`, the artist's name.
    let name: String
    let artist: String
    /// The reference before it was split into title and artist, for a title that contains "by" or "de".
    var whole = ""

    static let mood = Self(mode: .mood, name: "", artist: "")

    private static let edges = CharacterSet(charactersIn: " \"“”«»?!.,;:")

    private static func match(_ pattern: String, in source: String, caseSensitive: Bool = false) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: caseSensitive ? [] : [.caseInsensitive]),
              let result = regex.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)) else { return nil }
        return (1..<result.numberOfRanges).map { i in
            guard let range = Range(result.range(at: i), in: source) else { return "" }
            return String(source[range]).trimmingCharacters(in: edges)
        }
    }

    /// A reference starts like a name: a capital, a digit or a quotation mark.
    private static func named(_ text: String) -> Bool {
        guard let first = text.trimmingCharacters(in: .whitespaces).first else { return false }
        return first.isUppercase || first.isNumber || "\"“«'‘".contains(first)
    }

    /// "the Beatles", "i Radiohead": an article in small letters is not part of the name.
    private static func withoutArticle(_ text: String) -> String {
        text.replacingOccurrences(of: #"^(?:the|i|gli|le|la|il|lo|los|las|les|el|die|der|das|os|as)\s+(?=[\p{Lu}\d])"#,
                                  with: "", options: .regularExpression)
    }

    private static let attribution = "by|di|dei|degli|delle|della|dello|del|de los|de las|de la|des|du|de|von|vom|dos|das|do|da"

    /// "Dreams by Fleetwood Mac", "Garota de Ipanema de Tom Jobim": the last attribution followed by a name.
    private static func pair(_ subject: String) -> (title: String, artist: String)? {
        guard let parts = match(#"^(.+)\s(?:\#(attribution)|[-–—])\s+((?:(?:the|i|gli|le|los|las|les|die|os|as)\s+)?[\p{Lu}\d].*)$"#,
                                in: subject, caseSensitive: true), !parts[0].isEmpty else {
            // English is often typed without capitals.
            guard let parts = match(#"^(.+?)\s+by\s+(.+)$"#, in: subject), !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
            return (parts[0], parts[1])
        }
        return (parts[0], withoutArticle(parts[1]))
    }

    private static func reference(_ kind: ListeningMode, _ subject: String) -> Self {
        let clean = subject.trimmingCharacters(in: edges)
        if kind != .artist, let pair = pair(clean) {
            return Self(mode: kind == .automatic ? .song : kind, name: pair.title, artist: pair.artist, whole: clean)
        }
        return Self(mode: kind, name: withoutArticle(clean), artist: "")
    }

    /// What a comparison is about, when the message says so before the reference ("a voice like…",
    /// "the same genre as…") or right at the end ("…per la melodia"). Words after the reference are
    /// wishes about the result: "like Dreams, but with a woman's voice" stays a general comparison.
    static func axis(of prompt: String, reference: String) -> ListeningMode? {
        let lead = prompt.range(of: reference, options: [.caseInsensitive, .diacriticInsensitive]).map { String(prompt[..<$0.lowerBound]) } ?? prompt
        let tail = match(#"(?:per (?:la |il )?|in |por (?:la |el |a |o )?|pour (?:la |le )?)(\p{L}+)[.!]?$"#, in: prompt)?.first ?? ""
        let axes: [(ListeningMode, String)] = [
            (.melody, #"\b(?:melod\p{L}*|tune)\b"#),
            (.voice, #"\b(?:voices?|vocals?|voce|voci|voz|voix|stimme)\b"#),
            (.lyrics, #"\b(?:lyrics?|testo|testi|letras?|paroles|songtexte?)\b"#),
            (.genre, #"\b(?:genres?|genere|g[eéê]nero)\b"#)
        ]
        return axes.first { match($0.1, in: lead) != nil || match($0.1, in: tail) != nil }?.0
    }

    private static let strongMarker = #"similar (?:in (?:melody|genre|voice|lyrics) )?to|similar (?:melody|genre|voice|lyrics) to|sounds? like|in the style of|simil[ei] a(?:ll['’]|llo|lla|lle|gli|l|i)?|(?:as)?somigli(?:ano|no|a)? a(?:ll['’]|llo|lla|lle|gli|l|i)?|(?:nello|sullo) stile d(?:ell['’]|ello|ella|elle|egli|el|ei|i)|parecid[oa]s? al?|similar(?:es)? al?|al estilo del?|(?:similaires?|semblables?) (?:à|aux?)|qui ressemblent? (?:à|aux?)|dans le style d(?:es|e|u)|ähnlich(?:e[sn]?)?(?: wie)?|im stil von|parecid[oa]s? com(?: os| as| o| a)?|semelhantes? a(?:os|o|s)?|no estilo d(?:os|as|e|o|a)|(?:the )?same \p{L}+ as|(?:l[oa] )?stess[oa] \p{L}+ d(?:ell['’]|ello|ella|elle|egli|el|ei|i)|(?:el |la )?mism[oa] \p{L}+ que|(?:le |la )?même \p{L}+ que|(?:der|die|das)(?:selbe| gleiche) \p{L}+ wie|(?:o |a )?mesm[oa] \p{L}+ que"#
    private static let weakMarker = "like|come|tipo|como|comme|wie"

    /// The message has wording that compares with something.
    static func compares(_ prompt: String) -> Bool {
        match(#"(?:^|[^\p{L}])(?:\#(strongMarker)|\#(weakMarker))(?:$|[^\p{L}])"#, in: prompt) != nil
    }

    /// "Something like Dreams by Fleetwood Mac, but slower": other music that resembles a named one.
    private static func comparison(_ prompt: String) -> Self? {
        var subject: String
        if let parts = match(#"^.*?(?:^|[^\p{L}])(?:\#(strongMarker))\s+(.+)$"#, in: prompt) {
            subject = parts[0]
        } else if let parts = match(#"^(.*?)(?:^|[^\p{L}])(\#(weakMarker))\s+(.+)$"#, in: prompt),
                  match(#"(?:^|[^\p{L}])(?:feels?|would|['’]d|i|we|you|looks?|seems?|sento|siento|sinto|fühle mich|sens)\s*$"#, in: parts[0]) == nil,
                  // "Come Together", "Like a Prayer": a title can start with the word. A comparison says more.
                  !parts[0].isEmpty || match(#",|\s(?:but|ma|però|pero|mais|aber|mas)\s"#, in: parts[2]) != nil,
                  // "Smells Like Teen Spirit": written with a capital in the middle of a phrase, the word belongs to a title.
                  parts[0].isEmpty || parts[1].first?.isUppercase != true {
            subject = parts[2]
        } else { return nil }
        // "A voice like that of Mina", "une voix comme celle de Barbara".
        subject = subject.replacingOccurrences(
            of: #"^(?:that of|quell[oa] d(?:ell['’]|ello|ella|elle|egli|el|ei|i)|cel(?:le|ui) d(?:es|e|u|['’])|(?:la|el) de(?:l)?|[ao] d[eoa]s?|d(?:er|ie|as) von)\s*"#,
            with: "", options: [.regularExpression, .caseInsensitive])
        subject = withoutArticle(subject)
        guard named(subject) else { return nil }
        // What follows the reference is a wish about the result, not part of the name.
        subject = subject.replacingOccurrences(
            of: #"(?i)\s*,?\s+(?:but|ma|però|pero|mais|aber|mas)\s.+$"#, with: "", options: .regularExpression)
        subject = subject.replacingOccurrences(
            of: #"(?i),?\s+(?:per (?:la |il )?(?:melodia|voce|genere|testo)|in (?:melody|voice|genre|lyrics)|por (?:la |el |a |o )?(?:melod[ií]a|voz|género|gênero|letra))$"#,
            with: "", options: .regularExpression).trimmingCharacters(in: edges)
        guard !subject.isEmpty else { return nil }
        let kind = axis(of: prompt, reference: subject) ?? .similar
        // "A voice like Billie Holiday in Strange Fruit".
        if kind == .voice, let parts = match(#"^([\p{Lu}].*?)\s(?:in|en|dans|em|na|no)\s+([\p{Lu}\d].*)$"#, in: subject, caseSensitive: true) {
            return Self(mode: kind, name: parts[1], artist: parts[0], whole: subject)
        }
        return reference(kind, subject)
    }

    /// "The album Kind of Blue by Miles Davis", "La canzone Azzurro", "Music by Nina Simone".
    private static func labelled(_ prompt: String) -> Self? {
        let ask = "(?:please |can you |could you |i['’]d like (?:to )?|i want (?:to )?|voglio |vorrei |quiero |quisiera |je veux |je voudrais |ich möchte |ich will |quero |queria )?"
            + "(?:play |find |put on |show me |hear |listen to |cerca |metti |mettimi |ascoltare |sentire |fammi sentire |fammi ascoltare |pon |ponme |busca |escuchar |mets |joue |écouter |spiel |spiele |toca |ouvir |põe )?"
        let article = "(?:the |l['’]|il |la |lo |el |le |das |der |die |den |o |a |un |una |uno |une |ein |eine |um |uma )?"
        let artists = "songs by|music by|tracks by|brani d(?:ei|egli|elle|ella|el|i)|canzoni d(?:ei|egli|elle|ella|el|i)|musica d(?:ei|egli|elle|ella|el|i)|pezzi d(?:ei|egli|elle|ella|el|i)|canciones del?|música d(?:el|e|os|as|o|a)|temas del?|chansons d(?:es|e|u)|musique d(?:es|e|u)|morceaux d(?:es|e|u)|lieder von|musik von|songs von|músicas d(?:os|as|e|o|a)|artist|artista|artiste|band|gruppo|grupo|groupe|künstler(?:in)?"
        let albums = "album|álbum|record|disco|disque|platte"
        let songs = "song|track|brano|canzone|pezzo|canción|cancion|chanson|morceau|lied|stück|faixa|música"
        guard let parts = match("^\(ask)\(article)(\(artists)|\(albums)|\(songs))[: ]+\\s*(.+)$", in: prompt) else { return nil }
        let label = parts[0].lowercased()
        let subject = withoutArticle(parts[1])
        // "A song about friendship", "música tranquila", "music by the lake": a description, not a name.
        guard named(subject) else { return .mood }
        if match("^(?:\(albums))$", in: label) != nil { return reference(.album, subject) }
        if match("^(?:\(songs))$", in: label) != nil { return reference(.song, subject) }
        return Self(mode: .artist, name: subject.trimmingCharacters(in: edges), artist: "")
    }

    /// "Play Heroes by David Bowie", "Fammi ascoltare i Subsonica", "Something by Leonard Cohen".
    private static func asked(_ prompt: String) -> Self? {
        let by = "something by|anything by|qualcosa d(?:ei|egli|elle|ella|el|i)|un po['’] d(?:ei|egli|elle|ella|el|i)|algo d(?:el|e|os|as|o|a)|quelque chose d(?:es|e|u)|etwas von|was von"
        func artist(_ text: String, lead: String) -> Self? {
            guard let name = match("^(?:\(lead))\\s+(.+)$", in: text)?.first.map(withoutArticle), named(name),
                  name.split(separator: " ").count <= 5 else { return nil }
            return Self(mode: .artist, name: name, artist: "")
        }
        if let found = artist(prompt, lead: by) { return found }
        let verbs = "play|find|put on|listen to|metti|mettimi|cerca|fammi sentire|fammi ascoltare|voglio ascoltare|vorrei ascoltare|pon|ponme|busca|quiero escuchar|mets|joue|je veux écouter|spiel|spiele|toca|põe|quero ouvir"
        guard let parts = match("^(?:please |can you |could you )?(?:\(verbs))\\s+(.+)$", in: prompt) else { return nil }
        if let found = artist(parts[0], lead: "some|" + by) { return found }
        let subject = withoutArticle(parts[0])
        guard named(subject) || subject.range(of: " by ", options: .caseInsensitive) != nil else { return nil }
        return reference(.automatic, subject)
    }

    /// The kind of a request from its wording alone. The engine asks the model first when there is one
    /// (`NativeDiscoveryEngine.classify`); these rules are what it falls back on and checks against.
    static func parse(_ text: String) -> Self {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return .mood }
        if let artist = CandidateRanker.exclusiveArtist(prompt) { return Self(mode: .artist, name: artist, artist: "") }
        if let found = comparison(prompt) ?? labelled(prompt) ?? asked(prompt) { return found }
        let words = prompt.split(separator: " ")
        if match(#"\b(?:vibes?|moods?|memor(?:y|ies)|ricord[io]|sottofondo|atmosfera|nostalgi[ac]|by (?:the|my|a) (?:lake|river|sea|window|beach|fire))\b"#, in: prompt) != nil {
            return .mood
        }
        let narrative = match(#"\b(?:remember|sitting|walking|standing|driving|passing|memories|vibe|mood|night|sunset)\b"#, in: prompt) != nil
        if words.count <= 10, !narrative, let pair = pair(prompt.trimmingCharacters(in: edges)),
           prompt.range(of: " by ", options: .caseInsensitive) != nil
            || (named(prompt) && pair.artist.split(separator: " ").count <= 5 && pair.artist.split(separator: " ").allSatisfy {
                $0.first?.isUppercase == true || ["de", "da", "di", "del", "van", "von", "and", "the", "e", "y", "&"].contains($0.lowercased())
            }) {
            return Self(mode: .song, name: pair.title, artist: pair.artist, whole: prompt.trimmingCharacters(in: edges))
        }
        if words.count <= 5, words.allSatisfy({ $0.first?.isUppercase == true || $0.first?.isNumber == true || ["of", "the", "and", "in"].contains($0) }) {
            return Self(mode: .automatic, name: prompt.trimmingCharacters(in: edges), artist: "")
        }
        return .mood
    }

    var term: String { [name, artist].filter { !$0.isEmpty }.joined(separator: " ") }

    private static func equal(_ value: String, _ expected: String) -> Bool {
        value.compare(expected, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }

    /// The kinds of catalogue item to try for this request, the claimed one first.
    var lookups: [ListeningMode] {
        if name.isEmpty { return [.artist] }
        switch mode {
        case .artist: return [.artist]
        case .album: return [.album, .song]
        case .song: return artist.isEmpty ? [.song, .album, .artist] : [.song, .album]
        case .automatic: return [.artist, .song, .album]
        default: return artist.isEmpty ? [.song, .artist, .album] : [.song, .album]
        }
    }

    /// Looks the name up in the catalogue. A claimed song, album or artist counts only when the
    /// catalogue has one of that name; otherwise `noCatalogResults`, and the caller reads the words as a mood.
    func resolve() async throws -> CatalogReference {
        let wanted = name.isEmpty ? artist : name
        guard !wanted.isEmpty, term.count <= 100, !term.contains("@"), !term.contains("://") else {
            throw NativeDiscoveryError.noCatalogResults
        }
        guard await MusicAuthorization.request() == .authorized else { throw NativeDiscoveryError.musicAuthorizationDenied }
        var attempts = [(title: wanted, by: name.isEmpty ? "" : artist)]
        if !name.isEmpty, !artist.isEmpty, !whole.isEmpty { attempts.append((whole, "")) }
        for attempt in attempts {
            let term = [attempt.title, attempt.by].filter { !$0.isEmpty }.joined(separator: " ")
            var search = MusicCatalogSearchRequest(term: term, types: [MusicKit.Song.self, MusicKit.Artist.self, MusicKit.Album.self])
            search.limit = 15
            search.includeTopResults = true
            let result = try await CatalogAccess.read { try await search.response() }
            var order = lookups
            // A bare name can be a band and also somebody's song title ("Radiohead"). The catalogue's own
            // ranking says which one people mean: an artist of exactly that name placed above any song of that title.
            if attempt.by.isEmpty, order.first == .song, order.contains(.artist) {
                let title = Song.workTitle(attempt.title)
                let leading = result.topResults.first { top in
                    switch top {
                    case .artist(let artist): return CandidateRanker.artistKey(artist.name) == CandidateRanker.artistKey(attempt.title)
                    case .song(let song): return Song.workTitle(song.title) == title
                    default: return false
                    }
                }
                if case .artist = leading { order = [.artist] + order.filter { $0 != .artist } }
            }
            for kind in order {
                switch kind {
                case .artist:
                    guard attempt.by.isEmpty,
                          let item = result.artists.first(where: { CandidateRanker.artistKey($0.name) == CandidateRanker.artistKey(attempt.title) })
                            ?? result.artists.first(where: { CandidateRanker.sameArtist($0.name, attempt.title) }) else { continue }
                    let detailed = try await item.with([.topSongs])
                    let songs = (detailed.topSongs?.prefix(12) ?? []).filter { CandidateRanker.sameArtist($0.artistName, item.name) }
                    guard let first = songs.first else { continue }
                    return CatalogReference(kind: .artist, songs: Song.grouped(songs.map(Song.init(musicKitSong:))),
                                            title: first.title, artist: item.name, album: first.albumTitle ?? "",
                                            genres: first.genreNames, id: first.id.rawValue, catalogSong: first, catalogArtist: item)
                case .album:
                    let title = Song.workTitle(attempt.title)
                    let albums = result.albums.filter { attempt.by.isEmpty || CandidateRanker.sameArtist($0.artistName, attempt.by) }
                    guard let item = albums.first(where: { Self.equal($0.title, attempt.title) })
                            ?? albums.first(where: { Song.workTitle($0.title) == title }) else { continue }
                    let detailed = try await item.with([.tracks])
                    let songs = detailed.tracks?.compactMap { track -> MusicKit.Song? in
                        if case .song(let song) = track { return song }
                        return nil
                    } ?? []
                    guard let first = songs.first else { continue }
                    // An album is returned as the catalogue has it, in track order.
                    return CatalogReference(kind: .album, songs: songs.map(Song.init(musicKitSong:)),
                                            title: first.title, artist: item.artistName, album: item.title,
                                            genres: first.genreNames, id: first.id.rawValue, catalogSong: first)
                default:
                    let title = Song.workTitle(attempt.title)
                    let recordings = result.songs.filter {
                        Song.workTitle($0.title) == title && (attempt.by.isEmpty || CandidateRanker.sameArtist($0.artistName, attempt.by))
                    }
                    let exact = recordings.filter { Self.equal($0.title, attempt.title) }
                    guard let first = exact.first ?? recordings.first else { continue }
                    let ordered = exact + recordings.filter { !Self.equal($0.title, attempt.title) }
                    return CatalogReference(kind: .song, songs: Song.grouped(ordered.map(Song.init(musicKitSong:))),
                                            title: first.title, artist: first.artistName, album: first.albumTitle ?? "",
                                            genres: first.genreNames, id: first.id.rawValue, catalogSong: first)
                }
            }
        }
        throw NativeDiscoveryError.noCatalogResults
    }
}

/// The wish for music the person does not know yet, read from their own words in the six languages:
/// "artisti che non conosco", "something I haven't heard", "fais-moi découvrir", "meno famosi".
/// Nobody switches it on: it is said in a request or in a follow-up, stays for the moment
/// (`ConversationMemory.novelty`) and ends when the person says otherwise ("anche i classici").
/// It is not the wish for recent releases ("le novità", "new releases"): that one is left alone.
enum NoveltyWish: String, Codable, Sendable {
    /// Away from the artists they already know.
    case unknown
    /// Also away from the obvious names and each artist's biggest songs.
    case obscure

    struct Reading: Equatable, Sendable {
        /// What this message asks for, if anything.
        var wish: NoveltyWish? = nil
        /// The message asks for known or famous music: an earlier wish ends.
        var release = false
        /// The message is little more than the wish itself ("che non conosco"): it refines what came before.
        var bare = false
    }

    private static func has(_ pattern: String, _ text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    // Everything below is matched on the message without capitals, accents or punctuation
    // (`CandidateRanker.canonical`): "don't" is "don t", "già" is "gia", "découvrir" is "decouvrir".

    /// Said outright: no other word is needed around them.
    private static let outright = [
        #"\bdiscover(?:ing)?\b|\bnew (?:to|for) me\b|\bnever heard (?:of|before)\b|\b(?:outside|out of|beyond) my (?:usual|comfort zone|bubble)\b|\bnot the usual\b|\b(?:broaden|expand|widen) my (?:horizons|taste)\b"#,
        #"\bnothing (?:that )?i (?:already |usually |always )?(?:know|listen to|play|have)\b"#,
        #"\bscoprire\b|\bscopert[ae]\b|\bnuov[oiae] per me\b|\bmai sentit[oiae] prima\b|\bfuori da(?:l|lla|i) mi(?:o|a|ei) (?:solito|soliti|zona|bolla|ascolti)\b|\b(?:non|senza) (?:i|le|la|il|gli) solit[ioae]\b|\b(?:allarg|ampli)\w+ (?:i miei |gli )?orizzonti\b"#,
        #"\bniente (?:di quello |di cio )?che (?:gia )?(?:conosco|ascolto)\b"#,
        #"\bdescubr(?:ir|irme|eme|ame|a)\b|\bnuev[oa]s? para mi\b|\bno l[oa]s de siempre\b|\bnada (?:de lo )?que (?:ya )?(?:conozco|conozca|escucho)\b"#,
        #"\bdecouvr(?:ir|e|ez)\b|\bdecouvertes?\b|\bnouve(?:au|aux|lle|lles) pour moi\b|\bpas les (?:memes|habituels)\b|\brien (?:de ce )?que je connais\b"#,
        #"\bentdeck(?:en|e|ung|ungen)\b|\bneu(?:e|es|en|er)? fur mich\b|\bnicht die ublichen\b|\bnichts was ich (?:schon |bereits )?kenne\b"#,
        #"\bdescobr(?:ir|e|a)\b|\bdescobertas?\b|\bnov[oa]s? para mim\b|\bnao os de sempre\b|\bnada (?:do )?que (?:eu )?(?:ja )?conheco\b"#
    ].joined(separator: "|")

    /// "…that I don't know": counts after a word for music, or when the message begins with it.
    private static let unheard = [
        #"(?:that |which |who |whom )?i (?:don t|do not|dont) (?:already |yet |really )?know|(?:that |which |who |whom )?i (?:haven t|have not|havent|ve never|have never|never|ve not|d never) (?:heard|listened to|come across|tried|played)"#,
        #"che (?:ancora )?non (?:conosco|ascolto|ho (?:ancora |mai )?(?:sentito|ascoltato))|mai (?:sentit|ascoltat)[oiae]"#,
        #"que (?:aun |todavia |yo )?no (?:conozc[oa]|escucho|he (?:escuchado|oido))|que nunca he (?:escuchado|oido)|nunca (?:escuchad|oid)[oa]s?"#,
        #"que je (?:ne )?connais pas|que je n ai (?:jamais|pas) (?:encore )?(?:entendu|ecoute)(?:e?s?)|jamais (?:entendu|ecoute)(?:e?s?)"#,
        #"(?:die|das|den|was) ich (?:noch |bisher |noch gar )?nicht kenne|(?:die|das|den|was) ich noch nie gehort habe|noch nie gehort"#,
        #"que (?:eu )?(?:ainda )?nao (?:conheco|ouvi|escuto|oico)|que (?:eu )?nunca (?:ouvi|escutei)|nunca ouvid[oa]s?"#
    ].joined(separator: "|")

    /// Words for music, and the styles named most often, that "…I don't know" can be about.
    private static let heads = """
        something|anything|stuff|things?|music|songs?|tracks?|tunes?|artists?|bands?|names|ones?|others?|musicians|singers|albums?|records?|sounds?|voices?|\
        qualcosa|cose|roba|musica|brani|brano|canzon[ei]|pezz[oi]|artist[ai]|grupp[oi]|nomi|altr[oiae]|cantanti|cantautor[ei]|dischi|suoni|voci|\
        algo|cosas|canciones|cancion|temas?|artistas?|grupos?|bandas?|nombres|otr[oa]s?|discos|sonidos|voces|\
        chose|choses|musiques?|chansons?|morceaux|morceau|titres?|artistes?|groupes?|noms|autres?|chanteurs|chanteuses|sons|voix|\
        etwas|sachen|musik|lieder|lied|stucke|kunstler|kunstlerinnen|namen|andere[rsn]?|sanger|klange|stimmen|\
        coisas|musicas|cancoes|cancao|faixas?|nomes|outr[oa]s?|cantores|vozes|\
        jazz|rock|pop|soul|funk|blues|folk|metal|rap|hip hop|techno|house|ambient|indie|classica|classical|elettronica|electronic|electronica|reggae|punk|country|disco
        """
    /// A person, a place or a language the speaker does not know is not music they do not know.
    private static let strangers = """
        qualcuno|persona|persone|ragazz[oa]|gente|posto|luogo|citta|lingua|paese|parole|someone|somebody|person|people|stranger|girl|boy|guy|woman|man|place|city|\
        town|language|country|words|feeling|alguien|lugar|ciudad|idioma|lengua|pais|chic[oa]|quelqu un|personne|gens|endroit|ville|langue|pays|fille|garcon|\
        jemand|jemanden|menschen|leute|ort|stadt|sprache|land|madchen|alguem|pessoas?|cidade
        """
    private static let leads = "and|but|e|ed|ma|pero|y|et|mais|und|aber|mas|ok|okay|only|just|solo|soltanto|nur|seulement|so|however|some|altri|altre|others|otros|otras|autres|andere|outros|outras"

    /// Lesser-known music.
    private static let lesser = [
        #"\b(?:lesser|less|little) known\b|\bless (?:famous|popular|mainstream|commercial|obvious)\b|\bnot (?:so |too |very |that |as )?(?:famous|popular|mainstream|well known|obvious|commercial)\b"#,
        #"\b(?:more )?obscure\b|(?<!velvet )\bunderground\b|\bhidden gems?\b|\bdeep cuts?\b|\bunder the radar\b|\bunderrated\b|\boff the beaten\b|\bunsung\b|\bup and coming\b|\bemerging\b|\bnon mainstream\b|\bniche\b"#,
        #"\bmeno (?:famos[oiae]|conosciut[oiae]|not[oiae]|commercial[ei]|popolar[ei]|ovvi[oiae]?|scontat[oiae]|mainstream)\b|\bpoco (?:conosciut[oiae]|not[oiae]|famos[oiae])\b"#,
        #"\bnon (?:cosi |troppo |tanto |molto )?(?:famos[oiae]|conosciut[oiae]|commercial[ei]|scontat[oiae]|mainstream)\b|\bdi nicchia\b|\b(?:gemme|perle) nascoste\b|\bchicche\b|\bemergent[ei]\b"#,
        #"\bmenos (?:conocid|famos|comercial|popular|obvi)\w*|\bpoco (?:conocid|famos)\w*|\bno (?:tan |muy )(?:conocid|famos|comercial)\w*|\bjoyas (?:ocultas|escondidas)\b|\bde nicho\b|\bemergentes\b"#,
        #"\bmoins (?:connu|celebre|commercia|populaire|evident)\w*|\bpeu connu\w*|\bpas (?:si |tres |trop )(?:connu|celebre|commercia)\w*|\bmeconnu\w*|\bpepites?\b|\bconfidentiel\w*|\bde niche\b"#,
        #"\bweniger (?:bekannt|beruhmt|kommerziell|popular|offensichtlich)\w*|\bkaum bekannt\w*|\bnicht (?:so |sehr |allzu )(?:bekannt|beruhmt|kommerziell)\w*|\bgeheimtipps?\b|\bnischen\w*|\babseits des mainstreams?\b|\baufstrebend\w*"#,
        #"\bmenos (?:conhecid|famos|comercia|popular|obvi)\w*|\bpouco (?:conhecid|famos)\w*|\bnao (?:tao |muito )(?:conhecid|famos|comercia)\w*|\b(?:joias|perolas) escondidas\b"#,
        // "Nothing famous", "niente di famoso".
        #"\b(?:nothing|no one|nobody) (?:too |very |that |so )?(?:famous|popular|mainstream|well known|obvious|commercial)\b|\bniente di (?:troppo |cosi )?(?:famoso|conosciuto|commerciale|scontato|mainstream)\b|\bnon famosissim[oiae]\b"#,
        #"\bnada (?:muy |demasiado |muito |tan )?(?:famoso|conocido|comercial|conhecido)\b|\brien de (?:trop |tres )?(?:connu|celebre|commercial)\b|\bnichts (?:zu |allzu )?(?:bekanntes|beruhmtes|kommerzielles)\b"#
    ].joined(separator: "|")
    /// "Unknown" says it of music only next to a word for music: "artisti sconosciuti", never "a uno sconosciuto".
    private static let unknownWord = #"unknown|sconosciut[ie]|desconocid[oa]s|inconnu(?:e)?s|unbekannte[rsn]?|desconhecid[oa]s"#
    private static let famousWord = #"famous|well known|famos[ie]|conosciut[ie]|famos[oa]s|conocid[oa]s|celebres|connus|bekannte[rsn]?|beruhmte[rsn]?|conhecid[oa]s"#
    private static let nouns = """
        artists|bands|names|musicians|singers|songs|tracks|music|gems|stuff|things|artisti|gruppi|nomi|brani|pezzi|cantanti|band|cantautori|musicisti|cose|\
        canzoni|voci|musica|roba|artistas|grupos|bandas|nombres|canciones|temas|cantantes|musicos|cosas|voces|artistes|groupes|noms|morceaux|titres|chansons|\
        chanteurs|musiciens|choses|voix|musique|kunstler|kunstlerinnen|namen|lieder|stucke|sanger|musiker|sachen|stimmen|musik|nomes|cancoes|faixas|cantores|\
        coisas|vozes|musicas
        """

    /// "Something new", "musica nuova": new to the person, unless the message is about what just came out.
    private static let plainlyNew = [
        #"\b(?:something|anything) (?:completely |totally |entirely |really |brand |truly )?new\b|\bnew (?:music|songs|tracks|artists|bands|stuff|things|sounds|names|voices|tunes)\b"#,
        #"\bqualcosa di (?:completamente |davvero |del tutto )?nuovo\b|\bcose nuove\b|\b(?:musica|roba) nuova\b|\b(?:canzoni|voci|band) nuove\b|\b(?:brani|artisti|pezzi|nomi|gruppi|suoni|cantanti|cantautori) nuovi\b"#,
        #"\bnuov[aie] (?:musica|brani|artisti|canzoni|pezzi|nomi|cose|voci|gruppi|suoni|band|cantanti|cantautori)\b"#,
        #"\balgo (?:totalmente |completamente |realmente )?nuevo\b|\bcosas nuevas\b|\bmusica nueva\b|\b(?:canciones|voces|bandas) nuevas\b|\b(?:artistas|temas|grupos|nombres|sonidos|cantantes) nuevos\b"#,
        #"\bnuev[ao]s? (?:musica|canciones|artistas|temas|grupos|cosas|nombres|voces|bandas|sonidos|cantantes)\b"#,
        #"\bquelque chose de (?:completement |vraiment |totalement )?nouveau\b|\bdu nouveau\b|\bnouve(?:aux|lles?|au|l) (?:artistes|morceaux|titres|chansons|musiques?|groupes|noms|sons|voix|choses|chanteurs)\b"#,
        #"\b(?:musiques?|chansons|choses|voix) nouvelles?\b|\b(?:artistes|morceaux|titres|groupes|noms|sons) nouveaux\b"#,
        #"\b(?:etwas|was) (?:ganz |komplett |wirklich |vollig )?neues\b|\bneue[nr]? (?:musik|lieder|songs|kunstler|kunstlerinnen|bands|sachen|namen|stucke|klange|stimmen|sanger)\b"#,
        #"\balgo (?:de )?(?:totalmente |completamente |realmente )?novo\b|\bcoisas novas\b|\bmusicas? novas?\b|\b(?:cancoes|vozes|bandas) novas\b|\b(?:artistas|temas|grupos|nomes|sons|cantores) novos\b"#,
        #"\bnov[ao]s? (?:musicas?|cancoes|artistas|temas|grupos|coisas|nomes|vozes|bandas|sons|cantores)\b"#
    ].joined(separator: "|")
    /// What just came out is another wish: "new releases", "le novità", "uscite di quest'anno".
    private static let recency = [
        #"\breleases?\b|\bnew music friday\b|\breleased\b|\bjust (?:out|dropped)\b|\bout now\b|\blatest\b|\brecent(?:ly)?\b|\bthis (?:year|month|week)\b|\bcharts?\b|\b20[1-9]\d\b"#,
        #"\bnovita\b|\buscit[aeoi]\b|\brecent[ei]\b|\bquest anno\b|\bquesto mese\b|\bquesta settimana\b|\bdel momento\b|\bclassific[ah]e?\b|\bultimissim[ei]\b"#,
        #"\bnovedades\b|\bestrenos?\b|\blanzamientos?\b|\brecien\b|\beste ano\b|\beste mes\b|\brecientes?\b"#,
        #"\bnouveautes?\b|\bsorti(?:e|es|s)?\b|\bvient de sortir\b|\bviennent de sortir\b|\brecent(?:e|es|s)?\b|\bcette annee\b|\bce mois\b"#,
        #"\bneuerscheinung(?:en)?\b|\bneuheiten\b|\berschienen\b|\baktuelle[nrs]?\b|\bdieses jahr\b|\bdiesen monat\b|\bneueste[nrs]?\b"#,
        #"\blancamentos?\b|\bnovidades\b|\brecentes?\b|\beste mes\b|\bacabad[oa]s? de sair\b"#
    ].joined(separator: "|")

    /// Famous music is welcome again.
    private static let famousAgain = [
        #"\b(?:more|most) (?:famous|popular|mainstream|well known|obvious)\b|\bbetter known\b|\b(?:the|some|big|biggest|greatest) (?:hits|classics)\b"#,
        #"\bpiu (?:famos[oiae]|conosciut[oiae]|not[oiae]|popolar[ei]|commercial[ei])\b|\bi classici\b|\bi (?:grandi )?successi\b"#,
        #"\bmas (?:famos|conocid|popular|comercial)\w*|\b(?:los|unos) clasicos\b|\b(?:los )?(?:grandes )?exitos\b"#,
        #"\bplus (?:connu|celebre|populaire|commercia)\w*|\bles classiques\b|\bles (?:grands )?(?:succes|tubes)\b"#,
        #"\b(?:bekanntere|beruhmtere|popularere)[rsn]?\b|\bdie klassiker\b|\bdie (?:gro(?:ss|ß)en |gro(?:ss|ß)ten )?hits\b"#,
        #"\bmais (?:famos|conhecid|popular|comercia)\w*|\bos classicos\b|\bos (?:grandes )?(?:exitos|sucessos)\b"#
    ].joined(separator: "|")
    /// What the person already knows is welcome again.
    private static let knownAgain = [
        #"\bmy (?:usual|favou?rites)\b|\b(?:ones|songs|artists|stuff|things|music|bands) (?:that )?i (?:already )?(?:know|love)\b|\beven if i (?:already )?know\b"#,
        #"\bche (?:gia )?conosco\b|\bi miei (?:preferiti|soliti)\b|\bil mio solito\b|\bmis (?:favorit|preferid)[oa]s\b|\bque (?:ya )?conozco\b"#,
        #"\bmes (?:prefere|favori)\w*|\bque je connais\b|\bmeine (?:lieblings\w*|favoriten)\b|\bdie ich (?:schon |bereits )?kenne\b"#,
        #"\b(?:os )?meus (?:favoritos|preferidos)\b|\bque (?:eu )?(?:ja )?conheco\b"#
    ].joined(separator: "|")

    /// What a message says about music the person does not know. "New" alone never counts: not in
    /// "New Order" or "Brand New", and not when the message is about what was just released.
    static func read(_ prompt: String) -> Reading {
        let written = prompt.split(whereSeparator: \.isWhitespace)
        // "Something New", "Hidden Gems": every word with a capital is a title.
        if written.count >= 2, written.allSatisfy({ $0.first?.isUppercase == true }) { return Reading() }
        let text = CandidateRanker.canonical(prompt)
        guard !text.isEmpty else { return Reading() }
        let words = text.split(separator: " ").count

        let opening = has(#"^(?:(?:\#(leads)) )*(?:\#(unheard))"#, text)
        // After a word for music, or joined on: "più lenti, ma che non conosco".
        let aboutMusic = has(#"\b(?:\#(heads))\b(?: \w+){0,4} (?:\#(unheard))|\b(?:but|ma|pero|mais|aber|mas) (?:\#(unheard))"#, text)
            && !has(#"\b(?:\#(strangers)) (?:\#(unheard))"#, text)
        let obscure = has(lesser, text) || has(#"\b(?:\#(nouns)) (?:\w+ ){0,2}(?:\#(unknownWord))\b|\b(?:\#(unknownWord)) (?:\#(nouns))\b"#, text)
        var unknown = opening || aboutMusic || has(outright, text)
        if !unknown, !obscure, has(plainlyNew, text), !has(recency, text),
           // "New songs by Nina Simone" is about her latest, not about someone unknown.
           prompt.range(of: #"\b(?:by|from|di|dei|degli|della|delle|dello|del|de|des|du|von|vom|do|da|dos|das)\s+\p{Lu}"#, options: .regularExpression) == nil {
            unknown = true
        }
        if obscure { return Reading(wish: .obscure, bare: words <= 2 || opening) }
        let famous = has(famousAgain, text) || has(#"\b(?:\#(nouns)) (?:\w+ )?(?:\#(famousWord))\b|\b(?:\#(famousWord)) (?:\#(nouns))\b"#, text)
        // "Più famosi, ma che non conosco": the famous names come back, the ones they know stay out.
        if unknown { return Reading(wish: .unknown, release: famous, bare: opening) }
        return Reading(release: famous || has(knownAgain, text))
    }

    /// The wish in force after a message, given the one the moment already held.
    static func standing(_ held: NoveltyWish?, after reading: Reading) -> NoveltyWish? {
        if let wish = reading.wish {
            // "Che non conosco" after "meno famosi" keeps the stronger wish, unless famous names are asked for.
            return held == .obscure && !reading.release ? .obscure : wish
        }
        return reading.release ? nil : held
    }
}
