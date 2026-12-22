import Foundation
import FoundationModels
import NaturalLanguage
import MusicKit

@main struct Evaluate {
    @MainActor static func main() async throws {
        let engine = NativeDiscoveryEngine()
        FileHandle.standardError.write(Data("MusicKit authorization: \(MusicAuthorization.currentStatus)\n".utf8))
        let path = CommandLine.arguments[1]
        let rows = try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n")
        guard SystemLanguageModel.default.isAvailable else {
            print(SystemLanguageModel.default.availability)
            exit(2)
        }
        for (index, row) in rows.enumerated() {
            if CommandLine.arguments.count > 2 && !CommandLine.arguments.dropFirst(2).contains(String(index + 1)) { continue }
            let fields = row.components(separatedBy: "\t")
            let prompt = fields[2]
            let start = Date()
            do {
                let english = fields.count > 3
                let intent = try await engine.interpret(prompt: prompt, language: english ? .auto : .it, memory: nil, taste: .empty)
                let queries = engine.normalizedQueries(intent.catalogQueries, prompt: prompt, specific: intent.requiresLyricsCheck)
                let words = (intent.genres + queries).joined(separator: " ").lowercased()
                let result: [String: Any] = [
                    "id": index + 1, "seconds": Date().timeIntervalSince(start),
                    "energy": intent.energy, "energyOK": fields[0] == "-" ? NSNull() : (fields[0] == intent.energy) as Any,
                    "termOK": fields[1] == "-" ? NSNull() : fields[1].components(separatedBy: "|").contains(where: words.contains) as Any,
                    "queries": queries, "reply": intent.narrativeReply, "genres": intent.genres,
                    "market": english ? fields[3] : "IT",
                    "languageOK": NLLanguageRecognizer.dominantLanguage(for: intent.narrativeReply) == (english ? .english : .italian),
                    "eras": intent.eras, "topics": intent.lyricalTopics, "languages": intent.languages, "mood": intent.moodLabel
                ]
                print(String(decoding: try JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]), as: UTF8.self))
            } catch {
                print("{\"id\":\(index + 1),\"failed\":true}")
                FileHandle.standardError.write(Data("\(error)\n".utf8))
            }
            fflush(stdout)
        }
    }
}
