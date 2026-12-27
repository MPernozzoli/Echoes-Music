import Foundation

// Pure merge rules for what the user owns: chats, kept songs, plays, taste and settings.
// Every function gives the same result whichever device runs it, in either order, and
// merging twice changes nothing: that is what makes devices settle instead of
// overwriting each other. No storage or CloudKit here, see `NativePersistence`.

/// Where a kept song came from.
struct MomentReference: Codable, Hashable, Sendable {
    let conversationID: String
    let searchID: String
    /// The phrase written in that moment.
    let phrase: String
}

/// A favourite with the time and the moment it was kept.
struct KeptSong: Codable, Hashable, Identifiable {
    var song: Song
    var keptAt: Date
    var origin: MomentReference? = nil

    var id: String { song.id }

    init(song: Song, keptAt: Date, origin: MomentReference? = nil) {
        self.song = song; self.keptAt = keptAt; self.origin = origin
    }

    private enum CodingKeys: String, CodingKey { case keptAt, origin }

    // Stored as the song with two more keys: earlier versions still read it as a plain song.
    init(from decoder: Decoder) throws {
        song = try Song(from: decoder)
        let container = try decoder.container(keyedBy: CodingKeys.self)
        keptAt = (try? container.decodeIfPresent(Date.self, forKey: .keptAt)) ?? .distantPast
        origin = try? container.decodeIfPresent(MomentReference.self, forKey: .origin)
    }

    func encode(to encoder: Encoder) throws {
        try song.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(keptAt, forKey: .keptAt)
        try container.encodeIfPresent(origin, forKey: .origin)
    }
}

/// What the user deleted and when. A deletion always beats a copy that is not newer.
struct Deletions: Hashable {
    static let limit = 1_000
    static let lifetime: TimeInterval = 365 * 86_400

    /// Keys: `conversation|<id>`, `favorite|<song id>`, `favorites`, `listens`.
    var stamps: [String: Date] = [:]

    static func conversation(_ id: String) -> String { "conversation|" + id }
    static func favorite(_ id: String) -> String { "favorite|" + id }
    static let allFavorites = "favorites"
    static let allListens = "listens"

    subscript(_ key: String) -> Date? { stamps[key] }

    mutating func mark(_ key: String, at date: Date) { stamps[key] = max(stamps[key] ?? .distantPast, date) }

    func favorite(_ id: String) -> Date? {
        [stamps[Self.favorite(id)], stamps[Self.allFavorites]].compactMap { $0 }.max()
    }

    func merged(with other: Deletions) -> Deletions {
        Deletions(stamps: stamps.merging(other.stamps) { max($0, $1) })
    }

    func bounded(now: Date) -> Deletions {
        let kept = stamps.filter { !$0.key.contains("|") || now.timeIntervalSince($0.value) < Self.lifetime }
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(Self.limit)
        return Deletions(stamps: Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) }))
    }
}

struct SyncSnapshot: Hashable {
    var conversations: [ConversationThread] = []
    var kept: [KeptSong] = []
    var listens: [ListenEntry] = []
    var taste: UserTasteProfile? = nil
    var settings: UserSettingsRecord? = nil
    var deletions = Deletions()
}

enum SyncCoder {
    // Sorted keys: the same value always gives the same bytes, so an unchanged record is never uploaded.
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    /// The value as another device would read it. Stored dates have whole seconds.
    static func normalised<T: Codable>(_ value: T) -> T {
        guard let data = try? encoder.encode(value) else { return value }
        return (try? decoder.decode(T.self, from: data)) ?? value
    }

    /// Arbitrary but identical choice on every device when nothing else tells two copies apart.
    static func preferred<T: Encodable>(_ a: T, _ b: T) -> T {
        guard let first = try? encoder.encode(a), let second = try? encoder.encode(b) else { return a }
        return second.lexicographicallyPrecedes(first) ? a : b
    }
}

enum SyncMerge {
    static let listenLimit = 150

