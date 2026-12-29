#if DEBUG
import FoundationModels
import MusicKit
import SwiftUI
import NaturalLanguage

/// Signed-app smoke test. Synthetic requests only, no playback or writes to library or history.
struct DeviceCheck: View {
    @State private var messages: [String] = []
    @State private var checking = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(messages.indices, id: \.self) { Text(messages[$0]).font(.callout) }
                if checking { ProgressView() }
                else { Button("Check again") { Task { await run() } } }
            }
            .navigationTitle("Echoes · Device test")
        }
        .task { await run() }
    }

    private func report(_ message: String) {
        messages.append(message)
        print("ECHOESCHECK \(message)")
        fflush(stdout)
    }

    private func issue(_ error: Error) -> String {
        if let token = error as? MusicTokenRequestError { return "\(token.rawValue) · \(token.localizedDescription) · \(token.failureReason ?? "")" }
        if let response = error as? MusicDataRequest.Error { return "HTTP \(response.status)" }
        return "\((error as NSError).domain) \((error as NSError).code)"
    }

    /// Music the person does not know yet: an invented library, and the artists of it that come back.
    /// `--echoes-check --unknown` runs only this.
    private func unknownChecks(_ engine: NativeDiscoveryEngine) async {
        let library = ["Miles Davis", "John Coltrane", "Bill Evans", "Chet Baker", "Thelonious Monk", "Charles Mingus", "Herbie Hancock",
                       "Kavinsky", "The Weeknd", "M83", "Chromatics", "Tame Impala", "Daft Punk", "Massive Attack"]
        var collected = UserMemory()
        collected.foldLibrary(library.enumerated().map { ListeningSample(artist: $0.element, genres: ["Music"], year: nil, plays: 40 - $0.offset) })
        var collector = UserTasteProfile.empty
        collector.memory = collected
        collector = collector.personalised(favorites: [], history: [])
        for turns in [["Jazz per una sera tranquilla", "fammi scoprire artisti jazz che non conosco", "altri, meno famosi"],
                      ["Music for a late night drive", "something new for a late night drive, nothing I already know"],
                      ["Synthwave for a late night drive", "others I haven't heard"]] {
            var memory: ConversationMemory?
            var searches: [SearchRecord] = []
            for (number, prompt) in turns.enumerated() {
                do {
                    let result = try await engine.discover(prompt: prompt, mode: .search, language: .auto, memory: memory, history: searches, taste: collector)
                    let artists = result.songs.map { Song.primaryArtistName($0.artist) }
                    let known = artists.filter { name in library.contains { CandidateRanker.sameArtist(name, $0) } }
                    report("Unknown \(number + 1) · \(prompt) · wish \(result.conversationMemory.novelty?.rawValue ?? "none") · known \(known.count) of \(artists.count) \(known) · \(result.songs.map { $0.artist + " – " + $0.title }.joined(separator: ", "))")
                    report("Reply · \(result.narrativeReply)")
                    searches.append(SearchRecord(id: "unknown-\(number)", prompt: prompt, timestamp: Date(), emotionalProfile: result.emotionalProfile,
                                                 songs: result.songs, adjacentInterpretations: [], narrativeReply: result.narrativeReply))
                    memory = result.conversationMemory.reconciled(with: searches)
                } catch { report("Unknown \(number + 1) · \(prompt) · \(issue(error))") }
            }
        }
    }

    private func run() async {
        guard !checking else { return }
        checking = true
        messages = []

#if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = true
#endif
        defer {

#if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = false
#endif
            checking = false
            report("Finished")
        }
        let model = SystemLanguageModel.default
        report("Apple Intelligence · \(model.availability)")
        let status = await MusicAuthorization.request()
        report("Apple Music · \(status)")
        guard status == .authorized else { return }
        do {
            let code = try await MusicDataRequest.currentCountryCode
            report("Storefront · \(code)")
        } catch { report("Storefront · \(issue(error))") }
        do {
            let subscription = try await MusicSubscription.current
            report("Playback eligible · \(subscription.canPlayCatalogContent)")
        } catch { report("Playback eligibility · \(issue(error))") }

        let engine = NativeDiscoveryEngine()
        var available = false
        do {
            let tracks = try await engine.searchCatalog(queries: ["Bill Evans"])
            report("Catalog · \(tracks.count) tracks")
            available = !tracks.isEmpty
        } catch { report("Catalog · \(issue(error))") }
        for market in ["it", "us", "gb"] {
            do {
                let url = URL(string: "https://api.music.apple.com/v1/catalog/\(market)/search?term=Bill%20Evans&types=songs&limit=5")!
                var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
                request.setValue("application/json", forHTTPHeaderField: "Accept")
                let response = try await CatalogAccess.read {
                    let result = try await MusicDataRequest(urlRequest: request).response()
                    if result.urlResponse.statusCode == 401 { throw CatalogAccess.Failure.unauthorized }
                    return result
                }
                let http = response.urlResponse
                report("\(market) · HTTP \(http.statusCode) · \(http.mimeType ?? "-") · \(response.data.count) bytes · \(http.url?.host ?? "-")")
                guard http.statusCode == 200 else { continue }
                let object = try JSONSerialization.jsonObject(with: response.data) as? [String: Any]
                let results = object?["results"] as? [String: Any]
                let songs = results?["songs"] as? [String: Any]
                report("\(market.uppercased()) catalog · \((songs?["data"] as? [Any])?.count ?? 0) tracks")
            } catch { report("\(market) catalog · \(issue(error))") }
        }
        guard model.isAvailable, available else { return }
        if CommandLine.arguments.contains("--unknown") {
            await unknownChecks(engine)
            return
        }
        // The engine works out the kind of each request by itself.
        let cases: [(String, photo: Bool)] = [
            ("Play the song Dreams by Fleetwood Mac", false),
            ("Just The Beatles, please", false),
            ("Play the album Kind of Blue by Miles Davis", false),
            ("Mellow country for a long freeway drive", false),
            ("Upbeat Britpop for a bank holiday weekend", false),
            ("A summer evening I still remember, warm and bittersweet", false),
            ("High-energy hip-hop for a pickup basketball game", false),
            ("Lively UK garage for a night out with my mates", false),
            ("Something like Dreams by Fleetwood Mac, but slower", false),
            ("A voice like Billie Holiday in Strange Fruit", false),
            ("Qualcosa di simile a Dreams dei Fleetwood Mac ma più lento", false),
            ("Radiohead", false),
            ("The album Kind of Blue", false),
            ("Una sera d’estate che ricordo ancora, calda e un po’ amara", false),
            ("Smells Like Teen Spirit", false),
            ("A soundtrack for this scene", true)
        ]
        for (prompt, photo) in cases {
            if CommandLine.arguments.contains("--retry") && !prompt.contains("garage") { continue }
            do {
                var scene: String?
#if canImport(UIKit)
                if photo {
                    let image = UIGraphicsImageRenderer(size: CGSize(width: 350, height: 350)).image { _ in
                        UIColor.orange.setFill()
                        UIRectFill(CGRect(x: 0, y: 0, width: 350, height: 350))
                    }
                    scene = try await PhotoScene.describe(image.pngData() ?? Data())
                    report("Synthetic image · \(scene ?? "-")")
                }
#endif
                let result = try await engine.discover(prompt: prompt, mode: .search, language: .auto,
                    memory: nil, taste: .empty, scene: scene)
                report("\(prompt) · \(result.listeningMode.rawValue) · AI \(result.usedIntelligence) · \(result.songs.count) songs · \(result.songs.prefix(3).map { $0.artist + " – " + $0.title }.joined(separator: ", "))")
                report("Reply · \(result.narrativeReply)")
                if result.listeningMode == .song, let id = result.songs.first?.appleMusicID {
                    let request = MusicCatalogResourceRequest<MusicKit.Song>(matching: \.id, equalTo: MusicItemID(id))
                    if let item = try await request.response().items.first {
                        let player = ApplicationMusicPlayer.shared
                        player.queue = [item]
                        try await player.prepareToPlay()
                        report("Playback prepared · \(player.isPreparedToPlay)")
                    }
                }
            } catch { report("Matching · \(prompt) · \(issue(error))") }
        }
        if CommandLine.arguments.contains("--retry") { return }

        // "Something like X" asked in Italian by someone whose listening is Italian: the scene of X must decide.
        // The taste is invented here, not read from the person's memory.
        var learned = UserMemory()
        let listening = [("Fabrizio De André", "Cantautori"), ("Lucio Battisti", "Pop italiano"), ("Vasco Rossi", "Rock italiano"),
                         ("Lucio Dalla", "Cantautori"), ("Franco Battiato", "Pop italiano"), ("Mina", "Pop italiano")]
            .map { ListeningSample(artist: $0.0, genres: [$0.1, "Music"], year: 1980, plays: 30) }
        learned.foldLibrary(listening)
        learned.foldHistory(listening)
        learned.noteRequest(kind: "Mood or memory", genres: ["Cantautori", "Pop italiano"], eras: [], languages: ["Italian"])
        var italian = UserTasteProfile.empty
        italian.memory = learned
        italian.preferredLanguages = ["Italian"]
        italian = italian.personalised(favorites: [], history: [])
        for prompt in ["Qualcosa di simile a Dreams dei Fleetwood Mac ma più lento", "Musica come Teardrop dei Massive Attack",
                       "Qualcosa di simile ai Radiohead", "Qualcosa che somigli ai Radiohead", "Qualcosa di simile a Creep"] {
            do {
                let result = try await engine.discover(prompt: prompt, mode: .search, language: .auto, memory: nil, taste: italian)
                report("Italian listener · \(prompt) · \(result.listeningMode.rawValue) · \(result.songs.map { $0.artist + " – " + $0.title }.joined(separator: ", "))")
                report("Reply · \(result.narrativeReply)")
            } catch { report("Italian listener · \(prompt) · \(issue(error))") }
        }

        await unknownChecks(engine)

        // A chat, as the app keeps it: the first list asked for again without the word "again".
        for turns in [["Piano jazz for working late at night", "slower", "which were the first ones?"],
                      ["Jazz al pianoforte per lavorare di notte", "più lento", "quali erano i primi?"]] {
            var memory: ConversationMemory?
            var searches: [SearchRecord] = []
            for (number, prompt) in turns.enumerated() {
                do {
                    let result = try await engine.discover(prompt: prompt, mode: .search, language: .auto, memory: memory, history: searches, taste: .empty)
                    let again = number == 2 ? " · same as the first list: \(result.songs.map(\.id) == searches.first?.songs.map(\.id))" : ""
                    report("Chat \(number + 1) · \(prompt) · \(result.songs.count) songs · \(result.songs.prefix(3).map { $0.artist + " – " + $0.title }.joined(separator: ", "))\(again)")
                    report("Reply · \(result.narrativeReply)")
                    searches.append(SearchRecord(id: "check-\(number)", prompt: prompt, timestamp: Date(), emotionalProfile: result.emotionalProfile,
                                                 songs: result.songs, adjacentInterpretations: [], narrativeReply: result.narrativeReply))
                    memory = result.conversationMemory.reconciled(with: searches)
                } catch { report("Chat \(number + 1) · \(prompt) · \(issue(error))") }
            }
        }
        // A surprise with nothing known about the person.
        for _ in 0..<2 {
            do {
                let result = try await engine.discover(prompt: "", mode: .lucky, language: .auto, memory: nil, taste: .empty)
                report("Surprise · \(result.songs.prefix(3).map { $0.artist + " – " + $0.title }.joined(separator: ", "))")
                report("Reply · \(result.narrativeReply)")
            } catch { report("Surprise · \(issue(error))") }
        }
    }
}
#endif
