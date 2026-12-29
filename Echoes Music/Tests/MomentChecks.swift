import CloudKit
import Foundation

// Deterministic checks: fresh moments, daily allowance, merging of two devices, sync status.
@main struct MomentChecks {
    @MainActor static func main() throws {
        // A photo sent without words is answered in the device's language, not in that of the English stand-in.
        let alone = NativeDiscoveryEngine.spokenWords(NativeDiscoveryEngine.photoStandIn, photo: true)
        precondition(alone.isEmpty)
        precondition(NativeDiscoveryEngine.replyLanguage(prompt: alone, language: .auto)
                     == Locale.current.language.languageCode?.identifier ?? "en")
        precondition(NativeDiscoveryEngine.spokenWords("al tramonto in barca", photo: true) == "al tramonto in barca")
        precondition(NativeDiscoveryEngine.spokenWords(NativeDiscoveryEngine.photoStandIn, photo: false) == NativeDiscoveryEngine.photoStandIn)

        let start = Date(timeIntervalSince1970: 1_790_000_000)
        func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }
        func song(_ id: String) -> Song {
            Song(id: id, title: "Title " + id, artist: "Artist " + id, album: "", releaseYear: 1990, artwork: "",
                 emotionalTags: ["Jazz"], explanation: "", relevanceScore: 90, provider: .appleMusic,
                 appleMusicID: id, previewURL: nil)
        }
        func search(_ id: String, _ time: Double, songs: [String]) -> SearchRecord {
            SearchRecord(id: id, prompt: "prompt " + id, timestamp: at(time),
                         emotionalProfile: EmotionalProfile(themes: [], mood: "calm", energy: "Low", intimacy: "", catharsis: "", emotionalTension: ""),
                         songs: songs.map(song), adjacentInterpretations: [], narrativeReply: "")
        }
        func chat(_ id: String, _ searches: [SearchRecord], title: String = "A") -> ConversationThread {
            ConversationThread(id: id, title: title, updatedAt: searches.last?.timestamp ?? at(0), searches: searches,
                               conversationMemory: searches.isEmpty ? nil : ConversationMemory.blank().reconciled(with: searches))
        }

