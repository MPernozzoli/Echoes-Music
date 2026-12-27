import Foundation
import SwiftData

/// The models as earlier versions stored them.
enum Earlier {
    @Model final class CloudConversation {
        var id: String = UUID().uuidString
        var title: String = "New conversation"
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        var payload: Data = Data()
        init(id: String, updatedAt: Date, payload: Data) { self.id = id; self.updatedAt = updatedAt; self.payload = payload }
    }
    @Model final class CloudFavorite {
        var id: String = UUID().uuidString
        var songID: String = ""
        var createdAt: Date = Date()
        var payload: Data = Data()
        init(songID: String, createdAt: Date, payload: Data) { id = "favorite-" + songID; self.songID = songID; self.createdAt = createdAt; self.payload = payload }
    }
    @Model final class CloudListen {
        var id: String = UUID().uuidString
        var listenedAt: Date = Date()
        var songID: String = ""
        var payload: Data = Data()
        init(id: String, listenedAt: Date, payload: Data) { self.id = id; self.listenedAt = listenedAt; self.payload = payload }
    }
    @Model final class CloudUserState {
        var id: String = "primary"
        var updatedAt: Date = Date()
        var tastePayload: Data = Data()
        var settingsPayload: Data = Data()
        var activeConversationID: String?
        init() {}
    }
}

/// `precondition` cannot take a throwing expression.
func check(_ condition: Bool, _ message: String = "", line: UInt = #line) {
    precondition(condition, message, line: line)
}

// The real SwiftData store on disk, without CloudKit: migration, rows written by others, duplicates, deletions.
@main struct PersistenceChecks {
    @MainActor static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("echoes-store-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func open(_ name: String) throws -> ModelContainer {
            try ModelContainer(for: NativeModelContainer.schema, configurations: [
                ModelConfiguration(schema: NativeModelContainer.schema, url: folder.appendingPathComponent(name), cloudKitDatabase: .none)])
        }
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        func song(_ id: String) -> Song {
            Song(id: id, title: "Title " + id, artist: "Artist", album: "", releaseYear: nil, artwork: "", emotionalTags: [],
                 explanation: "", relevanceScore: 90, provider: .appleMusic, appleMusicID: id, previewURL: nil)
        }
        func search(_ id: String, _ time: Double) -> SearchRecord {
            SearchRecord(id: id, prompt: "prompt " + id, timestamp: start.addingTimeInterval(time),
                         emotionalProfile: EmotionalProfile(themes: [], mood: "calm", energy: "Low", intimacy: "", catharsis: "", emotionalTension: ""),
                         songs: [song(id)], adjacentInterpretations: [], narrativeReply: "")
        }
        func chat(_ id: String, _ searches: [SearchRecord]) -> ConversationThread {
            ConversationThread(id: id, title: "Chat " + id, updatedAt: searches.last?.timestamp ?? start, searches: searches, conversationMemory: nil)
        }
        let old = JSONEncoder(); old.dateEncodingStrategy = .iso8601

        // A store and a UserDefaults copy as earlier versions left them.
        do {
            let schema = Schema([Earlier.CloudConversation.self, Earlier.CloudFavorite.self, Earlier.CloudListen.self, Earlier.CloudUserState.self])
            let container = try ModelContainer(for: schema, configurations: [
                ModelConfiguration(schema: schema, url: folder.appendingPathComponent("app.store"), cloudKitDatabase: .none)])
            let context = ModelContext(container)
            context.insert(Earlier.CloudConversation(id: "stored", updatedAt: start, payload: try old.encode(chat("stored", [search("a", 0)]))))
            for index in 0..<3 {
                context.insert(Earlier.CloudConversation(id: "blank\(index)", updatedAt: start, payload: try old.encode(chat("blank\(index)", []))))
            }
            context.insert(Earlier.CloudConversation(id: "future", updatedAt: start, payload: Data("not readable".utf8)))
            context.insert(Earlier.CloudFavorite(songID: "x", createdAt: start, payload: try old.encode(song("x"))))
            let play = ListenEntry(id: "p", listenedAt: start, conversationID: "stored", searchID: "a", prompt: "", song: song("a"))
            context.insert(Earlier.CloudListen(id: "p", listenedAt: start, payload: try old.encode(play)))
            let state = Earlier.CloudUserState()
            var settings = UserSettingsRecord.fallback
            settings.theme = "dark"
            var taste = UserTasteProfile.empty
            taste.globalSummary = "Stored taste"
            state.tastePayload = try old.encode(taste); state.settingsPayload = try old.encode(settings); state.activeConversationID = "stored"
            context.insert(state)
            try context.save()
        }
        let suite = "echoes.persistence.check"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(try old.encode([chat("mirror", [search("m", 10)]), chat("stored", [search("a", 0)]), chat("blank9", [])]), forKey: EchoesStorageKeys.conversations)
        defaults.set(try old.encode([song("y"), song("x")]), forKey: EchoesStorageKeys.favorites)
        defaults.set(try old.encode(UserSettingsRecord.fallback), forKey: EchoesStorageKeys.settings)

