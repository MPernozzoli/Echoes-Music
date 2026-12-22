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
        let cases: [(String, ListeningMode)] = [
            ("Play the song Dreams by Fleetwood Mac", .automatic),
            ("Just The Beatles, please", .automatic),
            ("Play the album Kind of Blue by Miles Davis", .automatic),
            ("Mellow country for a long freeway drive", .automatic),
            ("Upbeat Britpop for a bank holiday weekend", .automatic),
            ("A summer evening I still remember, warm and bittersweet", .automatic),
            ("High-energy hip-hop for a pickup basketball game", .automatic),
            ("Lively UK garage for a night out with my mates", .automatic),
            ("Dreams by Fleetwood Mac", .melody), ("Dreams by Fleetwood Mac", .genre),
            ("Dreams by Fleetwood Mac", .voice), ("Dreams by Fleetwood Mac", .lyrics),
            ("A soundtrack for this scene", .mood)
        ]
        for (prompt, mode) in cases {
            if CommandLine.arguments.contains("--retry") && !prompt.contains("garage") { continue }
            do {
                var scene: String?
#if canImport(UIKit)
                if mode == .mood {
                    let image = UIGraphicsImageRenderer(size: CGSize(width: 350, height: 350)).image { _ in
                        UIColor.orange.setFill()
                        UIRectFill(CGRect(x: 0, y: 0, width: 350, height: 350))
                    }
                    scene = try await PhotoScene.describe(image.pngData() ?? Data())
                    report("Synthetic image · \(scene ?? "-")")
                }
#endif
                let result = try await engine.discover(prompt: prompt, mode: .search, language: .auto,
                    memory: nil, taste: .empty, preference: mode, scene: scene)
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
            } catch { report("Matching · \(prompt) · \(mode.rawValue) · \(issue(error))") }
        }
    }
}
#endif
