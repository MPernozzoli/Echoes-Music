import Foundation
import SwiftData

@Model
final class CloudConversation {
    var id: String = UUID().uuidString
    var title: String = "New conversation"
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var payload: Data = Data()

    init(id: String, title: String, createdAt: Date, updatedAt: Date, payload: Data) {
        self.id = id; self.title = title; self.createdAt = createdAt; self.updatedAt = updatedAt; self.payload = payload
    }
}

@Model
final class CloudFavorite {
    var id: String = UUID().uuidString
    var songID: String = ""
    var createdAt: Date = Date()
    var payload: Data = Data()

    init(id: String, songID: String, createdAt: Date, payload: Data) {
        self.id = id; self.songID = songID; self.createdAt = createdAt; self.payload = payload
    }
}

@Model
final class CloudListen {
    var id: String = UUID().uuidString
    var listenedAt: Date = Date()
    var songID: String = ""
    var payload: Data = Data()

    init(id: String, listenedAt: Date, songID: String, payload: Data) {
        self.id = id; self.listenedAt = listenedAt; self.songID = songID; self.payload = payload
    }
}

@Model
final class CloudUserState {
    var id: String = "primary"
    var updatedAt: Date = Date()
    var tastePayload: Data = Data()
    var settingsPayload: Data = Data()
    var activeConversationID: String?

    init(id: String = "primary") { self.id = id }
}

enum NativeModelContainer {
    static let schema = Schema([CloudConversation.self, CloudFavorite.self, CloudListen.self, CloudUserState.self])

    static func make() -> ModelContainer {
        let cloud = ModelConfiguration(
            "EchoesCloud",
            schema: schema,
            cloudKitDatabase: .private("iCloud.it.pernozzoli.Echoes-Music")
        )
        do { return try ModelContainer(for: schema, configurations: [cloud]) }
        catch {
            // The app remains useful without an iCloud account or while the container is unavailable.
            let local = ModelConfiguration("EchoesLocal", schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .none)
            do { return try ModelContainer(for: schema, configurations: [local]) }
            catch { fatalError("Unable to create Echoes data store: \(error.localizedDescription)") }
        }
    }
}

@MainActor
final class NativePersistence {
    private let context: ModelContext
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(container: ModelContainer) {
        context = container.mainContext
        encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
    }

    func load() -> (conversations: [ConversationThread], favorites: [Song], listens: [ListenEntry], taste: UserTasteProfile?, settings: UserSettingsRecord?, activeID: String?) {
        let conversations = (try? context.fetch(FetchDescriptor<CloudConversation>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]))) ?? []
        let favorites = (try? context.fetch(FetchDescriptor<CloudFavorite>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        let listens = (try? context.fetch(FetchDescriptor<CloudListen>(sortBy: [SortDescriptor(\.listenedAt, order: .reverse)]))) ?? []
        let state = try? context.fetch(FetchDescriptor<CloudUserState>()).first
        return (
            conversations.compactMap { try? decoder.decode(ConversationThread.self, from: $0.payload) },
            favorites.compactMap { try? decoder.decode(Song.self, from: $0.payload) },
            listens.compactMap { try? decoder.decode(ListenEntry.self, from: $0.payload) },
            state.flatMap { try? decoder.decode(UserTasteProfile.self, from: $0.tastePayload) },
            state.flatMap { try? decoder.decode(UserSettingsRecord.self, from: $0.settingsPayload) },
            state?.activeConversationID
        )
    }

    func save(conversations: [ConversationThread], favorites: [Song], listens: [ListenEntry], taste: UserTasteProfile, settings: UserSettingsRecord, activeID: String?) throws {
        try replace(CloudConversation.self, with: conversations.map {
            CloudConversation(id: $0.id, title: $0.title, createdAt: $0.searches.first?.timestamp ?? $0.updatedAt, updatedAt: $0.updatedAt, payload: (try? encoder.encode($0)) ?? Data())
        })
        try replace(CloudFavorite.self, with: favorites.map {
            CloudFavorite(id: "favorite-\($0.id)", songID: $0.id, createdAt: Date(), payload: (try? encoder.encode($0)) ?? Data())
        })
        try replace(CloudListen.self, with: listens.map {
            CloudListen(id: $0.id, listenedAt: $0.listenedAt, songID: $0.song.id, payload: (try? encoder.encode($0)) ?? Data())
        })
        let states = try context.fetch(FetchDescriptor<CloudUserState>())
        let state = states.first ?? CloudUserState()
        if states.isEmpty { context.insert(state) }
        state.updatedAt = Date(); state.tastePayload = try encoder.encode(taste); state.settingsPayload = try encoder.encode(settings); state.activeConversationID = activeID
        try context.save()
    }

    private func replace<T: PersistentModel>(_ type: T.Type, with values: [T]) throws {
        try context.fetch(FetchDescriptor<T>()).forEach(context.delete)
        values.forEach(context.insert)
    }
}