    static func snapshot(_ a: SyncSnapshot, _ b: SyncSnapshot, now: Date = Date()) -> SyncSnapshot {
        let deletions = a.deletions.merged(with: b.deletions).bounded(now: now)
        let settings = newest(a.settings, b.settings)
        return SyncSnapshot(
            conversations: conversations(a.conversations, b.conversations, deletions: deletions),
            kept: kept(a.kept, b.kept, deletions: deletions),
            listens: listens(a.listens, b.listens, deletions: deletions),
            taste: taste(a.taste, b.taste, settings: settings, now: now),
            settings: settings,
            deletions: deletions)
    }

    // MARK: Chats

    static func conversations(_ a: [ConversationThread], _ b: [ConversationThread], deletions: Deletions) -> [ConversationThread] {
        var threads = [String: ConversationThread]()
        for thread in a + b {
            guard let alive = surviving(thread, deletedAt: deletions[Deletions.conversation(thread.id)]) else { continue }
            threads[thread.id] = threads[thread.id].map { conversation($0, alive) } ?? alive
        }
        return threads.values.sorted { $0.updatedAt == $1.updatedAt ? $0.id < $1.id : $0.updatedAt > $1.updatedAt }
    }

    /// Nil for a blank chat and for a deleted one. Turns written after the deletion, on a device
    /// that did not know about it yet, are the only part that stays.
    static func surviving(_ thread: ConversationThread, deletedAt: Date?) -> ConversationThread? {
        guard !thread.searches.isEmpty else { return nil }
        guard let deletedAt else { return thread }
        let later = thread.searches.filter { $0.timestamp > deletedAt }
        if later.isEmpty { return nil }
        if later.count == thread.searches.count { return thread }
        var rest = thread
        rest.searches = later
        rest.conversationMemory = ConversationMemory.blank().reconciled(with: later)
        return rest
    }

    static func conversation(_ first: ConversationThread, _ second: ConversationThread) -> ConversationThread {
        if first == second { return first }
        let a = SyncCoder.normalised(first), b = SyncCoder.normalised(second)
        if a == b { return first }
        let newer = a.updatedAt == b.updatedAt ? SyncCoder.preferred(a, b) : a.updatedAt > b.updatedAt ? a : b
        var merged = newer
        let titleA = a.titleUpdatedAt ?? .distantPast, titleB = b.titleUpdatedAt ?? .distantPast
        if titleA != titleB {
            let named = titleA > titleB ? a : b
            merged.title = named.title
            merged.titleUpdatedAt = named.titleUpdatedAt
        }
        var searches = [String: SearchRecord]()
        for item in a.searches + b.searches { searches[item.id] = searches[item.id].map { search($0, item) } ?? item }
        merged.searches = searches.values.sorted { $0.timestamp == $1.timestamp ? $0.id < $1.id : $0.timestamp < $1.timestamp }
        // One memory continues; the turns only the other side had are added back from the chat itself.
        let memory: ConversationMemory?
        if let x = a.conversationMemory, let y = b.conversationMemory {
            let left = (x.turnCount, x.summarizedTurns ?? 0), right = (y.turnCount, y.summarizedTurns ?? 0)
            memory = left == right ? (a.updatedAt == b.updatedAt ? SyncCoder.preferred(x, y) : newer.conversationMemory)
                : left > right ? x : y
        } else {
            memory = a.conversationMemory ?? b.conversationMemory
        }
        merged.conversationMemory = memory?.reconciled(with: merged.searches)
        return merged
    }

