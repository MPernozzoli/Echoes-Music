import Foundation
import Security
import SwiftData

// The SwiftData store is the only place chats, kept songs, plays, taste and settings live;
// CloudKit mirrors it. Payloads stay small in practice (about 6 KB a turn), and the
// mirroring moves any Data value that would exceed the 1 MB record limit to a CKAsset by itself:
// https://developer.apple.com/documentation/coredata/reading-cloudkit-records-for-core-data
//
// CloudKit has no unique constraint, so one chat can end up in two rows. `rowKey` lets every
// device pick the same row to keep.

@Model
final class CloudConversation {
    var id: String = UUID().uuidString
    var title: String = "New conversation"
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var payload: Data = Data()
    var rowKey: String?

    init(id: String, title: String, createdAt: Date, updatedAt: Date, payload: Data) {
        self.id = id; self.title = title; self.createdAt = createdAt; self.updatedAt = updatedAt; self.payload = payload
        rowKey = UUID().uuidString
    }
}

@Model
final class CloudFavorite {
    var id: String = UUID().uuidString
    var songID: String = ""
    var createdAt: Date = Date()
    var payload: Data = Data()
    var rowKey: String?

    init(id: String, songID: String, createdAt: Date, payload: Data) {
        self.id = id; self.songID = songID; self.createdAt = createdAt; self.payload = payload
        rowKey = UUID().uuidString
    }
}

@Model
final class CloudListen {
    var id: String = UUID().uuidString
    var listenedAt: Date = Date()
    var songID: String = ""
    var payload: Data = Data()
    var rowKey: String?

    init(id: String, listenedAt: Date, songID: String, payload: Data) {
        self.id = id; self.listenedAt = listenedAt; self.songID = songID; self.payload = payload
        rowKey = UUID().uuidString
    }
}

@Model
final class CloudUserState {
    var id: String = "primary"
    var updatedAt: Date = Date()
    var tastePayload: Data = Data()
    var settingsPayload: Data = Data()
    /// No longer used: each device has its own open moment. Always written as nil.
    var activeConversationID: String?
    var rowKey: String?

    init(id: String = "primary") { self.id = id; rowKey = UUID().uuidString }
}

/// What the user deleted, so another device's copy cannot bring it back. See `Deletions`.
@Model
final class CloudDeletion {
    var id: String = ""
    var deletedAt: Date = Date()
    var rowKey: String?

    init(id: String, deletedAt: Date) { self.id = id; self.deletedAt = deletedAt; rowKey = UUID().uuidString }
}

private protocol MirroredRow: PersistentModel { var rowKey: String? { get set } }
extension CloudConversation: MirroredRow {}
extension CloudFavorite: MirroredRow {}
extension CloudListen: MirroredRow {}
extension CloudUserState: MirroredRow {}
extension CloudDeletion: MirroredRow {}

@MainActor
enum NativeModelContainer {
    static let cloudID = "iCloud.it.pernozzoli.Echoes-Music"
    static let schema = Schema([CloudConversation.self, CloudFavorite.self, CloudListen.self, CloudUserState.self, CloudDeletion.self])

    /// The open store is mirrored to the user's private iCloud.
    private(set) static var mirrors = false

    static func make() -> ModelContainer {
        mirrors = false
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
        if let cloud = try? container("EchoesCloud", mirrored: true) {
            mirrors = true
            return cloud
        }
        // Without mirroring the same file still opens, so nothing seems to disappear.
        if let offline = try? container("EchoesCloud", mirrored: false) { return offline }
        UserDefaults.standard.removeObject(forKey: LegacyData.localStoreKey)
        return localContainer()
#endif
    }

