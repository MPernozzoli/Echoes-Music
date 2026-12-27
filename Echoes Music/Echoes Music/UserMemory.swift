import Foundation

/// One played or owned recording, reduced to what the memory may keep.
struct ListeningSample: Sendable, Hashable {
    let artist: String
    let genres: [String]
    let year: Int?
    var plays: Int = 1
}

/// Shared memory of all chats: musical preferences only, never personal attributes.
/// It stays on device and in the user's private iCloud; nothing here goes to analytics.
///
/// Entries are additive and timestamped, one per (kind, source, name), so two
/// devices can merge them entry by entry (`merged(with:)`) instead of
/// overwriting one opaque blob. Weights are signed, capped and decay with age.
struct UserMemory: Codable, Hashable {
    struct Entry: Codable, Hashable, Identifiable {
        enum Kind: String, Codable, CaseIterable, Sendable {
            case artist, genre, era, language, mood, request
        }
        enum Source: String, Codable, CaseIterable, Sendable {
            /// "Fits" / "doesn't fit" answers.
            case feedback
            case kept
            /// Played inside Echoes.
            case played
            case skipped
            /// What the person asked for.
            case asked
            /// Apple Music library analysis.
            case library
            /// Recently played in Apple Music, outside Echoes.
            case appleMusic

            var halfLifeDays: Double {
                switch self {
                case .feedback, .kept, .library: 120
                case .played, .skipped, .asked, .appleMusic: 45
                }
            }
        }

        var kind: Kind
        var source: Source
        var name: String
        var weight: Double
        var updatedAt: Date

        enum CodingKeys: String, CodingKey {
            case kind = "k", source = "s", name = "n", weight = "w", updatedAt = "d"
        }

        var id: String { kind.rawValue + "|" + source.rawValue + "|" + CandidateRanker.canonical(name) }

        func effective(at now: Date) -> Double {
            let days = max(0, now.timeIntervalSince(updatedAt) / 86_400)
            return weight * pow(0.5, days / source.halfLifeDays)
        }
    }

    enum Limits {
        static let weight = 6.0
        static let negligible = 0.05
        static let summary = 420
        static let name = 60
        static func entries(_ kind: Entry.Kind) -> Int {
            switch kind {
            case .artist: 120
            case .genre: 50
            case .mood: 30
            case .era, .language: 12
            case .request: 14
            }
        }
    }

    var entries: [Entry] = []
    /// Written by the on-device model in the background; `fallbackSummary` until then.
    var summary: String? = nil
    var summaryUpdatedAt: Date? = nil
    var libraryAnalysedAt: Date? = nil
    var librarySongCount: Int? = nil
    var historyImportedAt: Date? = nil
    /// Entries older than this were cleared by the user and must not come back in a merge.
    var clearedAt: Date? = nil
    /// Entries taken back (an undone answer, a song no longer kept), by entry id, so another
    /// device's copy cannot bring them back. Bounded in `compact`.
    var removed: [String: Date]? = nil

    init() {}

    private struct Lossy: Decodable {
        let value: Entry?
        init(from decoder: Decoder) throws { value = try? Entry(from: decoder) }
    }

    enum CodingKeys: String, CodingKey {
        case entries, summary, summaryUpdatedAt, libraryAnalysedAt, librarySongCount, historyImportedAt, clearedAt, removed
    }

