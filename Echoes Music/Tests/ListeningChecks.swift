import Foundation

// What counts as a listen and as a skip, and how little each moves the shared memory.
@main struct ListeningChecks {
    typealias Meter = ListeningMeter
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// A play driven by a fake clock. Playing moves the position with the time, 0.4 s at a time.
    struct Play {
        var meter: Meter
        var position = 0.0, now = start
        var events: [ListeningEvent] = []

        init(_ source: Meter.Source, _ duration: Double?) { meter = Meter(source: source, duration: duration, now: start) }
        mutating func hear(_ seconds: Double) {
            for _ in 0..<Int((seconds / 0.4).rounded()) {
                position += 0.4; now += 0.4
                events += meter.advance(to: position, now: now)
            }
        }
        mutating func wait(_ seconds: Double) { now += seconds }
        mutating func seek(_ to: Double) { position = to; meter.seek(to: to, now: now) }
        mutating func pause() { meter.pausedByPerson(now: now) }
        mutating func resume() { meter.resumed(now: now) }
        mutating func finish(_ ending: Meter.Ending) -> [ListeningEvent] {
            events += meter.finish(ending, now: now)
            return events
        }
    }

    @MainActor static func main() {
        // Previews.
        var play = Play(.preview, 30)
        play.hear(30)
        precondition(play.finish(.ended) == [.started, .settled, .listened(.preview)], "\(play.events)")
        precondition(play.finish(.left).count == 3 && play.meter.advance(to: 90, now: play.now + 60).isEmpty, "a closed play is over")
        play = Play(.preview, 30); play.hear(3.2)
        precondition(play.finish(.left) == [.started, .skipped])
        play = Play(.preview, 30); play.hear(14)
        precondition(play.finish(.left) == [.started, .settled], "neither a skip nor a listen")
        play = Play(.preview, nil); play.hear(20.4)
        precondition(play.events.last == .listened(.preview), "a preview of unknown length is 30 s")

        // Full songs.
        play = Play(.full, 200); play.hear(99)
        precondition(play.events == [.started, .settled])
        play.hear(2)
        precondition(play.finish(.left) == [.started, .settled, .listened(.full)], "counted as soon as half is heard, whatever follows")
        play = Play(.full, 1_200); play.hear(241)
        precondition(play.events.last == .listened(.full), "four minutes are enough")
        play = Play(.full, 200); play.hear(25)
        precondition(play.finish(.left) == [.started, .skipped])
        play = Play(.full, 60); play.hear(16)
        precondition(play.finish(.left) == [.started, .settled], "a quarter of a short song")
        play = Play(.full, nil); play.hear(100)
        precondition(play.events == [.started, .settled], "no length, no guess before four minutes")

        // What is not a skip.
        play = Play(.full, 200); play.wait(20)
        precondition(play.finish(.left).isEmpty, "never heard: loading or failed")
        play = Play(.full, 200); play.hear(0.8)
        precondition(play.finish(.left).isEmpty, "passed over on the way to another song")
        for ending in [Meter.Ending.ended, .replaced] {
            play = Play(.full, 200); play.hear(5)
            precondition(play.finish(ending) == [.started], "only the person skips")
        }
        play = Play(.full, 200); play.hear(5); play.wait(8)
        precondition(play.finish(.left) == [.started], "stalled, failed or interrupted by a call")
        play = Play(.full, 200); play.hear(5); play.pause(); play.wait(600)
        precondition(play.finish(.left) == [.started], "paused long ago")
        play = Play(.full, 200); play.hear(5); play.pause(); play.wait(10)
        precondition(play.finish(.left) == [.started, .skipped], "paused just before moving on")

        // Pause, resume, seeking.
        play = Play(.preview, 30); play.hear(8); play.pause(); play.wait(300); play.resume(); play.hear(8)
        precondition(play.events == [.started, .settled] && abs(play.meter.heard - 16) < 0.5)
        play.hear(5)
        precondition(play.finish(.left) == [.started, .settled, .listened(.preview)])
        play = Play(.full, 200); play.hear(4); play.seek(195); play.hear(5)
        precondition(play.finish(.ended) == [.started], "jumping to the end is not listening")
        play = Play(.full, 200); play.hear(4); play.position = 150; play.hear(4)
        precondition(play.meter.heard < 9, "nor is a jump made outside the app")
        play = Play(.full, 200); play.hear(8); play.pause(); play.wait(300); play.position = 160; play.resume(); play.hear(2)
        precondition(play.meter.heard < 11, "nor one made while paused")
        play = Play(.preview, 30)
        for _ in 0..<3 { play.hear(8); play.seek(0) }
        precondition(play.finish(.left) == [.started, .settled, .listened(.preview)], "hearing a part again counts, once")

        // The app was suspended while Apple Music kept playing.
        play = Play(.full, 200); play.hear(10); play.wait(120); play.position += 120
        play.events += play.meter.advance(to: play.position, now: play.now)
        precondition(play.events == [.started, .settled, .listened(.full)])
        play = Play(.full, 200); play.hear(10); play.wait(400)
        precondition(play.finish(.ended) == [.started, .settled, .listened(.full)], "it ended meanwhile")
        play = Play(.full, 200); play.hear(10); play.wait(30)
        precondition(play.finish(.ended) == [.started], "stopped by the system too soon to have ended")

        // The shared memory.
        func song(_ artist: String) -> Song {
            Song(id: "1", title: "T", artist: artist, album: "", releaseYear: 1972, artwork: "", emotionalTags: ["Jazz", "Music"],
                 explanation: "", relevanceScore: 90, provider: .appleMusic, appleMusicID: "1", previewURL: nil)
        }
        func weight(_ events: [ListeningEvent]) -> Double {
            var memory = UserMemory()
            for event in events { memory.noteListening(event, song: song("Bill Evans"), now: start) }
            return memory.weight(.artist, "Bill Evans", now: start)
        }
        let settled = weight([.settled]), preview = weight([.settled, .listened(.preview)]), full = weight([.settled, .listened(.full)])
        var verdict = UserMemory()
        verdict.noteVerdict(from: nil, to: .doesNotFit, song: song("Bill Evans"), mood: "", now: start)
        let rejected = verdict.weight(.artist, "Bill Evans", now: start)
        precondition(weight([.started]) == 0 && 0 < settled && settled < preview && preview < full && full < 1)
        precondition(weight([.skipped]) < 0 && weight([.skipped]) > rejected / 4, "a skip is far weaker than an answer")
        var skips = UserMemory()
        for _ in 0..<50 { skips.noteListening(.skipped, song: song("Bill Evans"), now: start) }
        precondition(abs(skips.weight(.artist, "Bill Evans", now: start) - UserMemory.skipFloor) < 0.001)
        precondition(skips.avoidedArtists(now: start).isEmpty && skips.weight(.genre, "Music", now: start) == 0)
        for _ in 0..<50 { skips.noteListening(.listened(.full), song: song("Bill Evans"), now: start) }
        precondition(skips.weight(.artist, "Bill Evans", now: start) <= UserMemory.Limits.weight)
        print("PASS — listening: previews, full songs, skips, pauses, seeking, suspension, bounded memory")
    }
}