        let container = try open("app.store")
        let app = NativePersistence(container: container)
        var state = try LegacyData.load(with: app, container: container, defaults: defaults, importsLocalStore: false)
        check(state.conversations.map(\.id) == ["mirror", "stored"], "both copies, no blank chats")
        check(state.kept.map(\.id) == ["x", "y"] && state.kept[0].keptAt == start && state.listens.map(\.id) == ["p"])
        check(state.settings?.theme == "dark" && state.taste?.globalSummary == "Stored taste")
        check(defaults.data(forKey: EchoesStorageKeys.conversations) == nil && defaults.data(forKey: EchoesStorageKeys.favorites) == nil)
        func rows() throws -> [CloudConversation] { try ModelContext(container).fetch(FetchDescriptor<CloudConversation>()) }
        check(try Set(rows().map(\.id)) == ["mirror", "stored", "future"], "an unreadable row is left alone")
        check(try ModelContext(container).fetch(FetchDescriptor<CloudUserState>()).allSatisfy { $0.activeConversationID == nil })
        defaults.set(Data("broken".utf8), forKey: EchoesStorageKeys.conversations)
        _ = try LegacyData.load(with: app, container: container, defaults: defaults, importsLocalStore: false)
        check(defaults.data(forKey: EchoesStorageKeys.conversations) != nil, "an unreadable copy is not thrown away")
        // The old device-only store cannot be opened: what was loaded is still returned, and the import is tried again next time.
        struct Unreadable: Error {}
        let localFile = folder.appendingPathComponent("local.store")
        FileManager.default.createFile(atPath: localFile.path, contents: Data("damaged".utf8))
        let kept = try LegacyData.load(with: app, container: container, defaults: defaults, importsLocalStore: true,
                                       localStore: .init(url: localFile, open: { throw Unreadable() }))
        check(kept.conversations.map(\.id) == ["mirror", "stored"] && kept.settings?.theme == "dark", "a damaged local store hides nothing")
        check(!defaults.bool(forKey: LegacyData.localStoreKey), "the import is not marked as done")
        let imported = try LegacyData.load(with: app, container: container, defaults: defaults, importsLocalStore: true,
                                           localStore: .init(url: localFile, open: { try open("local-good.store") }))
        check(imported.conversations.map(\.id) == ["mirror", "stored"] && defaults.bool(forKey: LegacyData.localStoreKey), "a readable one is imported and marked")
        print("PASS — migration from the earlier store and UserDefaults, damaged local store")

        // Another device writes while the app runs (what a CloudKit import does), then the app saves.
        state = try app.sync(state)
        let other = NativePersistence(container: container)
        var theirs = try other.sync(SyncSnapshot())
        theirs.conversations.append(chat("remote", [search("r", 20)]))
        let position = theirs.conversations.firstIndex { $0.id == "stored" }!
        theirs.conversations[position].searches.append(search("b", 30))
        theirs.conversations[position].updatedAt = start.addingTimeInterval(30)
        theirs = try other.sync(theirs)
        state.conversations.append(chat("local", [search("l", 40)]))
        state = try app.sync(state)
        check(Set(state.conversations.map(\.id)) == ["mirror", "stored", "remote", "local"], "saving keeps imported chats")
        check(state.conversations.first { $0.id == "stored" }!.searches.map(\.id) == ["a", "b"])

