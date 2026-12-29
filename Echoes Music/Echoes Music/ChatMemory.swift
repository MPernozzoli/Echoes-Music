import Foundation

// Per-chat memory: what was proposed, how the listener judged it, the standing
// wishes and a rolling summary. Everything here is bounded because it is stored
// in CloudKit inside the conversation and fed into a small on-device context.

enum SongVerdict: String, Codable, CaseIterable, Sendable {
    case fits
    case doesNotFit = "does_not_fit"

    var weight: Int { self == .fits ? 1 : -1 }
}

/// What playing a proposed song showed, without the listener saying anything. A weak signal,
/// always below an explicit answer: it can lean a ranking, never keep an artist out.
enum ListeningSignal: String, Codable, Sendable {
    /// Left early.
    case skipped
    /// Heard through (`ListeningMeter` has the rule).
    case listened

    /// A song skipped once and heard through another time was listened to.
    static func stronger(_ a: ListeningSignal?, _ b: ListeningSignal?) -> ListeningSignal? {
        a == .listened || b == .listened ? .listened : a ?? b
    }

    static func merged(_ a: [String: ListeningSignal]?, _ b: [String: ListeningSignal]?) -> [String: ListeningSignal]? {
        let all = (a ?? [:]).merging(b ?? [:]) { stronger($0, $1) ?? $0 }
        return all.isEmpty ? nil : all
    }
}

/// Who decided the order of a result.
enum ResultOrdering: String, Codable, Sendable {
    /// Apple Intelligence interpreted the request and chose the artists.
    /// Each artist's recordings come in the catalogue's order.
    case intelligence
    /// Apple Intelligence interpreted the request, the order comes from catalog metadata.
    case metadata
    /// No interpretation happened: keywords and catalog metadata only.
    case keyword
    /// An exact song, artist or album lookup, in catalog order. Also a list shown again on request.
    case catalog
}

/// Why a request produced no result. One per request, rendered inline by the UI.
enum DiscoveryFailure: String, Codable, Sendable {
    case noResults
    /// Everything close enough was already proposed in this chat.
    case nothingNew
    case offline
    case catalogUnavailable
    case modelFailed
    case lyricsNeedIntelligence
    case musicNotAuthorised

    /// The sentence for a request that brought nothing, for callers without the String Catalog.
    /// The page uses `message` in `Wording.swift`; both say the same.
    func message(italian: Bool) -> String {
        switch self {
        case .noResults:
            italian ? "Non ho trovato niente che stia bene con queste parole. Prova a togliere un dettaglio."
                    : "I couldn’t find anything that fits these words. Try leaving out a detail."
        case .nothingNew:
            italian ? "Di così vicini non me ne vengono altri. Cambia una parola e guardo altrove."
                    : "I’ve run out of songs this close. Change a word and I’ll look somewhere else."
        case .offline:
            italian ? "Sei offline: senza connessione non arrivo ad Apple Music."
                    : "You’re offline, and I need a connection to reach Apple Music."
        case .catalogUnavailable:
            italian ? "Apple Music non risponde in questo momento." : "Apple Music isn’t responding right now."
        case .modelFailed:
            italian ? "Questa non l’ho capita bene. Prova a dirmela in un altro modo."
                    : "I didn’t quite get this one. Try saying it another way."
        case .lyricsNeedIntelligence:
            italian ? "Per seguire quello che dicono le canzoni mi serve Apple Intelligence."
                    : "To go by what the songs say, I need Apple Intelligence."
        case .musicNotAuthorised:
            italian ? "Echoes cerca e riproduce i brani su Apple Music. Per farlo ha bisogno del tuo permesso."
                    : "Echoes finds and plays songs on Apple Music. It needs your permission to do so."
        }
    }
}

/// One recording already shown in a chat. `key` identifies the work, so other
/// editions (live, remaster, featured-artist credit) count as the same proposal.
struct ProposedTrack: Codable, Hashable, Sendable {
    let id: String
    let key: String
    let turn: Int
    var verdict: SongVerdict?
    /// What playing it showed. Added later: optional so saved chats still decode.
    var heard: ListeningSignal? = nil

    enum CodingKeys: String, CodingKey {
        case id = "i", key = "k", turn = "t", verdict = "v", heard = "h"
    }