        // MARK: Fresh moments
        let thread = chat("c", [search("s", 0, songs: ["1"])])
        func fresh(_ minutes: Double, last: Date? = nil, draft: Date? = nil, playing: Bool = false, busy: Bool = false) -> Bool {
            MomentRule.opensFresh(lastActivity: last ?? thread.updatedAt, draftEditedAt: draft, playing: playing, busy: busy, now: at(minutes * 60))
        }
        precondition(MomentRule.staysCurrent == 1_800)
        precondition(!fresh(1) && !fresh(30) && fresh(30.1) && fresh(60 * 24 * 3))
        precondition(!fresh(300, playing: true) && !fresh(300, busy: true), "music or a request keeps the moment")
        precondition(!fresh(60, draft: at(40 * 60)) && fresh(80, draft: at(40 * 60)), "unsent words live 30 minutes")
        let play = ListenEntry(id: "l", listenedAt: at(1_500), conversationID: "c", searchID: "s", prompt: "", song: song("1"))
        let elsewhere = ListenEntry(id: "m", listenedAt: at(9_000), conversationID: "other", searchID: "s", prompt: "", song: song("1"))
        precondition(MomentRule.lastActivity(in: thread, listens: [elsewhere, play]) == at(1_500))
        var answered = thread
        answered.searches[0].feedbackDates = ["1": at(2_000)]
        precondition(MomentRule.lastActivity(in: answered, listens: [play]) == at(2_000))
        var renamed = thread
        renamed.titleUpdatedAt = at(9_000)
        precondition(MomentRule.lastActivity(in: renamed, listens: []) == at(0), "a rename is not activity")
        let drafts = ["blank": SavedDraft(text: "words", editedAt: at(0)),
                      "old": SavedDraft(text: "words", editedAt: at(-2_000))]
        // A draft saved when a way of starting could still be chosen opens as plain words.
        let stored = Data(#"{"text":"Dreams, Fleetwood Mac","preference":"Voice","editedAt":0}"#.utf8)
        precondition((try? JSONDecoder().decode(SavedDraft.self, from: stored))?.text == "Dreams, Fleetwood Mac")
        precondition(Set(SavedDraft.current(drafts, now: at(10)).keys) == ["blank"])
        precondition(MomentTitle.make(prompt: "A short  one", surprise: false, date: start, italian: false) == "A short one")
        let long = MomentTitle.make(prompt: "A summer evening I still remember, warm and a little bitter, by the sea", surprise: false, date: start, italian: false)
        precondition(long.count <= MomentTitle.limit && long.hasSuffix("a little…"), long)
        precondition(MomentTitle.make(prompt: "", surprise: true, date: start, italian: true).hasPrefix("Sorpresa del "))
        print("PASS — moments: 30-minute rule, activity, drafts, titles")

        // MARK: Allowance
        precondition(AllowanceLedger.counts(.intelligence, songs: 8) && AllowanceLedger.counts(.metadata, songs: 1))
        precondition(!AllowanceLedger.counts(.keyword, songs: 8) && !AllowanceLedger.counts(.catalog, songs: 8))
        precondition(!AllowanceLedger.counts(.intelligence, songs: 0) && !AllowanceLedger.counts(nil, songs: 8))
        let rome = TimeZone(identifier: "Europe/Rome")!
        let noon = ISO8601DateFormatter().date(from: "2026-12-26T12:00:00+01:00")!
        let late = ISO8601DateFormatter().date(from: "2026-12-26T23:59:59+01:00")!
        let midnight = ISO8601DateFormatter().date(from: "2026-12-27T00:00:00+01:00")!
        precondition(AllowanceLedger.reset(after: noon, zone: rome) == midnight && AllowanceLedger.reset(after: late, zone: rome) == midnight)
        var ledger = AllowanceLedger()
        for _ in 0..<10 { ledger.record(on: noon, zone: rome) }
        precondition(ledger.remaining(on: late, zone: rome) == 0 && ledger.remaining(on: midnight, zone: rome) == 10)
        ledger.record(on: midnight, zone: rome)
        precondition(ledger.remaining(on: noon, zone: rome) == 0, "setting the clock back gives nothing back")
        let summer = ISO8601DateFormatter().date(from: "2026-10-25T00:30:00+02:00")!
        precondition(AllowanceLedger.reset(after: summer, zone: rome).timeIntervalSince(summer) == 24.5 * 3_600, "25-hour day")
        let phone = AllowanceLedger(days: ["2026-12-25": 9, "2026-12-26": 3]), mac = AllowanceLedger(days: ["2026-12-26": 5])
        precondition(phone.merged(with: mac) == mac.merged(with: phone) && phone.merged(with: mac).days == ["2026-12-25": 9, "2026-12-26": 5])
        precondition(phone.merged(with: phone) == phone)
        var month = AllowanceLedger()
        for day in 0..<30 { month.record(on: noon.addingTimeInterval(Double(day) * 86_400), zone: rome) }
        precondition(month.days.count == 7)
        let suite = "echoes.allowance.check"
        let store = UserDefaults(suiteName: suite)!
        store.removePersistentDomain(forName: suite)
        let first = RequestAllowance(defaults: store, cloud: nil)
        for _ in 0..<10 { first.record() }
        let relaunched = RequestAllowance(defaults: store, cloud: nil)
        precondition(relaunched.status(isUnlimited: false).remaining == 0 && !relaunched.status(isUnlimited: false).canInterpret)
        precondition(relaunched.status(isUnlimited: true).canInterpret)
        store.removePersistentDomain(forName: suite)
        print("PASS — allowance: what counts, midnight, clock back, relaunch, max-merge")

        // MARK: Merging
        func same(_ a: SyncSnapshot, _ b: SyncSnapshot, _ message: String = "") -> SyncSnapshot {
            let one = SyncMerge.snapshot(a, b, now: at(100_000)), two = SyncMerge.snapshot(b, a, now: at(100_000))
            precondition(one == two, "order must not matter " + message)
            precondition(SyncMerge.snapshot(one, a, now: at(100_000)) == one && SyncMerge.snapshot(b, one, now: at(100_000)) == one, "merging again changes nothing " + message)
            return one
        }
        let shared = search("s1", 0, songs: ["1", "2"])
        var left = chat("c", [shared, search("s2", 100, songs: ["3"])]), right = chat("c", [shared, search("s3", 200, songs: ["4"])])
        left.searches[0].feedback = ["1": .fits]
        left.searches[0].feedbackDates = ["1": at(50), "2": at(80)]            // "2" was answered, then cleared
        right.searches[0].feedback = ["1": .doesNotFit, "2": .fits]
        right.searches[0].feedbackDates = ["1": at(40), "2": at(60)]
        left.searches[0].listening = ["1": .skipped, "2": .listened]
        right.searches[0].listening = ["1": .listened, "3": .skipped]
        left.title = "Renamed"; left.titleUpdatedAt = at(150)
        var result = same(SyncSnapshot(conversations: [left]), SyncSnapshot(conversations: [right]), "chats")
        precondition(result.conversations.count == 1 && result.conversations[0].searches.map(\.id) == ["s1", "s2", "s3"], "no turn is lost")
        precondition(result.conversations[0].searches[0].feedback == ["1": .fits], "newest answer per song, cleared stays cleared")
        precondition(result.conversations[0].searches[0].listening == ["1": .listened, "2": .listened, "3": .skipped],
                     "plays are united, heard through wins over skipped")
        precondition(result.conversations[0].title == "Renamed" && result.conversations[0].updatedAt == at(200))
        // The edition picked for a row: a pick against none, in both orders; then the newer one, also when it clears.
        func edition(_ choice: [String: String]?, _ dates: [String: Date]?) -> SyncSnapshot {
            var record = shared
            record.chosenVersions = choice; record.chosenVersionDates = dates
            return SyncSnapshot(conversations: [chat("e", [record])])
        }
        func picked(_ a: SyncSnapshot, _ b: SyncSnapshot, _ message: String) -> [String: String]? {
            same(a, b, message).conversations[0].searches[0].chosenVersions
        }
        precondition(picked(edition(["1": "1-live"], ["1": at(50)]), edition(nil, nil), "edition against none") == ["1": "1-live"])
        precondition(picked(edition(["1": "1-live"], nil), edition(nil, nil), "undated edition against none") == ["1": "1-live"],
                     "a pick made before the dates existed is kept")
        precondition(picked(edition(["1": "1-live"], ["1": at(50)]), edition(["1": "1-remaster"], ["1": at(70)]), "two editions") == ["1": "1-remaster"])
        precondition(picked(edition(["1": "1-live"], ["1": at(50)]), edition(nil, ["1": at(70)]), "edition cleared later") == nil,
                     "going back to the row's own recording holds")
        precondition(picked(edition(["1": "1-live"], ["1": at(90)]), edition(nil, ["1": at(70)]), "edition picked after a clear") == ["1": "1-live"])
        precondition(picked(edition(["1": "1-live", "2": "2-demo"], ["1": at(50), "2": at(10)]), edition(["2": "2-mono"], ["2": at(20)]), "row by row")
                     == ["1": "1-live", "2": "2-mono"])
        let ledgerIDs = Set(result.conversations[0].conversationMemory!.ledger.map(\.id))
        precondition(ledgerIDs == ["1", "2", "3", "4"], "the chat memory knows the turns of both devices")

        var deleted = SyncSnapshot()
        deleted.deletions.mark(Deletions.conversation("c"), at: at(300))
        result = same(deleted, SyncSnapshot(conversations: [left, right]), "deletion")
        precondition(result.conversations.isEmpty, "a deleted chat does not come back")
        var continued = left
        continued.searches.append(search("s9", 400, songs: ["9"])); continued.updatedAt = at(400)
        result = same(deleted, SyncSnapshot(conversations: [continued]), "written after")
        precondition(result.conversations.first?.searches.map(\.id) == ["s9"], "only what was written after the deletion stays")
        precondition(result.conversations[0].conversationMemory!.ledger.map(\.id) == ["9"])
        precondition(same(SyncSnapshot(conversations: [.blank(), .blank()]), SyncSnapshot(conversations: [left])).conversations.map(\.id) == ["c"], "blank chats are dropped")

        let origin = MomentReference(conversationID: "c", searchID: "s1", phrase: "words")
        var one = SyncSnapshot(kept: [KeptSong(song: song("1"), keptAt: at(10), origin: origin), KeptSong(song: song("2"), keptAt: at(20))])
        var two = SyncSnapshot(kept: [KeptSong(song: song("1"), keptAt: at(30)), KeptSong(song: song("3"), keptAt: at(5))])
        result = same(one, two, "kept")
        precondition(result.kept.map(\.id) == ["1", "2", "3"] && result.kept[0].origin == origin)
        two.deletions.mark(Deletions.favorite("2"), at: at(25))
        precondition(same(one, two).kept.map(\.id) == ["1", "3"], "a removed song stays removed")
        one.kept.append(KeptSong(song: song("4"), keptAt: at(26)))
        two.deletions.mark(Deletions.allFavorites, at: at(25))
        precondition(same(one, two).kept.map(\.id) == ["1", "4"], "kept again, or after a clear")
        let plain = try JSONDecoder().decode(Song.self, from: SyncCoder.encoder.encode(result.kept[0]))
        precondition(plain == result.kept[0].song, "earlier versions still read a kept song")

        func listen(_ id: String, _ time: Double) -> ListenEntry {
            ListenEntry(id: id, listenedAt: at(time), conversationID: "c", searchID: "s1", prompt: "", song: song("1"))
        }
        result = same(SyncSnapshot(listens: (0..<120).map { listen("a\($0)", Double($0)) }),
                      SyncSnapshot(listens: (0..<120).map { listen("b\($0)", Double($0) + 0) } + [listen("a5", 5)]), "plays")
        precondition(result.listens.count == 150 && Set(result.listens.map(\.id)).count == 150 && result.listens[0].listenedAt == at(119))
        var cleared = SyncSnapshot(listens: [listen("new", 200)])
        cleared.deletions.mark(Deletions.allListens, at: at(150))
        precondition(same(cleared, result).listens.map(\.id) == ["new"], "a cleared history stays cleared")

        var dark = UserSettingsRecord.fallback, italian = UserSettingsRecord.fallback
        dark.theme = "dark"; dark.updatedAt = at(10)
        italian.descriptionLanguage = "it"; italian.updatedAt = at(20)
        precondition(same(SyncSnapshot(settings: dark), SyncSnapshot(settings: italian)).settings?.descriptionLanguage == "it")
        precondition(same(SyncSnapshot(settings: dark), SyncSnapshot(settings: .fallback)).settings?.theme == "dark", "a new device does not reset settings")

        // Shared memory: undone answers, replaced imports, history turned off, clear.
        var phoneTaste = UserTasteProfile.empty, macTaste = UserTasteProfile.empty
        var memory = UserMemory()
        memory.noteVerdict(from: nil, to: .fits, song: song("1"), mood: "calm", now: at(0))
        memory.foldLibrary([ListeningSample(artist: "Old", genres: ["Rock"], year: 1980)], now: at(0))
        memory.foldHistory([ListeningSample(artist: "Radio", genres: ["Pop"], year: 2020)], now: at(0))
        macTaste.memory = memory
        memory.noteVerdict(from: .fits, to: nil, song: song("1"), mood: "calm", now: at(0))
        memory.foldLibrary([ListeningSample(artist: "New", genres: ["Soul"], year: 1970)], now: at(60))
        phoneTaste.memory = memory
        var tasted = same(SyncSnapshot(taste: phoneTaste), SyncSnapshot(taste: macTaste), "memory").taste!.memory!
        precondition(!tasted.entries.contains { $0.source == .feedback }, "an undone answer does not come back")
        precondition(tasted.entries.filter { $0.source == .library && $0.kind == .artist }.map(\.name) == ["New"], "the newer analysis replaces the older")
        precondition(tasted.entries.contains { $0.source == .appleMusic })
        var off = UserSettingsRecord.fallback
        off.useAppleMusicHistory = false; off.updatedAt = at(70)
        tasted = same(SyncSnapshot(taste: phoneTaste, settings: off), SyncSnapshot(taste: macTaste, settings: dark), "history off").taste!.memory!
        precondition(!tasted.entries.contains { $0.source == .appleMusic })
        macTaste.globalSummary = "Learned"; macTaste.updatedAt = at(5)
        var wiped = UserTasteProfile.empty
        wiped.memory = UserMemory(); wiped.memory!.clear(now: at(90)); wiped.updatedAt = at(90)
        let forgotten = same(SyncSnapshot(taste: wiped), SyncSnapshot(taste: macTaste), "forget").taste!
        precondition(forgotten.globalSummary.isEmpty && forgotten.memory!.entries.isEmpty)

        var many = Deletions()
        for index in 0..<1_500 { many.mark(Deletions.conversation("\(index)"), at: at(Double(index))) }
        many.mark(Deletions.conversation("ancient"), at: at(-400 * 86_400)); many.mark(Deletions.allListens, at: at(5_000))
        let bounded = many.bounded(now: at(5_000))
        precondition(bounded.stamps.count == Deletions.limit && bounded[Deletions.conversation("ancient")] == nil && bounded[Deletions.allListens] != nil)
        print("PASS — merge: chats, answers, listening, kept songs, plays, memory, settings, deletions, any order")

        // MARK: Sync status
        var status = SyncStatus()
        precondition(status.summary == .waitingForFirstUpdate)
        status.accountChanged(to: .available)
        status.began(.setup); status.ended(.setup, at: at(1), problem: nil)
        precondition(status.summary == .waitingForFirstUpdate, "setup alone is not a sync")
        status.began(.importing)
        precondition(status.summary == .updating)
        status.ended(.importing, at: at(2), problem: nil)
        precondition(status.summary == .upToDate(at(2)))
        let quota = NSError(domain: CKErrorDomain, code: CKError.Code.partialFailure.rawValue, userInfo: [
            CKPartialErrorsByItemIDKey: ["r": NSError(domain: CKErrorDomain, code: CKError.Code.quotaExceeded.rawValue)]])
        let wrapped = NSError(domain: NSCocoaErrorDomain, code: 134_419, userInfo: [NSUnderlyingErrorKey: quota])
        precondition(SyncStatus.problem(wrapped) == .storageFull)
        precondition(SyncStatus.problem(NSError(domain: CKErrorDomain, code: CKError.Code.networkUnavailable.rawValue)) == .network)
        status.ended(.exporting, at: at(3), problem: SyncStatus.problem(wrapped))
        status.ended(.importing, at: at(4), problem: nil)
        precondition(status.summary == .storageFull, "receiving does not hide that sending failed")
        status.ended(.exporting, at: at(5), problem: nil)
        precondition(status.summary == .upToDate(at(5)))
        status.accountChanged(to: .noAccount)
        precondition(status.summary == .noAccount && status.lastSync == nil)
        precondition(SyncStatus(mirrors: false).summary == .deviceOnly)
        print("PASS — sync status: only real events")
    }
}
