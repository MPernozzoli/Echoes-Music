import Foundation

// Only fixed categories and counts persist. The generation invalidates in-flight
// searches on revocation, including when consent is immediately granted again.
@MainActor
struct ImprovementMetrics {
    private static let key = "echoes.localMetrics.v2"
    private let defaults: UserDefaults
    private(set) var counts: [String: Int]?
    private(set) var generation = 0
    var enabled: Bool { counts != nil }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        counts = defaults.dictionary(forKey: Self.key) as? [String: Int]
    }

    mutating func setEnabled(_ value: Bool) {
        guard enabled != value else { return }
        Diagnostics.shared.configure(value)
        generation += 1
        counts = value ? [:] : nil
        if let counts { defaults.set(counts, forKey: Self.key) }
        else { defaults.removeObject(forKey: Self.key) }
    }

    enum Action: String {
        case launch, listen, listenCompleted, skip, favoriteAdded, favoriteRemoved, playbackError, rank1, rank2to3, rank4plus
    }

    mutating func record(_ action: Action) {
        guard enabled else { return }
        Diagnostics.shared.send(["action": action.rawValue])
        increment([action.rawValue])
    }

    mutating func search(generation start: Int, model: String, lucky: Bool,
                         photo: Bool, elapsed: Duration, result: Result<NativeDiscoveryResult, Error>) {
        guard enabled, generation == start else { return }
        // Nobody chooses a kind of request any more: what the engine understood is under "Resolved".
        let mode = lucky ? "Surprise" : ListeningMode.automatic.rawValue
        let time = elapsed < .seconds(2) ? "<2s" : elapsed < .seconds(10) ? "2–10s" : "10s+"
        var keys = ["Requests", "Latency / " + time]
        if photo { keys.append("Photo requests") }
        var tracks = "none"
        let outcome: String
        switch result {
        case .success(let response):
            let size = response.songs.count
            tracks = size == 0 ? "none" : size < 5 ? "few" : "many"
            outcome = size == 0 ? "Empty" : "Success"
            let resolved = response.listeningMode.rawValue
            keys.append("Resolved / " + resolved + (response.usedIntelligence ? " / AI" : " / standard"))
            keys.append("Tracks / " + (size == 0 ? "0" : size < 5 ? "1–4" : "5+"))
        case .failure(let error):
            switch error {
            case NativeDiscoveryError.noCatalogResults, NativeDiscoveryError.nothingNew: outcome = "Empty"
            case NativeDiscoveryError.musicAuthorizationDenied: outcome = "Access denied"
            case NativeDiscoveryError.intelligenceUnavailable, NativeDiscoveryError.lyricsNeedIntelligence: outcome = "AI unavailable"
            case is CancellationError: outcome = "Cancelled"
            case is URLError: outcome = "Network error"
            default: outcome = "Other error"
            }
        }
        keys.append("Requested / " + mode + " / " + outcome)
        if photo { keys.append("Photo / " + outcome) }
        keys.append("Engine / " + model + " / " + outcome)
        Diagnostics.shared.send(["mode": mode, "model": model, "outcome": outcome, "photo": photo,
                                 "latency": elapsed < .seconds(2) ? "fast" : elapsed < .seconds(10) ? "medium" : "slow",
                                 "tracks": tracks])
        increment(keys)
    }

    /// An answer to "is this what you were looking for?". Only fixed categories are
    /// counted or sent: never the request, the song, the artist or any identifier.
    mutating func feedback(_ verdict: SongVerdict?, rank: Int, mode: ListeningMode?, surprise: Bool,
                           ordering: ResultOrdering?, energy: String) {
        guard enabled else { return }
        let answer = verdict == .fits ? "fits" : verdict == .doesNotFit ? "does not fit" : "cleared"
        let position = rank == 0 ? "1" : rank < 3 ? "2–3" : "4+"
        let request = surprise ? "Surprise" : (mode ?? .mood).rawValue
        let engine = ordering?.rawValue ?? "unknown"
        let band = ["low", "medium", "high"].contains(energy.lowercased()) ? energy.lowercased() : "unknown"
        Diagnostics.shared.send(["action": "feedback", "verdict": answer, "rank": position, "mode": request,
                                 "engine": engine, "energy": band])
        guard verdict != nil else { return increment(["Feedback / cleared"]) }
        increment(["Feedback / " + answer, "Feedback / " + answer + " / rank " + position,
                   "Feedback / " + answer + " / " + request, "Feedback / " + answer + " / " + engine,
                   "Feedback / " + answer + " / energy " + band])
    }

    private mutating func increment(_ keys: [String]) {
        guard enabled else { return }
        for key in keys { counts?[key, default: 0] += 1 }
        defaults.set(counts, forKey: Self.key)
    }

    var report: String {
        (counts ?? [:]).sorted { $0.key < $1.key }
            .map { "\($0.key): \($0.value)" }.joined(separator: "\n")
    }
}
