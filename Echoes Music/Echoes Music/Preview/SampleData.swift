#if DEBUG
import Foundation

/// Which state the sample data shows. `--ui-results --ui-scene <name>`; no network is used.
/// Other switches: `--ui-playing` (a song is loaded in the player), `--ui-left <n>` (free requests
/// left today), `--ui-ai off|preparing|unsupported`, `--ui-draft <text>`, `--ui-expanded` (other versions open).
/// The wait and its end: `--ui-scene working` with `--ui-arrive <seconds>` ends the wait after that long, as
/// `--ui-then <scene>` would show it (`result` by default; `single`, `exact`, `comparison`, `offline`,
/// `no-results`… or `cancel`). `--ui-follow` waits inside a moment that already has a turn (then `refinement`).
/// `--ui-art-late <seconds>` makes the covers land late. The stop button ends a sample wait too.
/// Without sample data, a Debug build has no daily limit; `--with-limit` brings the real limit and the paywall back,
/// to test the purchase (`PurchaseStore`). Sample data always keeps the limit.
enum SampleScene: String {
    /// First run: no history.
    case blank
    case blankHistory = "blank-history"
    case working
    case result
    case single
    case refinement
    case exact
    case comparison
    case metadata
    case keyword
    case surprise
    case photo
    case limited
    case feedback
    case offline
    case noResults = "no-results"
    case nothingNew = "nothing-new"
    case notAuthorised = "not-authorised"
    case lyrics
    case modelFailed = "model-failed"

    static func argument(_ name: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var isActive: Bool { CommandLine.arguments.contains("--ui-results") }
    static var current: SampleScene { argument("--ui-scene").flatMap(SampleScene.init(rawValue:)) ?? .result }
    static var isPlaying: Bool { CommandLine.arguments.contains("--ui-playing") }

    /// `--ui-show settings|memory|privacy|about|acknowledgements|player|paywall|kept|recent|catalogue|collection`
    static var shown: String? { isActive ? argument("--ui-show") : nil }

    static var settingsPath: [SettingsPage] {
        switch shown {
        case "acknowledgements": [.about, .acknowledgements]
        case let name?: SettingsPage(rawValue: name).map { [$0] } ?? []
        case nil: []
        }
    }

    /// `--ui-sync updating|uptodate|first|noaccount|restricted|full|waiting`; without it, this device only.
    static var sync: SyncStatus? {
        guard let name = argument("--ui-sync") else { return nil }
        var status = SyncStatus(mirrors: true, account: .available, lastSync: nil)
        switch name {
        case "updating": status.began(.importing)
        case "uptodate": status.lastSync = Date().addingTimeInterval(-340)
        case "noaccount": status.account = .noAccount
        case "restricted": status.account = .restricted
        case "full": status.ended(.exporting, at: Date(), problem: .storageFull)
        case "waiting": status.ended(.exporting, at: Date(), problem: .network)
        default: break
        }
        return status
    }

    /// `--ui-library unauthorised|none|running|analysed|failed`
    static var library: LibraryAnalysisStatus? {
        switch argument("--ui-library") {
        case "unauthorised": .notAuthorised
        case "none": .never
        case "running": .running
        case "analysed": .analysed(Date().addingTimeInterval(-3 * 3_600), songs: 312)
        case "failed": .failed(Date())
        default: nil
        }
    }
}

struct SampleData {
    let scene: SampleScene
    private let italian = Locale.current.language.languageCode?.identifier == "it"
    private let now = Date()

    private func t(_ en: String, _ it: String) -> String { italian ? it : en }

    static func song(_ title: String, _ artist: String, _ album: String, _ year: Int, _ genre: String,
                     _ back: String, _ front: String, _ shape: Int, versions: [Song]? = nil,
                     unavailable: Bool = false) -> Song {
        Song(id: "sample-" + title, title: title, artist: artist, album: album, releaseYear: year,
             artwork: "sample:\(back):\(front):\(shape)", emotionalTags: [genre], explanation: "",
             alternateVersions: versions, relevanceScore: 100, provider: .mock,
             appleMusicID: nil, previewURL: nil, catalogURL: unavailable ? "unavailable" : "https://music.apple.com/")
    }