        // An unchanged state writes nothing: no upload, no endless exchange between devices.
        func transactions() throws -> Int { try ModelContext(container).fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>()).count }
        _ = try app.sync(state); _ = try other.sync(theirs); state = try app.sync(state); theirs = try other.sync(theirs)
        let before = try transactions()
        for _ in 0..<3 { state = try app.sync(state); theirs = try other.sync(theirs) }
        check(try transactions() == before, "settled devices stop writing")

        // Deletion on one side; the other still holds the chat.
        state.deletions.mark(Deletions.conversation("remote"), at: start.addingTimeInterval(1_000))
        state.conversations.removeAll { $0.id == "remote" }
        state = try app.sync(state)
        theirs = try other.sync(theirs)
        check(!theirs.conversations.contains { $0.id == "remote" })
        theirs = try NativePersistence(container: container).sync(SyncSnapshot(conversations: [chat("remote", [search("r", 20)])]))
        check(!theirs.conversations.contains { $0.id == "remote" }, "a stale copy does not bring it back")
        print("PASS — two writers: imports survive a save, edits are united, deletions hold, no write loop")

        // The same chat in two rows, each with a turn of its own.
        let context = ModelContext(container)
        context.insert(CloudConversation(id: "local", title: "Twin", createdAt: start, updatedAt: start.addingTimeInterval(60),
                                         payload: try SyncCoder.encoder.encode(chat("local", [search("z", 60)]))))
        context.insert(CloudUserState())
        try context.save()
        state = try app.sync(state)
        check(state.conversations.filter { $0.id == "local" }.count == 1)
        check(state.conversations.first { $0.id == "local" }!.searches.map(\.id) == ["l", "z"])
        check(try rows().filter { $0.id == "local" }.count == 1, "one row is left")
        _ = try app.sync(state)
        check(try ModelContext(container).fetchCount(FetchDescriptor<CloudUserState>()) == 1)
        check(state.settings?.theme == "dark" && state.taste?.globalSummary == "Stored taste", "an empty twin resets nothing")

        // Rows vanish without a recorded deletion (iCloud signed out): the open app puts them back.
        let purge = ModelContext(container)
        try purge.delete(model: CloudConversation.self)
        try purge.save()
        state = try app.sync(state)
        check(try Set(rows().map(\.id)) == Set(state.conversations.map(\.id)) && state.conversations.count == 3)

        // A new device pointed at the same data sees all of it.
        check(try NativePersistence(container: container).sync(SyncSnapshot()) .conversations.map(\.id) == state.conversations.map(\.id))
        print("PASS — duplicates folded, purge survived, fresh read equal")

        // The notification the app listens to is really posted for a write from another context.
        var posted = false
        let token = NotificationCenter.default.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: nil) { _ in posted = true }
        let writer = ModelContext(container)
        writer.insert(CloudDeletion(id: "conversation|none", deletedAt: Date()))
        try writer.save()
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        NotificationCenter.default.removeObserver(token)
        check(posted, "store change notification")

        // Size of a long chat, for the CloudKit record limit.
        var long = chat("long", [])
        for turn in 0..<200 {
            var item = search("t\(turn)", Double(turn))
            item = SearchRecord(id: item.id, prompt: item.prompt, timestamp: item.timestamp, emotionalProfile: item.emotionalProfile,
                                songs: (0..<8).map { song("\(turn)-\($0)") }, adjacentInterpretations: [], narrativeReply: String(repeating: "word ", count: 40))
            long.searches.append(item)
        }
        let clock = ContinuousClock.now
        state.conversations.append(long)
        state = try app.sync(state)
        let first = clock.duration(to: .now)
        let again = ContinuousClock.now
        state = try app.sync(state)
        print("PASS — store notification; 200-turn chat \(try SyncCoder.encoder.encode(long).count / 1024) KB, first save \(first), unchanged save \(again.duration(to: .now))")
    }
}
