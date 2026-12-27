import Foundation
import FoundationModels

// Songs per result through the real engine, with the step counts of each request.
// Usage: Counts prompts.tsv [row numbers…]   (one JSON line per prompt, then a summary on stderr)
// Synthetic prompts only. Exact artist, album and song lookups need MusicKit and are skipped here.
@main struct Counts {
    @MainActor static func main() async throws {
        guard SystemLanguageModel.default.isAvailable else { print("Apple Intelligence unavailable"); exit(2) }
        let engine = NativeDiscoveryEngine()
        StandInCatalog.attach(to: engine)
        let rows = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8).split(separator: "\n")
        let only = CommandLine.arguments.dropFirst(2).compactMap { Int($0) }
        var counts: [Int] = []
        for (index, row) in rows.enumerated() where only.isEmpty || only.contains(index + 1) {
            let fields = row.components(separatedBy: "\t")
            let prompt = fields.count > 2 ? fields[2] : String(row)
            guard ListeningRequest.parse(prompt).mode == .mood else { continue }
            let trace = ModelTrace()
            let start = Date()
            var line: [String: Any] = ["id": index + 1, "prompt": prompt]
            do {
                let result = try await ModelTrace.$current.withValue(trace) {
                    try await engine.discover(prompt: prompt, mode: .search, language: .auto, memory: nil, taste: .empty)
                }
                line["n"] = result.songs.count
                line["order"] = result.ordering.rawValue
                line["songs"] = result.songs.map { "\($0.artist) — \($0.title) (\($0.releaseYear ?? 0)) [\($0.emotionalTags.joined(separator: ","))] \($0.relevanceScore)" }
                counts.append(result.songs.count)
            } catch {
                line["n"] = 0
                line["error"] = "\(error)"
                counts.append(0)
            }
            line["seconds"] = (Date().timeIntervalSince(start) * 10).rounded() / 10
            line["steps"] = trace.steps
            print(String(decoding: try JSONSerialization.data(withJSONObject: line, options: [.sortedKeys, .withoutEscapingSlashes]), as: UTF8.self))
            fflush(stdout)
        }
        let sorted = counts.sorted()
        guard !sorted.isEmpty else { return }
        let mean = Double(sorted.reduce(0, +)) / Double(sorted.count)
        let summary = "Songs per result over \(sorted.count): min \(sorted[0]) median \(sorted[sorted.count / 2]) mean \(String(format: "%.2f", mean)) share>=5 \(String(format: "%.0f%%", 100 * Double(sorted.filter { $0 >= 5 }.count) / Double(sorted.count))) empty \(sorted.filter { $0 == 0 }.count)"
        FileHandle.standardError.write(Data((summary + "\n").utf8))
    }
}