    var night: [Song] {
        let electronic = t("Electronic", "Elettronica")
        return [
            Self.song("Midnight City", "M83", "Hurry Up, We’re Dreaming", 2011, electronic, "2B1E5C", "FF7A59", 0, versions: [
                Self.song("Midnight City (Live)", "M83", "Live in Concert", 2013, electronic, "3A2A6E", "F2C14E", 2),
                Self.song("Midnight City (Remastered)", "M83", "Anniversary Edition", 2021, electronic, "1F1746", "FFB199", 1)
            ]),
            Self.song("Nightcall", "Kavinsky", "OutRun", 2010, electronic, "0F1B3D", "E63946", 1),
            Self.song("A Real Hero", "College & Electric Youth", "Drive", 2011, "Synth-pop", "F4B6C2", "2D3A8C", 2),
            Self.song("Space Song", "Beach House", "Depression Cherry", 2015, "Dream pop", "B5173B", "F6E7D8", 3),
            Self.song("Intro", "The xx", "xx", 2009, "Indie", "111111", "F5F5F5", 0, unavailable: SampleScene.argument("--ui-unplayable") != nil)
        ]
    }

    var closer: [Song] {
        [
            Self.song("Cherry-coloured Funk", "Cocteau Twins", "Heaven or Las Vegas", 1990, "Dream pop", "7A1E48", "F7C59F", 2),
            Self.song("Apocalypse", "Cigarettes After Sex", "Cigarettes After Sex", 2017, "Dream pop", "1C1C1C", "D9D9D9", 1),
            Self.song("Myth", "Beach House", "Bloom", 2012, "Dream pop", "0B132B", "F2F2F2", 0)
        ]
    }

    var kindOfBlue: [Song] {
        ["So What", "Freddie Freeloader", "Blue in Green", "All Blues", "Flamenco Sketches"].enumerated().map {
            Self.song($0.element, "Miles Davis", "Kind of Blue", 1959, "Jazz", "1B3A5C", "E8EBF0", 3)
        }
    }

    var voices: [Song] {
        [
            Self.song("I’ll Be Seeing You", "Billie Holiday", "Lady in Satin", 1958, "Jazz", "3B2F2F", "E0B070", 0),
            Self.song("Don’t Explain", "Nina Simone", "Let It All Out", 1966, "Jazz", "5C1A1B", "F2D0A9", 1),
            Self.song("Lilac Wine", "Jeff Buckley", "Grace", 1994, t("Alternative", "Alternativa"), "20303C", "C9D6DF", 2),
            Self.song("Angel Eyes", "Ella Fitzgerald", "Let No Man Write My Epitaph", 1960, "Jazz", "243B2E", "EAD9B0", 3)
        ]
    }

    private var nightPhrase: String {
        t("Walking alone through the city, at night", "Camminare da solo in città, di notte")
    }

    private var nightProfile: EmotionalProfile {
        EmotionalProfile(themes: italian ? ["solitudine", "neon", "libertà"] : ["solitude", "neon", "freedom"],
                         mood: t("reflective", "riflessivo"), energy: "", intimacy: "", catharsis: "", emotionalTension: "")
    }

    private func record(_ id: String, _ prompt: String, songs: [Song], minutesAgo: Double = 2,
                        change: (inout SearchRecord) -> Void = { _ in }) -> SearchRecord {
        var record = SearchRecord(
            ordering: .intelligence, usedIntelligence: true, id: id, prompt: prompt,
            timestamp: now.addingTimeInterval(-minutesAgo * 60), emotionalProfile: nightProfile, songs: songs,
            adjacentInterpretations: italian ? ["Più intimo", "Più liberatorio"] : ["More intimate", "More cathartic"],
            narrativeReply: t("For a walk like that I’d keep a steady pulse under your feet and let the synths soften as the streets empty out.",
                              "Per una camminata così terrei un passo regolare sotto i piedi, con sintetizzatori che si ammorbidiscono mentre le strade si svuotano."))
        change(&record)
        return record
    }

    private var code: String { italian ? "it" : "en" }

