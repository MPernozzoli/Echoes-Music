import Foundation

// Stand-in for the network sender: records what would leave the device.
@MainActor final class Diagnostics {
    static let shared = Diagnostics()
    var sent: [[String: Any]] = []
    func configure(_ enabled: Bool, startup: Bool = false) {}
    func send(_ fields: [String: Any]) { sent.append(fields) }
}

@main struct MetricsCheck {
    @MainActor static func main() {
        let defaults = UserDefaults(suiteName: "echoes.metrics.check")!
        defaults.removePersistentDomain(forName: "echoes.metrics.check")
        var metrics = ImprovementMetrics(defaults: defaults)
        precondition(!metrics.enabled, "analytics stay off until the user opts in")
        metrics.feedback(.fits, rank: 0, mode: .mood, surprise: false, ordering: .intelligence, energy: "Low")
        precondition(Diagnostics.shared.sent.isEmpty && metrics.counts == nil, "nothing is counted or sent without consent")
        metrics.setEnabled(true)
        let secrets = ["Peace Piece", "Bill Evans", "my private prompt", "apple_music-1"]
        let cases: [(SongVerdict?, Int, ListeningMode?, Bool, ResultOrdering?, String)] = [
            (.fits, 0, .mood, false, .intelligence, "Low"), (.doesNotFit, 2, .similar, false, .metadata, "High"),
            (nil, 6, nil, true, nil, secrets[2]), (.fits, 1, .voice, false, .keyword, "Medium")]
        for (verdict, rank, mode, surprise, ordering, energy) in cases {
            metrics.feedback(verdict, rank: rank, mode: mode, surprise: surprise, ordering: ordering, energy: energy)
        }
        let allowed: [String: Set<String>] = [
            "action": ["feedback"], "verdict": ["fits", "does not fit", "cleared"], "rank": ["1", "2–3", "4+"],
            "mode": Set(ListeningMode.allCases.map(\.rawValue) + ["Surprise"]),
            "engine": ["intelligence", "metadata", "keyword", "catalog", "unknown"], "energy": ["low", "medium", "high", "unknown"]]
        precondition(Diagnostics.shared.sent.count == 4)
        for payload in Diagnostics.shared.sent {
            precondition(Set(payload.keys) == Set(allowed.keys))
            for (key, value) in payload { precondition(allowed[key]!.contains(value as! String), "\(key)=\(value)") }
        }
        let report = metrics.report
        precondition(secrets.allSatisfy { !report.contains($0) } && report.contains("Feedback / fits: 2")
                     && report.contains("Feedback / cleared: 1"))
        metrics.setEnabled(false)
        metrics.feedback(.fits, rank: 0, mode: .mood, surprise: false, ordering: .intelligence, energy: "Low")
        precondition(Diagnostics.shared.sent.count == 4 && metrics.counts == nil)
        defaults.removePersistentDomain(forName: "echoes.metrics.check")
        print("PASS — feedback analytics: consent, fixed categories only")
    }
}
