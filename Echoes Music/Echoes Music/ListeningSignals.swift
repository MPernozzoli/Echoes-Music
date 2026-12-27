import Foundation

/// What one play has shown so far. Each is reported at most once per play.
enum ListeningEvent: Equatable, Sendable {
    /// Audio was really heard, not just requested. Says very little about taste.
    case started
    /// Heard past the point where leaving would be a skip. From here it belongs in "Recently Played".
    case settled
    /// A meaningful listen.
    case listened(ListeningMeter.Source)
    /// The person moved on early. Never together with `settled`.
    case skipped
}

/// Follows one play and decides whether it was listened to or skipped. No player, no clock: it is
/// told positions and times.
///
/// Only audio that really played counts: the position must advance, by no more than the time that
/// passed. Seeking, pausing, buffering and failures add nothing.
///
/// - Preview (about 30 s): listened from 2/3 of its length (30 s at most), settled from 1/3 (10 s at most).
/// - Full song: listened from half of it or 4 minutes, settled from a quarter or 30 s, whichever is less.
/// - Skipped: the person left before it settled, after at least 1 s of audio, while it was
///   playing or within 30 s of pausing it in the app.
/// - Anything in between, and any other way a play ends, says nothing.
struct ListeningMeter {
    enum Source: Equatable, Sendable { case preview, full }
    enum Ending: Sendable {
        /// The person chose something else.
        case left
        /// The player finished or stopped by itself.
        case ended
        /// Replayed, replaced by another edition, or closed by the app.
        case replaced
    }

    static let audible: TimeInterval = 1
    /// Audio that has not advanced for this long was stalled, failed or interrupted.
    static let stall: TimeInterval = 3
    static let pauseStillCounts: TimeInterval = 30
    private static let jitter: TimeInterval = 1

    let source: Source
    var duration: TimeInterval?
    private(set) var heard: TimeInterval = 0
    private var position: TimeInterval
    private var measuredAt: Date
    private var advancedAt: Date?
    private var pausedAt: Date?
    private var started = false, settled = false, listened = false, closed = false

    init(source: Source, duration: TimeInterval?, position: TimeInterval = 0, now: Date) {
        self.source = source
        self.duration = duration
        self.position = position
        measuredAt = now
    }

    private var length: TimeInterval? {
        if let duration, duration.isFinite, duration > 0 { return duration }
        return source == .preview ? 30 : nil
    }

    var settlesAfter: TimeInterval {
        switch source {
        case .preview: min(10, (length ?? 30) / 3)
        case .full: min(30, (length ?? .infinity) / 4)
        }
    }

    var listenedAfter: TimeInterval {
        switch source {
        case .preview: min(30, (length ?? 30) * 2 / 3)
        case .full: min(240, (length ?? .infinity) / 2)
        }
    }

    /// The player is at `position` while playing. After the app was suspended, one step covers the whole gap.
    mutating func advance(to position: TimeInterval, now: Date) -> [ListeningEvent] {
        guard !closed, position.isFinite else { return [] }
        let step = position - self.position
        let elapsed = now.timeIntervalSince(measuredAt)
        self.position = position
        measuredAt = now
        guard step > 0, elapsed > 0, step <= elapsed + Self.jitter else { return [] }
        heard += min(step, elapsed)
        advancedAt = now
        return verdicts()
    }

    mutating func seek(to position: TimeInterval, now: Date) {
        self.position = position
        measuredAt = now
    }

    mutating func pausedByPerson(now: Date) { pausedAt = now }

    /// Time spent paused must not be credited to a jump made meanwhile.
    mutating func resumed(now: Date) {
        pausedAt = nil
        measuredAt = now
    }

    mutating func finish(_ ending: Ending, now: Date) -> [ListeningEvent] {
        guard !closed else { return [] }
        var events: [ListeningEvent] = []
        if ending == .ended, let length {
            // The rest played while the app was suspended, if there was time for it.
            let rest = length - position, elapsed = now.timeIntervalSince(measuredAt)
            if rest > 0, elapsed > 0, rest <= elapsed + Self.jitter {
                heard += min(rest, elapsed)
                events = verdicts()
            }
        }
        closed = true
        guard ending == .left, started, !settled else { return events }
        let playing = advancedAt.map { now.timeIntervalSince($0) <= Self.stall } ?? false
        let justPaused = pausedAt.map { now.timeIntervalSince($0) <= Self.pauseStillCounts } ?? false
        if playing || justPaused { events.append(.skipped) }
        return events
    }

    private mutating func verdicts() -> [ListeningEvent] {
        var events: [ListeningEvent] = []
        if !started, heard >= Self.audible { started = true; events.append(.started) }
        if started, !settled, heard >= settlesAfter { settled = true; events.append(.settled) }
        if settled, !listened, heard >= listenedAfter { listened = true; events.append(.listened(source)) }
        return events
    }
}

extension UserMemory {
    /// Skips alone can never reach the -1.5 that keeps an artist out of a surprise.
    static let skipFloor = -1.2

    /// Moves the shared memory by what a play showed. For comparison, "fits" moves an artist by 2.
    mutating func noteListening(_ event: ListeningEvent, song: Song, now: Date = Date()) {
        let source: Entry.Source, artist: Double, genre: Double, era: Double
        switch event {
        case .started: return
        case .settled: (source, artist, genre, era) = (.played, 0.1, 0.05, 0)
        case .listened(.preview): (source, artist, genre, era) = (.played, 0.3, 0.2, 0.1)
        case .listened(.full): (source, artist, genre, era) = (.played, 0.6, 0.35, 0.15)
        case .skipped: (source, artist, genre, era) = (.skipped, -0.3, -0.15, 0)
        }
        func nudge(_ kind: Entry.Kind, _ name: String, _ delta: Double) {
            var delta = delta
            if source == .skipped {
                let id = Entry(kind: kind, source: source, name: ConversationMemory.clean(name, limit: Limits.name),
                               weight: 0, updatedAt: now).id
                let current = entries.first { $0.id == id }?.effective(at: now) ?? 0
                delta = min(0, max(delta, Self.skipFloor - current))
            }
            add(kind, name, source: source, delta: delta, now: now)
        }
        nudge(.artist, Song.primaryArtistName(song.artist), artist)
        for tag in song.emotionalTags.prefix(2) where tag != "Music" { nudge(.genre, tag, genre) }
        if let year = song.releaseYear, (1900...2100).contains(year) { nudge(.era, "\(year / 10 * 10)s", era) }
    }
}