    /// The same record with other words from the friend.
    private func replying(_ record: SearchRecord, _ reply: String) -> SearchRecord {
        SearchRecord(feedback: record.feedback, ordering: record.ordering, styleEstimate: record.styleEstimate,
                     withheldCount: record.withheldCount, limitedByExclusion: record.limitedByExclusion, surprise: record.surprise,
                     listeningMode: record.listeningMode, reference: record.reference, hadPhoto: record.hadPhoto,
                     usedIntelligence: record.usedIntelligence, id: record.id, prompt: record.prompt, timestamp: record.timestamp,
                     emotionalProfile: record.emotionalProfile, songs: record.songs,
                     adjacentInterpretations: record.adjacentInterpretations, narrativeReply: reply)
    }

    private var older: [ConversationThread] {
        [
            ConversationThread(id: "sample-older-1", title: t("A summer evening I still remember", "Una sera d’estate che ricordo ancora"),
                               updatedAt: now.addingTimeInterval(-26 * 3_600),
                               searches: [record("older-1", t("A summer evening I still remember", "Una sera d’estate che ricordo ancora"),
                                                 songs: closer, minutesAgo: 26 * 60)], conversationMemory: nil),
            ConversationThread(id: "sample-older-2", title: t("Surprise, 21 December", "Sorpresa del 21 dicembre"),
                               updatedAt: now.addingTimeInterval(-5 * 86_400),
                               searches: [record("older-2", "Surprise me", songs: voices, minutesAgo: 5 * 1_440) { $0.surprise = true }],
                               conversationMemory: nil),
            ConversationThread(id: "sample-older-3", title: "Kind of Blue",
                               updatedAt: now.addingTimeInterval(-40 * 86_400),
                               searches: [record("older-3", "Kind of Blue Miles Davis", songs: kindOfBlue, minutesAgo: 40 * 1_440) {
                                   $0.ordering = .catalog; $0.listeningMode = .album
                               }], conversationMemory: nil)
        ] + (SampleScene.argument("--ui-moments") == "many" ? many : [])
    }

    /// `--ui-moments many`: enough moments to fill every time group of the Collection.
    private var many: [ConversationThread] {
        let titles: [(String, String, Double, [Song])] = [
            ("Rain on the window, nothing to do", "Pioggia sulla finestra, niente da fare", 3, closer),
            ("Driving back from the sea with salt still on my skin, windows down, nobody talking", "Tornando dal mare con il sale ancora sulla pelle, finestrini giù, nessuno che parla", 12, night),
            ("Something for cooking on a Sunday", "Qualcosa per cucinare la domenica", 19, voices),
            ("The first cold morning", "La prima mattina fredda", 75, closer),
            ("A voice like Nina Simone", "Una voce come Nina Simone", 140, voices)
        ]
        return titles.enumerated().map { index, item in
            let title = t(item.0, item.1)
            return ConversationThread(id: "sample-many-\(index)", title: MomentTitle.make(prompt: title, surprise: false, date: now, italian: italian),
                                      updatedAt: now.addingTimeInterval(-item.2 * 86_400),
                                      searches: [record("many-\(index)", title, songs: item.3, minutesAgo: item.2 * 1_440)],
                                      conversationMemory: nil)
        }
    }