    static func search(_ a: SearchRecord, _ b: SearchRecord) -> SearchRecord {
        if a == b { return a }
        var merged = SyncCoder.preferred(a, b)
        let datesA = a.feedbackDates ?? [:], datesB = b.feedbackDates ?? [:]
        var answers = [String: SongVerdict]()
        for id in Set(datesA.keys).union(datesB.keys).union((a.feedback ?? [:]).keys).union((b.feedback ?? [:]).keys) {
            let mine = a.feedback?[id], theirs = b.feedback?[id]
            let when = datesA[id] ?? .distantPast, other = datesB[id] ?? .distantPast
            if when == other { answers[id] = [mine, theirs].compactMap { $0 }.max { $0.rawValue < $1.rawValue } }
            else { answers[id] = when > other ? mine : theirs }
        }
        let dates = datesA.merging(datesB) { max($0, $1) }
        merged.feedback = answers.isEmpty ? nil : answers
        merged.feedbackDates = dates.isEmpty ? nil : dates
        // The edition of a row: the newest pick wins, and putting the row's own recording back is a pick too.
        // Picks from before the dates existed count as oldest; between two of those, a pick beats none.
        let pickedA = a.chosenVersionDates ?? [:], pickedB = b.chosenVersionDates ?? [:]
        var editions = [String: String]()
        for id in Set(pickedA.keys).union(pickedB.keys).union((a.chosenVersions ?? [:]).keys).union((b.chosenVersions ?? [:]).keys) {
            let mine = a.chosenVersions?[id], theirs = b.chosenVersions?[id]
            let when = pickedA[id] ?? .distantPast, other = pickedB[id] ?? .distantPast
            if when == other { editions[id] = [mine, theirs].compactMap { $0 }.max() }
            else { editions[id] = when > other ? mine : theirs }
        }
        let picked = pickedA.merging(pickedB) { max($0, $1) }
        merged.chosenVersions = editions.isEmpty ? nil : editions
        merged.chosenVersionDates = picked.isEmpty ? nil : picked
        // Plays are united; a song heard through on one device stays heard through.
        merged.listening = ListeningSignal.merged(a.listening, b.listening)
        return merged
    }

    // MARK: Kept songs and plays

    static func kept(_ a: [KeptSong], _ b: [KeptSong], deletions: Deletions) -> [KeptSong] {
        var songs = [String: KeptSong]()
        for item in a + b {
            if let gone = deletions.favorite(item.id), item.keptAt <= gone { continue }
            guard let known = songs[item.id] else { songs[item.id] = item; continue }
            if known == item { continue }
            let x = SyncCoder.normalised(known), y = SyncCoder.normalised(item)
            var chosen = x.keptAt == y.keptAt ? SyncCoder.preferred(x, y) : x.keptAt > y.keptAt ? x : y
            chosen.origin = chosen.origin ?? x.origin ?? y.origin
            songs[item.id] = chosen
        }
        return songs.values.sorted { $0.keptAt == $1.keptAt ? $0.id < $1.id : $0.keptAt > $1.keptAt }
    }

    static func listens(_ a: [ListenEntry], _ b: [ListenEntry], deletions: Deletions) -> [ListenEntry] {
        let cleared = deletions[Deletions.allListens] ?? .distantPast
        var entries = [String: ListenEntry]()
        for item in a + b where item.listenedAt > cleared && entries[item.id] == nil { entries[item.id] = item }
        return Array(entries.values.sorted {
            $0.listenedAt == $1.listenedAt ? $0.id < $1.id : $0.listenedAt > $1.listenedAt
        }.prefix(listenLimit))
    }

    // MARK: Settings and taste

    static func newest(_ a: UserSettingsRecord?, _ b: UserSettingsRecord?) -> UserSettingsRecord? {
        guard let a, let b else { return a ?? b }
        if a == b { return a }
        let x = SyncCoder.normalised(a), y = SyncCoder.normalised(b)
        let left = x.updatedAt ?? .distantPast, right = y.updatedAt ?? .distantPast
        return left == right ? SyncCoder.preferred(x, y) : left > right ? x : y
    }

    static func taste(_ a: UserTasteProfile?, _ b: UserTasteProfile?, settings: UserSettingsRecord?, now: Date = Date()) -> UserTasteProfile? {
        guard let a, let b else { return a ?? b }
        if a == b { return a }
        let x = SyncCoder.normalised(a), y = SyncCoder.normalised(b)
        let left = x.updatedAt ?? .distantPast, right = y.updatedAt ?? .distantPast
        var merged = left == right ? SyncCoder.preferred(x, y) : left > right ? x : y
        if let mine = x.memory, let theirs = y.memory { merged.memory = mine.merged(with: theirs, now: now) }
        else { merged.memory = x.memory ?? y.memory }
        if let cleared = merged.memory?.clearedAt, (merged.updatedAt ?? .distantPast) < cleared {
            merged = UserTasteProfile(globalSummary: "", userStandardAxes: .empty, genreAffinityTags: [],
                                      preferredLanguages: [], memory: merged.memory, updatedAt: merged.updatedAt)
        }
        // Turning the listening history off removes what was imported, on every device.
        if settings?.useAppleMusicHistory == false { merged.memory?.remove(source: .appleMusic) }
        return merged
    }
}
