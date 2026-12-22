import Foundation
import FoundationModels

@main struct SceneCheck {
    static func main() async throws {
        for file in CommandLine.arguments.dropFirst() {
            let data = try Data(contentsOf: URL(fileURLWithPath: file))
            let cues = try await PhotoScene.describe(data)
            precondition(!cues.isEmpty)
            print(URL(fileURLWithPath: file).lastPathComponent, cues)
            if SystemLanguageModel.default.isAvailable {
                let intent = try await NativeDiscoveryEngine().interpret(
                    prompt: NativeDiscoveryEngine.scenePrompt("Give me a soundtrack for what I see.", cues: cues),
                    language: .en, memory: nil, taste: .empty)
                print(intent.moodLabel, intent.catalogQueries, intent.narrativeReply)
            }
        }
        do {
            _ = try await PhotoScene.describe(Data())
            preconditionFailure("An empty file is not a photo")
        } catch PhotoScene.Failure.unreadable {
            print("PASS — unreadable input")
        }
    }
}