    private var current: ConversationThread? {
        func thread(_ records: [SearchRecord], title: String? = nil) -> ConversationThread {
            ConversationThread(id: "sample-open", title: title ?? nightPhrase, updatedAt: now, searches: records, conversationMemory: nil)
        }
        switch scene {
        case .result:
            return thread([record("r1", nightPhrase, songs: night)])
        case .single:
            return thread([record("r1", nightPhrase, songs: Array(night.prefix(1)))])
        case .limited:
            return thread([record("r0", nightPhrase, songs: night, minutesAgo: 9),
                           record("r1", t("More like these", "Altri così"), songs: closer) {
                               $0.limitedByExclusion = true; $0.withheldCount = 4
                               $0 = replying($0, t("Same hour of the night, a little hazier and closer to the ear.",
                                                   "Stessa ora della notte, un po’ più sfocata e più vicina all’orecchio.")
                                                 + " " + FriendVoice.line(.fewLeft, code: code))
                           }])
        case .refinement:
            return thread([record("r0", nightPhrase, songs: night, minutesAgo: 6),
                           record("r1", t("Slower, with a woman's voice", "Più lento, con una voce femminile"), songs: closer)])
        case .feedback:
            return thread([record("r1", nightPhrase, songs: night) {
                $0.feedback = ["sample-Nightcall": .fits, "sample-A Real Hero": .doesNotFit, "sample-Intro": .doesNotFit]
            }])
        case .exact:
            let phrase = t("The album Kind of Blue by Miles Davis", "L’album Kind of Blue di Miles Davis")
            return thread([record("r1", phrase, songs: kindOfBlue) {
                $0.ordering = .catalog; $0.listeningMode = .album; $0.usedIntelligence = false
                $0.reference = "Kind of Blue · Miles Davis"
                $0 = replying($0, t("Here it is: Kind of Blue, Miles Davis.", "Eccolo: Kind of Blue, Miles Davis."))
            }], title: phrase)
        case .comparison:
            let phrase = t("A voice like Billie Holiday in Strange Fruit", "Una voce come quella di Billie Holiday in Strange Fruit")
            return thread([record("r1", phrase, songs: voices) {
                $0.listeningMode = .voice; $0.reference = "Strange Fruit · Billie Holiday"; $0.styleEstimate = true
                $0 = replying($0, t("That worn, close grain of hers, a little behind the beat: these voices carry the same weight without raising their tone.",
                                    "Quella sua grana consumata e vicina, un filo in ritardo sul tempo: queste voci portano lo stesso peso senza alzare il tono.")
                                  + " " + FriendVoice.line(.byStyle, code: code))
            }], title: phrase)
        case .metadata:
            return thread([record("r1", nightPhrase, songs: night) {
                $0.ordering = .metadata
                $0 = replying($0, $0.narrativeReply + " " + FriendVoice.line(.unweighed, code: code))
            }])
        case .keyword:
            return thread([record("r1", nightPhrase, songs: night) {
                $0.ordering = .keyword; $0.usedIntelligence = false
                $0 = replying($0, FriendVoice.line(.roughWords, code: code))
            }])
        case .surprise:
            return thread([record("r1", "Surprise me", songs: voices) { $0.surprise = true }],
                          title: t("Surprise, 26 December", "Sorpresa del 26 dicembre"))
        case .photo:
            return thread([record("r1", "A soundtrack for this scene", songs: closer) { $0.hadPhoto = true }],
                          title: t("Music for this photo", "Musica per questa foto"))
        case .nothingNew:
            return thread([record("r0", nightPhrase, songs: night, minutesAgo: 4)])
        case .working:
            return follows ? thread([record("r0", nightPhrase, songs: night, minutesAgo: 6)]) : nil
        case .blank, .blankHistory, .offline, .noResults, .notAuthorised, .lyrics, .modelFailed:
            return nil
        }
    }

    var conversations: [ConversationThread] {
        ((current.map { [$0] } ?? []) + (scene == .blank ? [] : older)).sorted { $0.updatedAt > $1.updatedAt }
    }

    var openConversationID: String? { current?.id }

    /// Kept from two moments and once from the catalogue, on different days.
    var kept: [KeptSong] {
        guard scene != .blank, SampleScene.argument("--ui-kept") != "none" else { return [] }
        let summer = t("A summer evening I still remember", "Una sera d’estate che ricordo ancora")
        return [
            KeptSong(song: night[0], keptAt: now.addingTimeInterval(-3_600),
                     origin: MomentReference(conversationID: "sample-open", searchID: "r1", phrase: nightPhrase)),
            KeptSong(song: night[1], keptAt: now.addingTimeInterval(-4_000),
                     origin: MomentReference(conversationID: "sample-open", searchID: "r1", phrase: nightPhrase)),
            KeptSong(song: closer[0], keptAt: now.addingTimeInterval(-27 * 3_600),
                     origin: MomentReference(conversationID: "sample-older-1", searchID: "older-1", phrase: summer)),
            KeptSong(song: kindOfBlue[2], keptAt: now.addingTimeInterval(-3 * 86_400), origin: nil),
            KeptSong(song: voices[1], keptAt: now.addingTimeInterval(-6 * 86_400),
                     origin: MomentReference(conversationID: "sample-gone", searchID: "gone",
                                             phrase: t("Voices for a slow Sunday", "Voci per una domenica lenta")))
        ]
    }

