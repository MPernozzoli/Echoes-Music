import Security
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
#if DEBUG
        if CommandLine.arguments.contains("--ui-results") {
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return try! ModelContainer(for: schema, configurations: [memory])
        }
#endif
#if targetEnvironment(simulator)
        // CloudKit setup can trap asynchronously on simulators without entitlements.
        return localContainer()
#else
#if os(macOS)
        guard let task = SecTaskCreateFromSelf(nil),
              let services = SecTaskCopyValueForEntitlement(task, "com.apple.developer.icloud-services" as CFString, nil) as? [String],
              services.contains("CloudKit") else { return localContainer() }
#endif
        let cloud = ModelConfiguration(
            "EchoesCloud",
            schema: schema,
            cloudKitDatabase: .private("iCloud.it.pernozzoli.Echoes-Music")
        )
        do { return try ModelContainer(for: schema, configurations: [cloud]) }
        catch { return localContainer() }
#endif
    }

    private static func localContainer() -> ModelContainer {
            // The app remains useful without an iCloud account or while the container is unavailable.
            let local = ModelConfiguration("EchoesLocal", schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .none)
            do { return try ModelContainer(for: schema, configurations: [local]) }
            catch { fatalError("Unable to create Echoes data store: \(error.localizedDescription)") }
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
        try syncConversations(conversations)
        try syncFavorites(favorites)
        try syncListens(listens)
        let states = try context.fetch(FetchDescriptor<CloudUserState>())
        let state = states.first ?? CloudUserState()
        if states.isEmpty { context.insert(state) }
        if states.count > 1 { states.dropFirst().forEach(context.delete) }
        state.updatedAt = Date(); state.tastePayload = try encoder.encode(taste); state.settingsPayload = try encoder.encode(settings); state.activeConversationID = activeID
        try context.save()
    }

    private func syncConversations(_ values: [ConversationThread]) throws {
        let existing = try context.fetch(FetchDescriptor<CloudConversation>())
        var byID: [String: CloudConversation] = [:]
        for record in existing {
            if let duplicate = byID.updateValue(record, forKey: record.id) { context.delete(duplicate) }
        }
        for value in values {
            let payload = try encoder.encode(value)
            if let record = byID.removeValue(forKey: value.id) {
                guard record.payload != payload || record.title != value.title || record.updatedAt != value.updatedAt else { continue }
                record.title = value.title
                record.updatedAt = value.updatedAt
                record.payload = payload
            } else {
                context.insert(CloudConversation(
                    id: value.id,
                    title: value.title,
                    createdAt: value.searches.first?.timestamp ?? value.updatedAt,
                    updatedAt: value.updatedAt,
                    payload: payload
                ))
            }
        }
        byID.values.forEach(context.delete)
    }

    private func syncFavorites(_ values: [Song]) throws {
        let existing = try context.fetch(FetchDescriptor<CloudFavorite>())
        var bySongID: [String: CloudFavorite] = [:]
        for record in existing {
            if let duplicate = bySongID.updateValue(record, forKey: record.songID) { context.delete(duplicate) }
        }
        for value in values {
            let payload = try encoder.encode(value)
            if let record = bySongID.removeValue(forKey: value.id) {
                if record.payload != payload { record.payload = payload }
            } else {
                context.insert(CloudFavorite(
                    id: "favorite-\(value.id)", songID: value.id, createdAt: Date(), payload: payload
                ))
            }
        }
        bySongID.values.forEach(context.delete)
    }

    private func syncListens(_ values: [ListenEntry]) throws {
        let existing = try context.fetch(FetchDescriptor<CloudListen>())
        var byID: [String: CloudListen] = [:]
        for record in existing {
            if let duplicate = byID.updateValue(record, forKey: record.id) { context.delete(duplicate) }
        }
        for value in values {
            let payload = try encoder.encode(value)
            if let record = byID.removeValue(forKey: value.id) {
                if record.payload != payload { record.payload = payload }
            } else {
                context.insert(CloudListen(
                    id: value.id, listenedAt: value.listenedAt, songID: value.song.id, payload: payload
                ))
            }
        }
        byID.values.forEach(context.delete)
    }
}