    // A kind or source added by a newer version must not make the whole profile undecodable.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        entries = ((try? container.decode([Lossy].self, forKey: .entries)) ?? []).compactMap(\.value)
        summary = try? container.decodeIfPresent(String.self, forKey: .summary)
        summaryUpdatedAt = try? container.decodeIfPresent(Date.self, forKey: .summaryUpdatedAt)
        libraryAnalysedAt = try? container.decodeIfPresent(Date.self, forKey: .libraryAnalysedAt)
        librarySongCount = try? container.decodeIfPresent(Int.self, forKey: .librarySongCount)
        historyImportedAt = try? container.decodeIfPresent(Date.self, forKey: .historyImportedAt)
        clearedAt = try? container.decodeIfPresent(Date.self, forKey: .clearedAt)
        removed = try? container.decodeIfPresent([String: Date].self, forKey: .removed)
    }

    var isEmpty: Bool { entries.isEmpty && (summary ?? "").isEmpty }

    // MARK: Reading

    /// Decayed weight of one name, all sources together, capped.
    func weight(_ kind: Entry.Kind, _ name: String, now: Date = Date()) -> Double {
        let key = CandidateRanker.canonical(name)
        let total = entries.filter { $0.kind == kind && CandidateRanker.canonical($0.name) == key }
            .reduce(0) { $0 + $1.effective(at: now) }
        return min(max(total, -Limits.weight), Limits.weight)
    }

    /// Names of a kind with their combined decayed weight, strongest first.
    /// `positive` false returns what did not land, most negative first.
    func ranked(_ kind: Entry.Kind, positive: Bool = true, now: Date = Date()) -> [(name: String, weight: Double)] {
        var totals = [String: Double](), names = [String: String]()
        for entry in entries where entry.kind == kind {
            let key = CandidateRanker.canonical(entry.name)
            totals[key, default: 0] += entry.effective(at: now)
            if names[key] == nil { names[key] = entry.name }
        }
        return totals.compactMap { key, value -> (name: String, weight: Double)? in
            let capped = min(max(value, -Limits.weight), Limits.weight)
            guard positive ? capped >= 0.2 : capped <= -0.2 else { return nil }
            return (names[key] ?? key, capped)
        }.sorted { abs($0.weight) == abs($1.weight) ? $0.name < $1.name : abs($0.weight) > abs($1.weight) }
    }

    /// Artists rejected often enough that a surprise must stay away from them.
    func avoidedArtists(now: Date = Date()) -> [String] {
        ranked(.artist, positive: false, now: now).filter { $0.weight <= -1.5 }.map(\.name)
    }

    /// Facts only, for the interpreting model: a few genres and artist names, never the raw history.
    func promptSummary(now: Date = Date()) -> String {
        var parts: [String] = []
        let genres = ranked(.genre, now: now).prefix(4).map(\.name)
        if !genres.isEmpty { parts.append("Usually enjoys: " + genres.joined(separator: ", ") + ".") }
        let artists = ranked(.artist, now: now).prefix(4).map(\.name)
        if !artists.isEmpty { parts.append("Artists that landed: " + artists.joined(separator: ", ") + ".") }
        let eras = ranked(.era, now: now).prefix(2).map(\.name)
        if !eras.isEmpty { parts.append("Eras: " + eras.joined(separator: ", ") + ".") }
        let misses = ranked(.genre, positive: false, now: now).prefix(2).map(\.name)
            + ranked(.artist, positive: false, now: now).prefix(2).map(\.name)
        if !misses.isEmpty { parts.append("Rarely fits: " + misses.joined(separator: ", ") + ".") }
        return ConversationMemory.clean(parts.joined(separator: " "), limit: 320)
    }

    /// Deterministic written summary, used until the model has written one and when it cannot.
    func fallbackSummary(now: Date = Date()) -> String {
        var parts: [String] = []
        let kinds = ranked(.request, now: now).prefix(2).map(\.name)
        if !kinds.isEmpty { parts.append("Often asks by: " + kinds.joined(separator: ", ") + ".") }
        let moods = ranked(.mood, now: now).prefix(3).map(\.name)
        if !moods.isEmpty { parts.append("Moods that landed: " + moods.joined(separator: ", ") + ".") }
        let languages = ranked(.language, now: now).prefix(2).map(\.name)
        if !languages.isEmpty { parts.append("Sung languages asked for: " + languages.joined(separator: ", ") + ".") }
        let digest = promptSummary(now: now)
        if !digest.isEmpty { parts.append(digest) }
        return ConversationMemory.clean(parts.joined(separator: " "), limit: Limits.summary)
    }

    var writtenSummary: String {
        let text = summary ?? ""
        return text.isEmpty ? fallbackSummary() : text
    }

    // MARK: Writing

    /// Adds `delta` to one entry after decaying what was there. Bounded in weight and count.
    mutating func add(_ kind: Entry.Kind, _ rawName: String, source: Entry.Source, delta: Double, now: Date = Date()) {
        let name = ConversationMemory.clean(rawName, limit: Limits.name)
        guard !CandidateRanker.canonical(name).isEmpty, delta != 0 else { return }
        let probe = Entry(kind: kind, source: source, name: name, weight: 0, updatedAt: now)
        if let position = entries.firstIndex(where: { $0.id == probe.id }) {
            let value = min(max(entries[position].effective(at: now) + delta, -Limits.weight), Limits.weight)
            if abs(value) < Limits.negligible {
                // Stored dates have whole seconds: always later than what is being taken back.
                removed = (removed ?? [:]).merging([probe.id: max(now, entries[position].updatedAt.addingTimeInterval(1))]) { max($0, $1) }
                entries.remove(at: position)
            } else {
                entries[position].weight = value
                entries[position].updatedAt = now
            }
        } else {
            var entry = probe
            if let gone = removed?[probe.id] {
                entry.updatedAt = max(now, gone.addingTimeInterval(1))
                removed?[probe.id] = nil
            }
            entry.weight = min(max(delta, -Limits.weight), Limits.weight)
            entries.append(entry)
        }
        trim(kind, now: now)
    }

    private mutating func trim(_ kind: Entry.Kind, now: Date) {
        let limit = Limits.entries(kind)
        guard entries.filter({ $0.kind == kind }).count > limit else { return }
        let keep = Set(entries.filter { $0.kind == kind }
            .sorted { abs($0.effective(at: now)) > abs($1.effective(at: now)) }
            .prefix(limit).map(\.id))
        entries.removeAll { $0.kind == kind && !keep.contains($0.id) }
    }

    /// Drops what has decayed to nothing and enforces every bound.
    mutating func compact(now: Date = Date()) {
        entries.removeAll { abs($0.effective(at: now)) < Limits.negligible }
        for kind in Entry.Kind.allCases { trim(kind, now: now) }
        if let marks = removed {
            let recent = marks.filter { now.timeIntervalSince($0.value) < 120 * 86_400 }
                .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(150)
            removed = recent.isEmpty ? nil : Dictionary(uniqueKeysWithValues: recent.map { ($0.key, $0.value) })
        }
        if let text = summary { summary = ConversationMemory.clean(text, limit: Limits.summary) }
    }

    private static func era(_ year: Int?) -> String? {
        guard let year, year >= 1900, year <= 2100 else { return nil }
        return "\(year / 10 * 10)s"
    }

    private mutating func note(_ song: Song, source: Entry.Source, artist: Double, genre: Double, era: Double, now: Date) {
        add(.artist, Song.primaryArtistName(song.artist), source: source, delta: artist, now: now)
        for tag in song.emotionalTags.prefix(2) where tag != "Music" {
            add(.genre, tag, source: source, delta: genre, now: now)
        }
        if let decade = Self.era(song.releaseYear) { add(.era, decade, source: source, delta: era, now: now) }
    }

    /// What kind of request was made. `kind` is a fixed category, never the words.
    mutating func noteRequest(kind: String, genres: [String], eras: [String], languages: [String], now: Date = Date()) {
        add(.request, kind, source: .asked, delta: 1, now: now)
        for genre in genres.prefix(3) { add(.genre, genre, source: .asked, delta: 0.4, now: now) }
        for era in eras.prefix(2) { add(.era, era, source: .asked, delta: 0.4, now: now) }
        for language in languages.prefix(2) { add(.language, language, source: .asked, delta: 0.5, now: now) }
    }

    /// A verdict changed from `old` to `new`. Clearing it undoes its contribution.
    mutating func noteVerdict(from old: SongVerdict?, to new: SongVerdict?, song: Song, mood: String, now: Date = Date()) {
        let delta = Double((new?.weight ?? 0) - (old?.weight ?? 0))
        guard delta != 0 else { return }
        note(song, source: .feedback, artist: 2 * delta, genre: 1.2 * delta, era: 0.5 * delta, now: now)
        if !mood.isEmpty { add(.mood, mood, source: .feedback, delta: 0.5 * delta, now: now) }
    }

    mutating func noteKept(_ song: Song, added: Bool, now: Date = Date()) {
        let sign = added ? 1.0 : -1.0
        note(song, source: .kept, artist: 1.5 * sign, genre: 0.8 * sign, era: 0.4 * sign, now: now)
    }

    /// Bounded digest of a set of recordings: top artists, genres and eras, scaled to `peak`.
    static func digest(_ samples: [ListeningSample], source: Entry.Source, peak: Double,
                       artists: Int, genres: Int, eras: Int, now: Date) -> [Entry] {
        var tables: [Entry.Kind: [String: Double]] = [:]
        var names = [String: String]()
        func count(_ kind: Entry.Kind, _ raw: String, _ amount: Double) {
            let name = ConversationMemory.clean(raw, limit: Limits.name)
            let key = CandidateRanker.canonical(name)
            guard !key.isEmpty else { return }
            tables[kind, default: [:]][key, default: 0] += amount
            if names[kind.rawValue + key] == nil { names[kind.rawValue + key] = name }
        }
        for sample in samples {
            let amount = 1 + log2(1 + Double(max(0, sample.plays)))
            count(.artist, Song.primaryArtistName(sample.artist), amount)
            for genre in sample.genres.prefix(2) where genre != "Music" { count(.genre, genre, amount) }
            if let decade = era(sample.year) { count(.era, decade, amount) }
        }
        var result: [Entry] = []
        for (kind, limit) in [(Entry.Kind.artist, artists), (.genre, genres), (.era, eras)] {
            let table = tables[kind] ?? [:]
            guard let top = table.values.max(), top > 0 else { continue }
            let ordered = table.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(limit)
            for (key, value) in ordered {
                result.append(Entry(kind: kind, source: source, name: names[kind.rawValue + key] ?? key,
                                    weight: max(0.3, peak * value / top), updatedAt: now))
            }
        }
        return result
    }

    /// Replaces the library digest with a fresh analysis.
    mutating func foldLibrary(_ samples: [ListeningSample], now: Date = Date()) {
        entries.removeAll { $0.source == .library }
        entries += Self.digest(samples, source: .library, peak: 3, artists: 20, genres: 10, eras: 5, now: now)
        libraryAnalysedAt = now
        librarySongCount = samples.count
        compact(now: now)
    }

    /// Replaces what was imported from the Apple Music listening history.
    mutating func foldHistory(_ samples: [ListeningSample], now: Date = Date()) {
        entries.removeAll { $0.source == .appleMusic }
        entries += Self.digest(samples, source: .appleMusic, peak: 2, artists: 12, genres: 6, eras: 3, now: now)
        historyImportedAt = now
        compact(now: now)
    }

    /// Removes everything that came from one source, e.g. when the history setting is turned off.
    mutating func remove(source: Entry.Source) {
        entries.removeAll { $0.source == source }
        if source == .appleMusic { historyImportedAt = nil }
        if source == .library { libraryAnalysedAt = nil; librarySongCount = nil }
    }

    /// Empties the memory and remembers when, so a later merge cannot bring old entries back.
    mutating func clear(now: Date = Date()) {
        self = UserMemory()
        clearedAt = now
    }

    // MARK: Merging

    /// Entry-by-entry merge of two copies (two devices): the newer entry wins,
    /// anything older than the latest clear is dropped, bounds are enforced.
    func merged(with other: UserMemory, now: Date = Date()) -> UserMemory {
        var result = UserMemory()
        let cleared = [clearedAt, other.clearedAt].compactMap { $0 }.max()
        result.clearedAt = cleared
        let gone = (removed ?? [:]).merging(other.removed ?? [:]) { max($0, $1) }
        result.removed = gone.isEmpty ? nil : gone
        // A new library or history import replaces the previous one instead of adding to it.
        let imported: [Entry.Source: Date] = [
            .library: [libraryAnalysedAt, other.libraryAnalysedAt].compactMap { $0 }.max(),
            .appleMusic: [historyImportedAt, other.historyImportedAt].compactMap { $0 }.max()
        ].compactMapValues { $0 }
        var latest = [String: Entry]()
        var order: [String] = []
        for entry in entries + other.entries {
            if let cleared, entry.updatedAt <= cleared { continue }
            if let mark = gone[entry.id], entry.updatedAt < mark { continue }
            if let date = imported[entry.source], entry.updatedAt < date { continue }
            if let existing = latest[entry.id] {
                // Ties are broken by value, so both devices settle on the same entry.
                if (entry.updatedAt, entry.weight, entry.name) > (existing.updatedAt, existing.weight, existing.name) {
                    latest[entry.id] = entry
                }
            } else {
                latest[entry.id] = entry
                order.append(entry.id)
            }
        }
        result.entries = order.sorted().compactMap { latest[$0] }
        func newer(_ mine: Date?, _ theirs: Date?) -> Bool { (mine ?? .distantPast) >= (theirs ?? .distantPast) }
        let source = summaryUpdatedAt == other.summaryUpdatedAt ? ((summary ?? "") >= (other.summary ?? "") ? self : other)
            : newer(summaryUpdatedAt, other.summaryUpdatedAt) ? self : other
        if let stamp = source.summaryUpdatedAt, cleared.map({ stamp > $0 }) ?? true {
            result.summary = source.summary
            result.summaryUpdatedAt = stamp
        }
        let library = newer(libraryAnalysedAt, other.libraryAnalysedAt) ? self : other
        if result.entries.contains(where: { $0.source == .library }) {
            result.libraryAnalysedAt = library.libraryAnalysedAt
            result.librarySongCount = library.librarySongCount
        }
        if result.entries.contains(where: { $0.source == .appleMusic }) {
            result.historyImportedAt = [historyImportedAt, other.historyImportedAt].compactMap { $0 }.max()
        }
        result.compact(now: now)
        return result
    }
}

extension UserTasteProfile {
    /// Bounded ranking nudge for a catalog row from the shared memory, between -6 and +6.
    func leaning(artist: String, genres: [String], now: Date = Date()) -> Int {
        guard let memory, !memory.entries.isEmpty else { return 0 }
        var score = 0
        let value = memory.weight(.artist, Song.primaryArtistName(artist), now: now)
        score += 2 * Int(min(max(value, -2), 2).rounded())
        let values = genres.map { memory.weight(.genre, $0, now: now) }
        if values.contains(where: { $0 >= 0.5 }) { score += 2 } else if values.contains(where: { $0 <= -0.5 }) { score -= 2 }
        return score
    }
}