    var artist: String { key.components(separatedBy: "|").first ?? "" }
    var title: String { key.components(separatedBy: "|").dropFirst().joined(separator: " ") }
    var label: String { artist + " – " + title }
}

enum ChatMemoryLimits {
    static let summary = 600
    static let request = 240
    static let requests = 3
    static let constraint = 120
    static let constraints = 8
    static let ledger = 200
}

extension Song {
    /// Credits vary between editions: "Artist", "Artist, Guest", "Artist feat. Guest".
    static func primaryArtistName(_ artist: String) -> String {
        var name = artist
        if let cut = name.range(of: #"(?i)\s*(?:,|\s(?:feat\.?|ft\.|featuring)\s)"#, options: .regularExpression),
           cut.lowerBound != name.startIndex {
            name = String(name[..<cut.lowerBound])
        }
        return name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func primaryArtist(_ artist: String) -> String {
        CandidateRanker.canonical(primaryArtistName(artist))
    }

    static func workKey(artist: String, title: String) -> String {
        let guest = #"(?i)\s*[(\[](?:feat\.?|ft\.?|featuring|with)\s[^()\[\]]*[)\]]\s*$"#
        var base = title
        while true {
            var next = workTitle(base)
            if let range = next.range(of: guest, options: .regularExpression), range.lowerBound != next.startIndex {
                next.removeSubrange(range)
            }
            if next == base { break }
            base = next
        }
        return primaryArtist(artist) + "|" + CandidateRanker.canonical(base)
    }

    var workKey: String { Song.workKey(artist: artist, title: title) }
}

/// Fast membership test for "already proposed", by recording id or by work.
struct ProposalIndex: Sendable {
    var ids: Set<String> = []
    var keys: Set<String> = []
    /// Most recent first, canonical names, no duplicates.
    var artists: [String] = []

    var isEmpty: Bool { ids.isEmpty && keys.isEmpty }

    func contains(id: String, artist: String, title: String) -> Bool {
        ids.contains(id) || keys.contains(Song.workKey(artist: artist, title: title))
    }

    func contains(_ song: Song) -> Bool { contains(id: song.id, artist: song.artist, title: song.title) }

    mutating func insert(_ track: ProposedTrack) {
        ids.insert(track.id)
        keys.insert(track.key)
        if !track.artist.isEmpty, !artists.contains(track.artist) { artists.append(track.artist) }
    }

    func union(_ other: ProposalIndex) -> ProposalIndex {
        var merged = self
        merged.ids.formUnion(other.ids)
        merged.keys.formUnion(other.keys)
        for artist in other.artists where !merged.artists.contains(artist) { merged.artists.append(artist) }
        return merged
    }

    /// Tracks proposed recently in any chat, newest first. Used by Surprise Me.
    static func recent(in threads: [ConversationThread], since: Date, limit: Int = 240) -> ProposalIndex {
        var index = ProposalIndex()
        var count = 0
        let searches = threads.flatMap(\.searches).filter { $0.timestamp >= since }
            .sorted { $0.timestamp > $1.timestamp }
        for search in searches {
            for song in search.songs {
                for item in [song] + (song.alternateVersions ?? []) {
                    guard count < limit else { return index }
                    index.insert(ProposedTrack(id: item.id, key: item.workKey, turn: 0, verdict: nil))
                    count += 1
                }
            }
        }
        return index
    }
}

/// How feedback and memory should move the next ranking. Canonical artist names.
struct FeedbackSteering: Sendable {
    var liked: Set<String> = []
    /// One rejection and no approval: ranked lower.
    var doubted: Set<String> = []
    /// Repeated rejection and no approval: left out unless the listener names the artist.
    var avoided: Set<String> = []
    /// Already familiar artists a surprise should move away from.
    var familiar: Set<String> = []
    /// The person asked for music they do not know: familiar artists are left out, not only ranked
    /// lower, unless the message names them. `.obscure` also puts each artist's biggest songs last.
    var novelty: NoveltyWish? = nil
    /// What a familiar artist loses in the ranking when not left out: 8 in a surprise.
    var familiarPenalty = 8

    /// The wish for unknown music, eased when it leaves too little, so that it never empties a result by
    /// itself. Step 1: artists that only other moments proposed (`elsewhere`) are allowed again.
    /// Step 2 and beyond: the artists the person knows are ranked well below the others, no longer left out.
    func eased(_ step: Int, elsewhere: Set<String>) -> FeedbackSteering {
        var steering = self
        steering.familiar.subtract(elsewhere)
        if step >= 2 {
            steering.novelty = nil
            steering.familiarPenalty = 20
        }
        return steering
    }
    /// Weak, from listening alone, only for artists with no explicit answer in the chat:
    /// a song heard through leans toward the artist.
    var heard: Set<String> = []
    /// Weak: skipped early at least twice and never heard through. Leans away; never excludes.
    var skipped: Set<String> = []

}

extension ConversationMemory {
    static func blank(axes: StandardAxes = .empty) -> ConversationMemory {
        ConversationMemory(threadSummary: "", standardAxes: axes)
    }

    var ledger: [ProposedTrack] { proposed ?? [] }
    var turnCount: Int { turns ?? 0 }
    var hasHistory: Bool { !ledger.isEmpty || !(recentRequests ?? []).isEmpty || !threadSummary.isEmpty }
    var lastRequest: String? { recentRequests?.last }

    var index: ProposalIndex {
        var index = ProposalIndex()
        for track in ledger.reversed() { index.insert(track) }
        return index
    }

    /// The recordings an earlier list consisted of, one per work, in the order they were shown.
    /// Other editions of a work were stored right after it, so the first row of each work is the one shown.
    /// `history` is the chat itself: the latest and the first list are read from it, because the
    /// ledger is bounded and in a long chat no longer holds the first turns. Without it (older
    /// callers, tests) the ledger answers.
    func replayTracks(_ target: ChatRefinement.Replay, history: [SearchRecord] = []) -> [ProposedTrack] {
        func shown(_ search: SearchRecord, turn: Int) -> [ProposedTrack] {
            search.songs.map { ProposedTrack(id: $0.id, key: $0.workKey, turn: turn, verdict: nil) }
        }
        let rows: [ProposedTrack]
        switch target {
        case .liked: rows = liked
        case .previous:
            if let last = history.last(where: { !$0.songs.isEmpty }) {
                rows = shown(last, turn: history.count)
            } else {
                let latest = ledger.map(\.turn).max()
                rows = ledger.filter { $0.turn == latest }
            }
        case .first:
            if let first = history.first(where: { !$0.songs.isEmpty }) {
                rows = shown(first, turn: 1)
            } else {
                let earliest = ledger.map(\.turn).min()
                rows = ledger.filter { $0.turn == earliest }
            }
        }
        var works = Set<String>()
        return Array(rows.filter { works.insert($0.key).inserted }.prefix(12))
    }

    var liked: [ProposedTrack] { ledger.filter { $0.verdict == .fits } }
    var rejected: [ProposedTrack] { ledger.filter { $0.verdict == .doesNotFit } }

    var steering: FeedbackSteering {
        var approvals = [String: Int](), rejections = [String: Int]()
        var works = Set<String>()
        // Editions of one work carry the same verdict: count the work once.
        for track in ledger where !track.artist.isEmpty && works.insert(track.key).inserted {
            if track.verdict == .fits { approvals[track.artist, default: 0] += 1 }
            if track.verdict == .doesNotFit { rejections[track.artist, default: 0] += 1 }
        }
        var steering = FeedbackSteering(liked: Set(approvals.keys))
        for (artist, count) in rejections where approvals[artist] == nil {
            if count >= 2 { steering.avoided.insert(artist) } else { steering.doubted.insert(artist) }
        }
        // Listening counts only where the listener gave no answer about the artist.
        var listens = Set<String>(), skips = [String: Int]()
        works = []
        for track in ledger where !track.artist.isEmpty && track.heard != nil && works.insert(track.key).inserted {
            if track.heard == .listened { listens.insert(track.artist) } else { skips[track.artist, default: 0] += 1 }
        }
        let answered = Set(approvals.keys).union(rejections.keys)
        steering.heard = listens.subtracting(answered)
        steering.skipped = Set(skips.filter { $0.value >= 2 }.keys).subtracting(listens).subtracting(answered)
        return steering
    }

    static func clean(_ text: String, limit: Int) -> String {
        let flat = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        guard flat.count > limit else { return flat }
        return String(flat.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }

    /// Keeps the end of a rolling text, cut on a word boundary.
    static func tail(_ text: String, limit: Int) -> String {
        let flat = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        guard flat.count > limit else { return flat }
        let kept = flat.suffix(limit - 1)
        let start = kept.firstIndex(of: " ").map { kept.index(after: $0) } ?? kept.startIndex
        return "…" + kept[start...]
    }

    /// Adds every recording of `songs` (other editions included) for a turn: the current one unless given.
    mutating func record(_ songs: [Song], feedback: [String: SongVerdict] = [:], listening: [String: ListeningSignal] = [:],
                         turn: Int? = nil) {
        var list = ledger
        var positions = [String: Int]()
        for (offset, track) in list.enumerated() { positions[track.id] = offset }
        for song in songs {
            let verdict = feedback[song.id]
            let heard = ([song] + (song.alternateVersions ?? [])).reduce(nil) { ListeningSignal.stronger($0, listening[$1.id]) }
            for item in [song] + (song.alternateVersions ?? []) {
                if let offset = positions[item.id] {
                    list[offset].verdict = verdict
                    list[offset].heard = heard
                } else {
                    positions[item.id] = list.count
                    list.append(ProposedTrack(id: item.id, key: item.workKey, turn: turn ?? turnCount, verdict: verdict, heard: heard))
                }
            }
        }
        // Verdicts are worth more than old unjudged rows when space runs out.
        if list.count > ChatMemoryLimits.ledger {
            var excess = list.count - ChatMemoryLimits.ledger
            list = list.filter { track in
                guard excess > 0, track.verdict == nil else { return true }
                excess -= 1
                return false
            }
            list = Array(list.suffix(ChatMemoryLimits.ledger))
        }
        proposed = list
    }

    /// The conversation is the source of truth for what was shown and how it was judged: the ledger
    /// is rebuilt from it, each list with the turn it was shown in. A row that no longer fits in
    /// the ledger stays out; it does not come back as if the latest turn had shown it.
    func reconciled(with searches: [SearchRecord]) -> ConversationMemory {
        var memory = self
        memory.turns = max(turnCount, searches.count)
        if !searches.isEmpty { memory.proposed = nil }
        // A list shown again ("play those again") carries no answers of its own:
        // the latest answer given to a recording counts wherever it was shown.
        var verdicts = [String: SongVerdict]()
        var listening = [String: ListeningSignal]()
        for search in searches {
            verdicts.merge(search.feedback ?? [:]) { _, latest in latest }
            listening = ListeningSignal.merged(listening, search.listening) ?? [:]
        }
        for (offset, search) in searches.enumerated() {
            memory.record(search.songs, feedback: verdicts, listening: listening, turn: offset + 1)
        }
        if (memory.recentRequests ?? []).isEmpty, !searches.isEmpty {
            memory.recentRequests = searches.suffix(ChatMemoryLimits.requests)
                .map { Self.clean($0.prompt, limit: ChatMemoryLimits.request) }.filter { !$0.isEmpty }
        }
        return memory.bounded()
    }

    /// Registers the request of a new turn. `request` is the standalone form.
    mutating func note(request: String, refinement: String?, continues: Bool) {
        turns = turnCount + 1
        var requests = recentRequests ?? []
        let entry = Self.clean(request, limit: ChatMemoryLimits.request)
        if !entry.isEmpty { requests.append(entry) }
        var summary = threadSummary
        while requests.count > ChatMemoryLimits.requests {
            // Deterministic rolling summary until the model compacts it.
            summary += (summary.isEmpty ? "" : " · ") + requests.removeFirst()
        }
        recentRequests = requests
        threadSummary = Self.tail(summary, limit: ChatMemoryLimits.summary)
        var wishes = continues ? (constraints ?? []) : []
        if let refinement {
            let wish = Self.clean(refinement, limit: ChatMemoryLimits.constraint)
            if !wish.isEmpty, !wishes.contains(wish) { wishes.append(wish) }
        }
        constraints = wishes.isEmpty ? nil : Array(wishes.suffix(ChatMemoryLimits.constraints))
    }

    func bounded() -> ConversationMemory {
        var memory = self
        memory.threadSummary = Self.tail(threadSummary, limit: ChatMemoryLimits.summary)
        memory.recentRequests = recentRequests.map {
            $0.suffix(ChatMemoryLimits.requests).map { Self.clean($0, limit: ChatMemoryLimits.request) }
        }
        memory.constraints = constraints.map {
            $0.suffix(ChatMemoryLimits.constraints).map { Self.clean($0, limit: ChatMemoryLimits.constraint) }
        }
        if let list = proposed, list.count > ChatMemoryLimits.ledger {
            memory.proposed = Array(list.suffix(ChatMemoryLimits.ledger))
        }
        return memory
    }

    /// Background for the interpreting model. The current message is given separately and wins.
    /// The summary and standing wishes belong to the thread being refined: a new
    /// subject in the same chat keeps only the verdicts and what was already proposed.
    func promptContext(includeSummary: Bool) -> String {
        var lines: [String] = []
        if includeSummary, !threadSummary.isEmpty { lines.append("Summary: " + Self.clean(threadSummary, limit: 360)) }
        if includeSummary, let wishes = constraints, !wishes.isEmpty {
            lines.append("Standing wishes: " + wishes.suffix(4).joined(separator: "; "))
        }
        let approved = liked.suffix(4).map(\.label)
        if !approved.isEmpty { lines.append("Judged a good fit: " + approved.joined(separator: "; ")) }
        let refused = rejected.suffix(4).map(\.label)
        if !refused.isEmpty { lines.append("Judged not fitting: " + refused.joined(separator: "; ")) }
        let shown = index.artists.prefix(10)
        if !shown.isEmpty { lines.append("Artists already proposed: " + shown.joined(separator: ", ")) }
        return lines.joined(separator: "\n")
    }

    /// Input for the background compaction: bounded, newest turns last.
    static func compactionInput(memory: ConversationMemory, searches: [SearchRecord]) -> String {
        var lines: [String] = []
        if !memory.threadSummary.isEmpty {
            lines.append("Summary so far: " + clean(memory.threadSummary, limit: 400))
        }
        for (number, search) in searches.suffix(6).enumerated() {
            var line = "Turn \(number + 1) request: " + clean(search.prompt, limit: 160) + "."
            let verdicts = search.feedback ?? [:]
            func artists(_ verdict: SongVerdict) -> [String] {
                var names: [String] = []
                for song in search.songs where verdicts[song.id] == verdict {
                    let name = clean(Song.primaryArtistName(song.artist), limit: 40)
                    if !names.contains(name) { names.append(name) }
                }
                return names
            }
            // An artist judged both ways says nothing about the artist.
            let good = artists(.fits), bad = artists(.doesNotFit)
            let fits = good.filter { !bad.contains($0) }.prefix(3), misses = bad.filter { !good.contains($0) }.prefix(3)
            if !fits.isEmpty { line += " Verdict: " + fits.joined(separator: ", ") + " fit." }
            if !misses.isEmpty { line += " Verdict: " + misses.joined(separator: ", ") + " did not fit." }
            // Listening is a weaker hint than an answer, and is worded as one. Only artists with no answer.
            let plays = search.listening ?? [:]
            func played(_ signal: ListeningSignal) -> [String] {
                var names: [String] = []
                for song in search.songs where ([song] + (song.alternateVersions ?? [])).contains(where: { plays[$0.id] == signal }) {
                    let name = clean(Song.primaryArtistName(song.artist), limit: 40)
                    if !names.contains(name), !good.contains(name), !bad.contains(name) { names.append(name) }
                }
                return names
            }
            let through = played(.listened), left = played(.skipped).filter { !through.contains($0) }
            if !through.isEmpty { line += " Weak hint: listened through " + through.prefix(3).joined(separator: ", ") + "." }
            if !left.isEmpty { line += " Weak hint: skipped " + left.prefix(3).joined(separator: ", ") + " early." }
            lines.append(line)
        }
        if let wishes = memory.constraints, !wishes.isEmpty {
            lines.append("Standing wishes: " + wishes.joined(separator: "; "))
        }
        return lines.joined(separator: "\n")
    }
}

/// Reading a message in the context of the chat.
enum ChatRefinement {
    private static func matches(_ pattern: String, _ text: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Wording that only makes sense relative to an earlier turn.
    static func isFollowUp(_ prompt: String) -> Bool {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }
        let words = text.split(whereSeparator: \.isWhitespace).count
        if matches(#"^(?:but|and|ok(?:ay)?|ma|però|pero|e|mais|aber|und|y)\b[ ,]"#, text) { return true }
        if words <= 4, matches(#"^(?:in|en|em|auf)\s+\p{L}+[.!]?$"#, text) { return true }
        let comparative = #"\b(?:slower|faster|softer|louder|calmer|darker|lighter|happier|sadder|heavier|quieter|mellower|warmer|brighter|gentler|older|newer|more|less|same|another|others?|different|instead|rather|something else|not (?:this|these|that|those|so)|like (?:this|that|these|those)|as before|più|meno|stess[oaie]|altr[oaie]|divers[oaie]|invece|piuttosto|non (?:quest[oaie]|quell[oaie]|così)|come (?:prima|quest[oaie]|quell[oaie])|di prima|troppo|troppa|más|menos|mism[oa]s?|otr[oa]s?|plus|moins|même|autres?|plutôt|mehr|weniger|gleich|andere[rsn]?|stattdessen|mesm[oa]s?|outr[oa]s?)\b"#
        return matches(comparative, text)
    }

    /// The listener explicitly wants recordings already proposed.
    static func asksForRepeats(_ prompt: String) -> Bool {
        let wish = #"(?:\bagain\b|\bonce more\b|\breplay\b|\bsame (?:songs?|tracks?|ones|list)\b|\balready (?:suggested|proposed|played)\b|\bfrom before\b|\bdi nuovo\b|\bun['’ ]altra volta\b|\briascolt\p{L}*|\bripropon\p{L}*|\brimett\p{L}*|\bripet\p{L}*|\b(?:le|quelle) stesse (?:canzoni|tracce)\b|\b(?:gli|quegli) stessi (?:brani|pezzi)\b|\bquell[ei] di prima\b|\bgià propost\p{L}*|\botra vez\b|\bde nuevo\b|\bencore une fois\b|\bà nouveau\b|\bnoch ?mal\b|\bde novo\b|\boutra vez\b)"#
        guard let range = prompt.range(of: wish, options: [.regularExpression, .caseInsensitive]) else { return false }
        let before = String(prompt[..<range.lowerBound]).lowercased()
        let tail = before.split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "’" }).suffix(4)
        let negations: Set<Substring> = ["no", "not", "non", "don't", "don’t", "never", "mai", "basta", "senza", "without",
                                         "nothing", "niente", "pas", "nicht", "kein", "keine", "não", "nunca", "sin"]
        return tail.allSatisfy { !negations.contains($0) }
    }

    /// Which earlier list a "play those again" message points at.
    enum Replay: Equatable, Sendable {
        /// The songs of the latest result.
        case previous
        /// The songs the listener judged a good fit.
        case liked
        /// The songs of the first result of the chat.
        case first
    }

    // The words a message about an earlier list is made of, in the six languages, without accents.
    // A message counts only when it is made of these words alone: one other word ("Bill Evans",
    // "slower", "jazz") makes it a request of its own.
    private static let replayAgain = ["again", "once more", "one more time", "replay", "repeat",
        "di nuovo", "ancora una volta", "un altra volta", "otra vez", "de nuevo", "una vez mas", "repite", "repiteme",
        "encore une fois", "a nouveau", "de nouveau", "remets", "remets moi", "rejoue", "rejoue moi",
        "noch mal", "nochmal", "noch einmal", "wieder", "erneut", "de novo", "outra vez", "mais uma vez", "repete"]
    private static let replayAgainStems = ["riascolt", "risent", "ripropon", "rimett", "ripet", "rived", "rifa", "reecout", "volver a", "voltar a"]
    private static let replayFirst = ["first", "at the start", "from the start", "the start", "at the beginning", "the beginning",
        "started with", "we started", "la prima", "prime", "primi", "primo", "all inizio", "dell inizio", "dall inizio", "inizio", "iniziali",
        "siamo partiti", "eravamo partiti", "primeras", "primeros", "primera", "primer", "al principio", "del principio", "principio",
        "al comienzo", "comienzo", "empezamos", "premieres", "premiers", "premiere", "premier", "au debut", "du debut", "debut",
        "ersten", "erste", "erster", "erstes", "am anfang", "vom anfang", "anfang", "primeiras", "primeiros", "primeira", "primeiro",
        "no inicio", "do inicio", "inicio", "no comeco", "do comeco", "comecamos"]
    private static let replayPrevious = ["previous", "earlier", "from before", "before", "last", "just now",
        "di prima", "prima", "precedente", "precedenti", "ultimi", "ultime", "ultima", "ultimo", "poco fa",
        "de antes", "antes", "anteriores", "anterior", "ultimas", "ultimos", "precedentes", "precedents", "precedent",
        "dernieres", "derniers", "derniere", "dernier", "d avant", "avant", "tout a l heure",
        "von vorhin", "vorhin", "von vorher", "vorher", "zuvor", "vorherigen", "vorherige", "letzten", "letzte", "von eben"]
    private static let replayLiked = ["liked", "did i like", "loved", "enjoyed", "approved", "favourites", "favorites", "that fit", "which fit", "good fit",
        "sono piaciute", "sono piaciuti", "erano piaciute", "erano piaciuti", "piaciute", "piaciuti", "piacevano", "preferite", "preferiti",
        "adatte", "adatti", "andavano bene", "vanno bene", "approvato", "apprezzato", "gustaron", "gustaban", "favoritas", "favoritos",
        "preferidas", "preferidos", "j ai aime", "j ai aimes", "j ai aimees", "aimes", "aimees", "ont plu", "avaient plu", "preferes", "preferees",
        "gefallen haben", "gefallen", "gefielen", "mochte", "gostei", "gostava"]
    private static let replaySame = ["same", "stesse", "stessi", "stessa", "stesso", "mismas", "mismos", "memes", "dieselben", "gleichen",
        "mesmas", "mesmos"]
    /// One song, not a list: "play that song again", "di nuovo quel brano".
    private static let replaySingular: Set<String> = ["song", "track", "tune", "one", "it", "brano", "canzone", "pezzo", "traccia", "quel", "quella",
        "quello", "cancion", "tema", "pista", "chanson", "morceau", "titre", "lied", "stuck", "cancao", "faixa"]
    private static let replayNegations: Set<String> = ["no", "not", "non", "don", "dont", "never", "mai", "basta", "senza", "without", "nothing",
        "niente", "pas", "nicht", "kein", "keine", "nao", "nunca", "sin", "jamais", "nie"]
    /// "The last songs", "ultimi brani": a noun with nothing that points back is a request for music, not for a list.
    private static let replayNouns: Set<String> = ["songs", "tracks", "tunes", "music", "results", "suggestions", "picks", "canzoni", "brani",
        "pezzi", "tracce", "musiche", "musica", "risultati", "suggerimenti", "scelte", "canciones", "temas", "pistas", "resultados",
        "sugerencias", "chansons", "morceaux", "titres", "resultats", "lieder", "titel", "stucke", "ergebnisse", "vorschlage", "cancoes",
        "musicas", "faixas", "sugestoes"]
    private static let replayArticles: Set<String> = ["the", "a", "an", "some", "of", "il", "lo", "la", "gli", "le", "l", "i", "un", "una", "di",
        "dei", "delle", "degli", "el", "los", "las", "unos", "unas", "de", "les", "des", "du", "der", "die", "das", "os", "as", "e", "and"]
    private static let replayFillers: Set<String> = Set("""
        the a an of in from at to for and ok okay so wait hey please pls can could would will you u me i we us my your them those these ones \
        songs tracks tunes list lists results suggestions picks music which what were was are is did do show give play put tell let hear see \
        listen back go get bring want wanna d ll have had that here up on with just now then well chat conversation suggested proposed played \
        picked gave showed recommended sent mentioned \
        il lo la gli le l un una uno di del della dei degli delle dell da dal dalla dai al alla ai alle agli all con su per e ed ma che mi ti ci \
        vi te ce li quali quale cosa cos com erano era sono hai ha ho avevi avevo abbiamo proposto proposti proposte suggerito suggeriti \
        suggerite consigliato consigliati consigliate dato dati date messo messi messe fatto sentire ascoltare vedere fammi fai puoi potresti \
        vorrei voglio rivoglio mostrami mostra dammi dimmi metti mettimi torna torniamo tornare indietro quelli quelle questi queste quei \
        quegli canzoni brani pezzi tracce musiche musica lista liste elenco elenchi risultati suggerimenti scelte favore grazie dai allora \
        ecco pure anche adesso ora po attimo conversazione sentito ascoltato \
        el los las unos unas de en por para y pero o que cual cuales eran son fueron nos se tu has he habias propuesto propuestas sugerido \
        sugeridas recomendado recomendaste propusiste sugeriste diste pusiste pon ponme dame dime muestrame ensename quiero quisiera puedes \
        podrias volver vuelve volvamos escuchar oir ver aquellas aquellos esas esos estas estos canciones temas pistas listas resultados \
        sugerencias gracias vale conversacion \
        les une des du au aux avec pour et mais ou qui quels quelles etaient etait sont c est ce qu nous m t j je as ai avais avait propose \
        proposes proposees suggere suggeres suggerees donne donnes donnees mis mises montre montrer moi redonne reviens revenir retour peux \
        pourrais veux voudrais ecouter entendre voir celles ceux ces chansons morceaux titres liste listes resultats plait s vous merci \
        discussion \
        der die das den dem des ein eine einen von vom zu zum zur im mit fur und aber oder welche welches waren sind ist mir mich dir du \
        ich wir hast hattest habe vorgeschlagen empfohlen gezeigt gegeben gespielt zeig zeige gib spiel spiele sag kannst konntest will \
        zuruck horen sehen diese jene lieder titel stucke listen ergebnisse vorschlage bitte danke mal noch \
        os as um uma do dos das na nas em com mas quais eram sao foram mim voce tinhas tinha proposto propostas deste puseste da diz poe \
        toca queria podes pode voltar volta ouvir aquelas aqueles essas esses estes cancoes musicas faixas sugestoes obrigado obrigada conversa
        """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

    /// The listener wants an earlier list back, not a new search that may repeat songs: "play those
    /// again", "which were the first ones?", "quali erano i primi?". Nil when the message asks for
    /// anything else, names something to hear ("play Bill Evans again") or is about one song.
    static func replayTarget(_ prompt: String) -> Replay? {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let written = trimmed.split(whereSeparator: \.isWhitespace)
        // "Di Nuovo", "The Beginning": every word with a capital is a title.
        if written.count >= 2, written.allSatisfy({ $0.first?.isUppercase == true }) { return nil }
        let words = CandidateRanker.canonical(trimmed).components(separatedBy: " ").filter { !$0.isEmpty }
        guard !words.isEmpty, words.count <= 12 else { return nil }
        for (offset, word) in words.enumerated() where replayNegations.contains(word) {
            // Portuguese "no início" is "at the start".
            if word == "no", offset + 1 < words.count, ["inicio", "comeco", "principio"].contains(words[offset + 1]) { continue }
            return nil
        }
        if !replaySingular.isDisjoint(with: words) { return nil }
        var text = " " + words.joined(separator: " ") + " "
        // Longest phrases first, so "di prima" is taken before "prima" and "la prima" before both.
        func take(_ phrases: [String]) -> Bool {
            var found = false
            for phrase in phrases.sorted(by: { $0.count > $1.count }) where text.contains(" " + phrase + " ") {
                text = text.replacingOccurrences(of: " " + phrase + " ", with: "  ")
                found = true
            }
            return found
        }
        let liked = take(replayLiked)
        let first = take(replayFirst)
        let previous = take(replayPrevious)
        var again = take(replayAgain)
        let same = take(replaySame)
        var rest: [String] = []
        for word in text.split(separator: " ").map(String.init) {
            if replayAgainStems.contains(where: { word.hasPrefix($0) }) { again = true } else { rest.append(word) }
        }
        guard liked || first || previous || again || same, rest.allSatisfy(replayFillers.contains) else { return nil }
        if !liked, !again, !same, rest.contains(where: replayNouns.contains),
           rest.allSatisfy({ replayNouns.contains($0) || replayArticles.contains($0) }),
           !["from before", "di prima", "de antes", "d avant", "von vorhin", "von vorher"].contains(where: { (" " + words.joined(separator: " ") + " ").contains(" " + $0 + " ") }) {
            return nil
        }
        return liked ? .liked : first ? .first : .previous
    }

    /// Model-free merge of a follow-up with the request it refines.
    static func compose(previous: String, current: String) -> String {
        let latest = ConversationMemory.clean(current, limit: ChatMemoryLimits.request)
        let room = ChatMemoryLimits.request - latest.count - 2
        guard room > 12 else { return latest }
        var base = ConversationMemory.clean(previous, limit: room)
        while let last = base.last, ".!?,;… ".contains(last) { base.removeLast() }
        return base.isEmpty ? latest : base + ". " + latest
    }
}