    static func container(_ name: String, mirrored: Bool) throws -> ModelContainer {
        let configuration = ModelConfiguration(name, schema: schema, cloudKitDatabase: mirrored ? .private(cloudID) : .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private static func localContainer() -> ModelContainer {
        do { return try container("EchoesLocal", mirrored: false) }
        catch { fatalError("Unable to create Echoes data store: \(error.localizedDescription)") }
    }
}

/// Reads and writes the store. One operation, `sync`: take in what other devices changed,
/// merge it with the app's state, write back only the rows that differ.
@MainActor
final class NativePersistence {
    private let container: ModelContainer
    /// Payload of each row already merged into the app's state. A row that still matches
    /// brings nothing new, so the app's state wins over it.
    private var known: [PersistentIdentifier: Data] = [:]
    /// Encoded form of each value last written, to encode only what changed.
    private var encoded: [String: (value: AnyHashable, data: Data)] = [:]

    init(container: ModelContainer) { self.container = container }

    /// Merges the store into `mine`, saves, and returns the state the app should show.
    func sync(_ mine: SyncSnapshot, now: Date = Date()) throws -> SyncSnapshot {
        // A new context always reads what is in the store now, imports included.
        let context = ModelContext(container)
        context.autosaveEnabled = false
        context.author = "Echoes"

        // A row the app does not hold is always taken in: only a recorded deletion removes it.
        var (chatRows, chats) = try read(CloudConversation.self, held: Set(mine.conversations.map(\.id)), in: context,
                                         id: \.id, payload: \.payload) {
            try? SyncCoder.decoder.decode(ConversationThread.self, from: $0.payload)
        }
        var (keptRows, kept) = try read(CloudFavorite.self, held: Set(mine.kept.map(\.id)), in: context,
                                        id: \.songID, payload: \.payload) { row -> KeptSong? in
            guard var item = try? SyncCoder.decoder.decode(KeptSong.self, from: row.payload) else { return nil }
            if item.keptAt == .distantPast { item.keptAt = row.createdAt }
            return item
        }
        var (listenRows, listens) = try read(CloudListen.self, held: Set(mine.listens.map(\.id)), in: context,
                                             id: \.id, payload: \.payload) {
            try? SyncCoder.decoder.decode(ListenEntry.self, from: $0.payload)
        }
        let states = try context.fetch(FetchDescriptor<CloudUserState>())
        let marks = try context.fetch(FetchDescriptor<CloudDeletion>())

        var theirs = SyncSnapshot()
        for mark in marks { theirs.deletions.mark(mark.id, at: mark.deletedAt) }
        theirs.conversations = chats
        theirs.kept = kept
        theirs.listens = listens

        var merged = SyncMerge.snapshot(mine, theirs, now: now)
        for state in states where known[state.persistentModelID] != state.tastePayload + state.settingsPayload || mine.taste == nil {
            var settings = try? SyncCoder.decoder.decode(UserSettingsRecord.self, from: state.settingsPayload)
            var taste = try? SyncCoder.decoder.decode(UserTasteProfile.self, from: state.tastePayload)
            if state.rowKey == nil {
                // Written by a version without per-value dates: the row's date is the best one there is.
                if settings?.updatedAt == nil { settings?.updatedAt = state.updatedAt }
                if taste?.updatedAt == nil { taste?.updatedAt = state.updatedAt }
            }
            merged.settings = SyncMerge.newest(merged.settings, settings)
            merged.taste = SyncMerge.taste(merged.taste, taste, settings: merged.settings, now: now)
        }

        var written: [(any PersistentModel, Data)] = []

        for thread in merged.conversations {
            let data = try encode(thread, key: "conversation|" + thread.id)
            let row = chatRows.removeValue(forKey: thread.id).map { foldDuplicates($0, in: context) } ?? {
                let row = CloudConversation(id: thread.id, title: thread.title, createdAt: thread.searches.first?.timestamp ?? thread.updatedAt,
                                            updatedAt: thread.updatedAt, payload: data)
                context.insert(row)
                return row
            }()
            if row.payload != data { row.payload = data }
            if row.title != thread.title { row.title = thread.title }
            if abs(row.updatedAt.timeIntervalSince(thread.updatedAt)) >= 1 { row.updatedAt = thread.updatedAt }
            written.append((row, data))
        }
        for item in merged.kept {
            let data = try encode(item, key: "favorite|" + item.id)
            let row = keptRows.removeValue(forKey: item.id).map { foldDuplicates($0, in: context) } ?? {
                let row = CloudFavorite(id: "favorite-\(item.id)", songID: item.id, createdAt: item.keptAt, payload: data)
                context.insert(row)
                return row
            }()
            if row.payload != data { row.payload = data }
            written.append((row, data))
        }
        for item in merged.listens {
            let data = try encode(item, key: "listen|" + item.id)
            let row = listenRows.removeValue(forKey: item.id).map { foldDuplicates($0, in: context) } ?? {
                let row = CloudListen(id: item.id, listenedAt: item.listenedAt, songID: item.song.id, payload: data)
                context.insert(row)
                return row
            }()
            if row.payload != data { row.payload = data }
            written.append((row, data))
        }
        // Whatever is left was read, merged and excluded on purpose: deleted by the user, blank,
        // or beyond the play history limit. Rows that could not be decoded are not in these lists.
        chatRows.values.joined().forEach { context.delete($0) }
        keptRows.values.joined().forEach { context.delete($0) }
        listenRows.values.joined().forEach { context.delete($0) }

        if merged.taste != nil || merged.settings != nil {
            let state = states.isEmpty ? CloudUserState() : foldDuplicates(states, in: context)
            if states.isEmpty { context.insert(state) }
            let taste = try merged.taste.map { try encode($0, key: "taste") } ?? state.tastePayload
            let settings = try merged.settings.map { try encode($0, key: "settings") } ?? state.settingsPayload
            if state.tastePayload != taste { state.tastePayload = taste }
            if state.settingsPayload != settings { state.settingsPayload = settings }
            if state.activeConversationID != nil { state.activeConversationID = nil }
            if state.hasChanges { state.updatedAt = now }
            written.append((state, taste + settings))
        }

        let groups = Dictionary(grouping: marks, by: \.id)
        for (id, date) in merged.deletions.stamps {
            if let rows = groups[id] {
                let row = foldDuplicates(rows, in: context)
                if date.timeIntervalSince(row.deletedAt) >= 1 { row.deletedAt = date }
            } else {
                context.insert(CloudDeletion(id: id, deletedAt: date))
            }
        }
        for (id, rows) in groups where merged.deletions[id] == nil { rows.forEach(context.delete) }

        if context.hasChanges { try context.save() }
        known = Dictionary(written.map { ($0.0.persistentModelID, $0.1) }) { $1 }
        return merged
    }

    /// All readable rows by the id of their value, and the values the app has not merged yet.
    private func read<Row: MirroredRow, Value>(_ type: Row.Type, held: Set<String>, in context: ModelContext, id: (Row) -> String,
                                               payload: (Row) -> Data, decode: (Row) -> Value?) throws -> ([String: [Row]], [Value]) {
        var rows = [String: [Row]](), values = [Value]()
        for row in try context.fetch(FetchDescriptor<Row>()) {
            let key = id(row)
            if !held.contains(key) || known[row.persistentModelID] != payload(row) {
                guard let value = decode(row) else { continue }
                values.append(value)
            }
            rows[key, default: []].append(row)
        }
        return (rows, values)
    }

    private func encode<Value: Codable & Hashable>(_ value: Value, key: String) throws -> Data {
        if let last = encoded[key], last.value == AnyHashable(value) { return last.data }
        let data = try SyncCoder.encoder.encode(value)
        encoded[key] = (AnyHashable(value), data)
        return data
    }

    /// Every device keeps the row with the lowest key. Rows from earlier versions get a key
    /// first and are folded on the next pass, once all devices can see it.
    private func foldDuplicates<Row: MirroredRow>(_ rows: [Row], in context: ModelContext) -> Row {
        let complete = rows.allSatisfy { $0.rowKey != nil }
        for row in rows where row.rowKey == nil { row.rowKey = UUID().uuidString }
        let sorted = rows.sorted { ($0.rowKey ?? "") < ($1.rowKey ?? "") }
        if complete { sorted.dropFirst().forEach(context.delete) }
        return sorted[0]
    }
}

/// Data saved by earlier versions: a JSON copy of everything in UserDefaults, and the store used
/// when iCloud could not be opened. Moved into the store once, then no longer read.
@MainActor
enum LegacyData {
    static let localStoreKey = "echoes.local-store-imported"
    private static let keys = [EchoesStorageKeys.favorites, EchoesStorageKeys.conversations, EchoesStorageKeys.listens,
                               EchoesStorageKeys.tasteProfile, EchoesStorageKeys.settings]

    private struct Lossy<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
    }

    /// `complete` is false when something could not be read: the copy is then left where it is.
    static func mirror(in defaults: UserDefaults) -> (snapshot: SyncSnapshot, complete: Bool)? {
        guard keys.contains(where: { defaults.data(forKey: $0) != nil }) else { return nil }
        var snapshot = SyncSnapshot(), complete = true
        func list<Value: Decodable>(_ key: String) -> [Value] {
            guard let data = defaults.data(forKey: key) else { return [] }
            guard let items = try? SyncCoder.decoder.decode([Lossy<Value>].self, from: data) else { complete = false; return [] }
            let values = items.compactMap(\.value)
            if values.count != items.count { complete = false }
            return values
        }
        func value<Value: Decodable>(_ key: String) -> Value? {
            guard let data = defaults.data(forKey: key) else { return nil }
            let value = try? SyncCoder.decoder.decode(Value.self, from: data)
            if value == nil { complete = false }
            return value
        }
        snapshot.conversations = list(EchoesStorageKeys.conversations)
        snapshot.listens = list(EchoesStorageKeys.listens)
        // The copy has no dates: old ones, in the same order, never beat what the store knows.
        let songs: [Song] = list(EchoesStorageKeys.favorites)
        snapshot.kept = songs.enumerated().map {
            KeptSong(song: $0.element, keptAt: Date(timeIntervalSince1970: 1_000_000_000 - Double($0.offset)))
        }
        snapshot.taste = value(EchoesStorageKeys.tasteProfile)
        if snapshot.taste?.updatedAt == nil { snapshot.taste?.updatedAt = Date(timeIntervalSince1970: 1) }
        snapshot.settings = value(EchoesStorageKeys.settings)
        if snapshot.settings?.updatedAt == nil { snapshot.settings?.updatedAt = Date(timeIntervalSince1970: 1) }
        return (snapshot, complete)
    }

    /// Loads the store, moving earlier data into it. The old copy is removed only after the
    /// store has been read back and holds all of it.
    static func load(with persistence: NativePersistence, container: ModelContainer, defaults: UserDefaults = .standard,
                     importsLocalStore: Bool, localStore: LocalStore? = nil) throws -> SyncSnapshot {
        let mirror = mirror(in: defaults)
        var state = try persistence.sync(mirror?.snapshot ?? SyncSnapshot())
        if let mirror, mirror.complete {
            let stored = try NativePersistence(container: container).sync(SyncSnapshot())
            if holds(stored, all: mirror.snapshot) { keys.forEach(defaults.removeObject) }
        }
        if importsLocalStore, !defaults.bool(forKey: localStoreKey) {
            // The old local store is an addition to what was just loaded. When it cannot be read,
            // what the store and iCloud hold is still shown, and the import is tried again at the next launch.
            do {
                let store = localStore ?? LocalStore(
                    url: ModelConfiguration("EchoesLocal", schema: NativeModelContainer.schema, cloudKitDatabase: .none).url,
                    open: { try NativeModelContainer.container("EchoesLocal", mirrored: false) })
                if FileManager.default.fileExists(atPath: store.url.path) {
                    let local = try NativePersistence(container: store.open()).sync(SyncSnapshot())
                    state = try persistence.sync(SyncMerge.snapshot(state, local))
                }
                defaults.set(true, forKey: localStoreKey)
            } catch {}
        }
        return state
    }

    /// The store earlier versions kept on the device only: where its file is and how to open it.
    struct LocalStore {
        let url: URL
        let open: () throws -> ModelContainer
    }

    private static func holds(_ stored: SyncSnapshot, all old: SyncSnapshot) -> Bool {
        let expected = SyncMerge.snapshot(stored, old)
        return Set(expected.conversations.map(\.id)) == Set(stored.conversations.map(\.id))
            && expected.conversations.allSatisfy { thread in
                stored.conversations.first { $0.id == thread.id }?.searches.count == thread.searches.count
            }
            && Set(expected.kept.map(\.id)) == Set(stored.kept.map(\.id))
            && Set(expected.listens.map(\.id)) == Set(stored.listens.map(\.id))
            && (old.taste == nil || stored.taste != nil) && (old.settings == nil || stored.settings != nil)
    }
}
