import Foundation
import FoundationModels

// How well the kind of a request is recognised, on classification.tsv (kind, title, artist, prompt).
// Usage: ClassifyChecks classification.tsv [rules|warm]   — "rules" measures the regular expressions alone,
// "warm" loads the reader before each request, as the app does between requests.
// Synthetic prompts only. A row is right when the kind is right and, where the row names a title
// or an artist, the reading holds the same ones.
@main struct ClassifyChecks {
    static func same(_ a: String, _ b: String) -> Bool {
        let x = CandidateRanker.artistKey(a), y = CandidateRanker.artistKey(b)
        return x == y || (!x.isEmpty && !y.isEmpty && ((" " + x + " ").contains(" " + y + " ") || (" " + y + " ").contains(" " + x + " ")))
    }

    static func right(_ request: ListeningRequest, kind: String, title: String, artist: String) -> Bool {
        let got = request.mode
        if kind == "mood" { return got == .mood }
        // The rules leave a bare title-like phrase undecided and let the catalogue say what it is.
        let lookup = ["song", "album", "artist"].contains(kind)
        guard lookup && got == .automatic || "\(got)" == kind else { return false }
        if kind == "artist" || (got == .automatic && title.isEmpty) { return same(request.name, artist) }
        if title.isEmpty { return same(request.name, artist) || same(request.artist, artist) }
        return same(request.name, title) && (artist.isEmpty || request.artist.isEmpty || same(request.artist, artist))
    }

    @MainActor static func main() async throws {
        let rows = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8).split(separator: "\n")
        let rulesOnly = CommandLine.arguments.dropFirst(2).first == "rules"
        let warm = CommandLine.arguments.dropFirst(2).first == "warm"
        guard rulesOnly || SystemLanguageModel.default.isAvailable else { print("Apple Intelligence unavailable"); exit(2) }
        let engine = NativeDiscoveryEngine()
        var correct = 0, byKind = [String: (Int, Int)](), times: [Double] = []
        for row in rows {
            let fields = row.components(separatedBy: "\t")
            let (kind, title, artist, prompt) = (fields[0], fields[1], fields[2], fields[3])
            if warm {
                engine.prewarm(language: .auto)
                try await Task.sleep(for: .seconds(1.5))
            }
            let start = Date()
            let request = rulesOnly ? ListeningRequest.parse(prompt) : await engine.classify(prompt)
            times.append(Date().timeIntervalSince(start))
            let ok = right(request, kind: kind, title: title, artist: artist)
            if ok { correct += 1 }
            let family = ["melody", "voice", "genre", "lyrics"].contains(kind) ? "similar" : kind
            byKind[family, default: (0, 0)].0 += ok ? 1 : 0
            byKind[family, default: (0, 0)].1 += 1
            if !ok { print("MISS  \(prompt)\n      expected \(kind) [\(title)] [\(artist)], read \(request.mode) [\(request.name)] [\(request.artist)]") }
        }
        let sorted = times.sorted()
        print("\(rulesOnly ? "Rules" : "Model with rules") — \(correct)/\(rows.count) right (\(Int((100 * Double(correct) / Double(rows.count)).rounded()))%)")
        for (kind, score) in byKind.sorted(by: { $0.key < $1.key }) { print("   \(kind): \(score.0)/\(score.1)") }
        if !rulesOnly {
            print(String(format: "   seconds per request: median %.2f, p95 %.2f", sorted[sorted.count / 2], sorted[Int(Double(sorted.count) * 0.95)]))
        }
    }
}