    /// Played today, yesterday and last week.
    var listens: [ListenEntry] {
        guard scene != .blank, SampleScene.argument("--ui-recent") != "none" else { return [] }
        func entry(_ id: Int, _ song: Song, hoursAgo: Double, _ conversation: String, _ search: String) -> ListenEntry {
            ListenEntry(id: "listen-\(id)", listenedAt: now.addingTimeInterval(-hoursAgo * 3_600),
                        conversationID: conversation, searchID: search, prompt: "", song: song)
        }
        return [
            entry(0, night[0], hoursAgo: 0.4, "sample-open", "r1"),
            entry(1, night[2], hoursAgo: 0.6, "sample-open", "r1"),
            entry(2, closer[0], hoursAgo: 25, "sample-older-1", "older-1"),
            entry(3, closer[1], hoursAgo: 25.2, "sample-older-1", "older-1"),
            entry(4, kindOfBlue[0], hoursAgo: 26, "", ""),
            entry(5, voices[0], hoursAgo: 5 * 24, "sample-older-2", "older-2"),
            entry(6, voices[3], hoursAgo: 5 * 24 + 0.2, "sample-older-2", "older-2")
        ]
    }

    /// The catalogue answers without the network: `--ui-catalogue error|empty`, else a few of each kind.
    func catalogue(_ term: String) throws -> CatalogueResults {
        switch SampleScene.argument("--ui-catalogue") {
        case "error": throw URLError(.notConnectedToInternet)
        case "empty": return CatalogueResults()
        default:
            return CatalogueResults(
                songs: [night[0], closer[2], night[3]],
                artists: [CatalogueEntry(id: "a1", title: "Beach House", detail: "", artwork: "sample:0B132B:F2F2F2:0"),
                          CatalogueEntry(id: "a2", title: "M83", detail: "", artwork: "sample:2B1E5C:FF7A59:2")],
                albums: [CatalogueEntry(id: "b1", title: "Depression Cherry", detail: "Beach House", artwork: "sample:B5173B:F6E7D8:3"),
                         CatalogueEntry(id: "b2", title: "Hurry Up, We’re Dreaming", detail: "M83", artwork: "sample:2B1E5C:FF7A59:0")])
        }
    }

    /// What the memory holds after some weeks of use. `--ui-memory none|full`.
    var memory: UserMemory? {
        guard SampleScene.argument("--ui-memory") == "full" else { return nil }
        var memory = UserMemory()
        for (index, name) in ["Beach House", "M83", "Billie Holiday", "Cocteau Twins", "Miles Davis", "Kavinsky"].enumerated() {
            memory.add(.artist, name, source: index % 2 == 0 ? .feedback : .library, delta: 3 - Double(index) * 0.4)
        }
        for (index, name) in ["Dream pop", t("Electronic", "Elettronica"), "Jazz", "Synth-pop"].enumerated() {
            memory.add(.genre, name, source: .kept, delta: 3 - Double(index) * 0.5)
        }
        memory.add(.genre, "Metal", source: .feedback, delta: -2)
        memory.add(.era, "1980s", source: .library, delta: 2)
        memory.add(.era, "2010s", source: .played, delta: 3)
        for name in italian ? ["riflessivo", "nostalgico", "notturno"] : ["reflective", "nostalgic", "nocturnal"] {
            memory.add(.mood, name, source: .feedback, delta: 2)
        }
        memory.add(.language, t("Italian", "italiano"), source: .asked, delta: 1.5)
        memory.summary = "Leans towards dream pop and soft electronic music from the 2010s, with a steady thread of vocal jazz. Reflective, nocturnal moods land most often. Metal rarely fits."
        memory.summaryUpdatedAt = now
        memory.libraryAnalysedAt = now.addingTimeInterval(-3 * 3_600)
        memory.librarySongCount = 312
        return memory
    }

    var draft: String? { SampleScene.argument("--ui-draft") }

    var requestsUsed: Int {
        SampleScene.argument("--ui-left").flatMap(Int.init).map { max(0, AllowanceLedger.limit - $0) } ?? 0
    }

    private var follows: Bool { CommandLine.arguments.contains("--ui-follow") }

    /// How a sample wait ends: with the last turn of another scene, with its failure, or with neither (stopped).
    struct Ending {
        let after: Double
        var record: SearchRecord?
        var failure: SearchFailure?
        /// The engine's stages, spread over the wait, unless `--ui-stage` holds one.
        var stages: [(at: Double, stage: DiscoveryStage)] = []
    }

    func ending(conversationID: String) -> Ending? {
        guard scene == .working, let after = SampleScene.argument("--ui-arrive").flatMap(Double.init) else { return nil }
        var ending = Ending(after: after)
        let name = SampleScene.argument("--ui-then")
        if name != "cancel" {
            let then = SampleData(scene: name.flatMap(SampleScene.init) ?? .result)
            ending.record = then.current?.searches.last
            ending.failure = then.failure(conversationID: conversationID)
        }
        if SampleScene.argument("--ui-stage") == nil {
            let stages: [DiscoveryStage] = [.searchingCatalog, .checkingLyrics, .selecting]
            ending.stages = stages.enumerated().map { (after * Double($0.offset + 1) / 4, $0.element) }
        }
        return ending
    }

    /// `--ui-atmosphere <smoke|ember|rain|tide|dust|galaxy>` is what the liquid of the wait is like, from its start or, with
    /// `--ui-atmosphere-after <seconds>`, from then on: the change it makes when the request has been read.
    private var atmosphere: WaitingAtmosphere? {
        SampleScene.argument("--ui-atmosphere").flatMap(WaitingAtmosphere.Character.init).map {
            WaitingAtmosphere(character: $0, warmth: 0.6, speed: 0.5, density: 0.5, turbulence: 0.5)
        }
    }

    /// `--ui-atmosphere-from <name>` is what it is like before that change, when it is not the first, neutral form.
    private var before: WaitingAtmosphere? {
        SampleScene.argument("--ui-atmosphere-from").flatMap(WaitingAtmosphere.Character.init).map {
            WaitingAtmosphere(character: $0, warmth: 0.6, speed: 0.5, density: 0.5, turbulence: 0.5)
        }
    }

    var atmospheres: [(after: Double, atmosphere: WaitingAtmosphere)] {
        guard scene == .working, let atmosphere, let after = SampleScene.argument("--ui-atmosphere-after").flatMap(Double.init) else { return [] }
        return [(after, atmosphere)]
    }

    func request(conversationID: String) -> SearchRequestState? {
        guard scene == .working else { return nil }
        // `--ui-wait <kind>` picks the set, `--ui-waited <seconds>` the point of the wait,
        // `--ui-stage <stage>` the real stage, `--ui-seed` another opening line.
        let kind = SampleScene.argument("--ui-wait").flatMap(WaitKind.init) ?? (follows ? .refine : .mood)
        let waited = SampleScene.argument("--ui-waited").flatMap(Double.init) ?? 0
        let stage = SampleScene.argument("--ui-stage").flatMap(DiscoveryStage.init) ?? .interpreting
        return SearchRequestState(id: "sample-request" + (SampleScene.argument("--ui-seed") ?? ""), conversationID: conversationID,
                                  prompt: kind == .surprise ? "" : follows ? t("Slower, with a woman's voice", "Più lento, con una voce femminile") : nightPhrase,
                                  surprise: kind == .surprise,
                                  stage: stage, stageSince: now.addingTimeInterval(-min(waited, 12)),
                                  kind: kind, startedAt: now.addingTimeInterval(-waited),
                                  atmosphere: SampleScene.argument("--ui-atmosphere-after") == nil ? atmosphere : before)
    }

    func failure(conversationID: String) -> SearchFailure? {
        let kind: DiscoveryFailure? = switch scene {
        case .offline: .offline
        case .noResults: .noResults
        case .nothingNew: .nothingNew
        case .notAuthorised: .musicNotAuthorised
        case .lyrics: .lyricsNeedIntelligence
        case .modelFailed: .modelFailed
        default: nil
        }
        guard let kind else { return nil }
        let prompt = scene == .nothingNew ? t("More like these", "Altri così") : nightPhrase
        return SearchFailure(id: "sample-failure", conversationID: conversationID, prompt: prompt, kind: kind, surprise: false,
                             hadPhoto: false, date: now)
    }
}
#endif
