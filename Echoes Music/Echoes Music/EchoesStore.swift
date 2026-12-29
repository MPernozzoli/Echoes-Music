//
//  EchoesStore.swift
//  Echoes Music
//

import Combine
import CoreData
import Foundation
import SwiftData
import SwiftUI

/// The request being worked on, for the chat it belongs to.
struct SearchRequestState: Identifiable, Equatable {
    let id: String
    let conversationID: String
    let prompt: String
    let surprise: Bool
    /// The stage the engine is really in. Nil until it reports one.
    var stage: DiscoveryStage?
    var stageSince: Date
    /// What kind of request it is, for the lines that keep the wait company. It follows the engine.
    var kind: WaitKind = .mood
    var startedAt = Date()
    /// The cues of the photo that came with it, and what the liquid of the wait is like: chosen from them and
    /// from what the engine reads. Nil until something is known. Only seen, never said, never kept.
    var cues: [String] = []
    var atmosphere: WaitingAtmosphere? = nil

    /// Stable between launches, unlike `hashValue`.
    var seed: UInt64 { id.utf8.reduce(0xCBF29CE484222325) { ($0 ^ UInt64($1)) &* 0x100000001B3 } }

    mutating func breathe(_ reading: WaitingAtmosphere.Reading?, at date: Date = Date()) {
        atmosphere = WaitingAtmosphere.choose(kind: kind, reading: reading, cues: cues,
                                              hour: Calendar.current.component(.hour, from: date), seed: seed) ?? atmosphere
    }
}

/// A request that produced nothing, to render inline in its chat. Not persisted.
struct SearchFailure: Identifiable, Equatable {
    let id: String
    let conversationID: String
    let prompt: String
    let kind: DiscoveryFailure
    let surprise: Bool
    let hadPhoto: Bool
    let date: Date
    /// The cues of the photo that went with the request, so asking again sends them too. Memory only.
    var scene: String? = nil
}

enum SearchOutcome: Equatable {
    case delivered(searchID: String)
    case failed(DiscoveryFailure)
    case cancelled
    /// The day's free requests are used up and this one needed Apple Intelligence. Nothing ran;
    /// `EchoesStore.paywall` holds the request and the words stay in the draft.
    case allowanceExhausted
    /// Empty prompt or another request already running.
    case ignored
}

/// A request that waits for the purchase.
struct PendingRequest: Equatable {
    let conversationID: String
    let prompt: String
    let mode: MusicSearchMode
    let scene: String?
}

/// Present the paywall while `EchoesStore.paywall` is not nil.
struct PaywallRequest: Identifiable, Equatable {
    let id = UUID()
    /// The request that found no allowance left. Nil when the person opened the paywall.
    var pending: PendingRequest?
}

enum LibraryAnalysisStatus: Equatable {
    case notAuthorised
    case never
    case running
    case analysed(Date, songs: Int)
    case failed(Date)
}

@MainActor
final class EchoesStore: ObservableObject {
    /// The running request with its real stage. Nil when idle.
    @Published private(set) var activeRequest: SearchRequestState?
    /// The last failed request of each chat, by conversation id. Cleared by the next request there.
    @Published private(set) var searchFailures: [String: SearchFailure] = [:]
    @Published private(set) var libraryAnalysis: LibraryAnalysisStatus = .never
    private var searchTask: Task<SearchOutcome, Never>?
    private var summaryTasks: [String: Task<Void, Never>] = [:]
    private var summaryTokens: [String: Int] = [:]
    private var pausedSummaries: Set<String> = []
    private var libraryTask: Task<Void, Never>?
    private var memorySummaryTask: Task<Void, Never>?
    /// Set when the iCloud account changes: until then the store is read, not merged with what is in memory.
    private var followsStoreUntil: Date?
    /// Goes up when the memory is cleared or the listening history is turned off: work started before must not write.
    private var memoryGeneration = 0
    private var lastLibraryAttempt: Date?
    @Published var metrics = ImprovementMetrics()
    @Published var selectedSection: AppSection = .moment
    @Published var userSettings: UserSettingsRecord
    /// Kept songs with their date and the moment they came from, newest first.
    @Published private(set) var keptSongs: [KeptSong] = []
    /// Saved moments, last active first. A blank page is never here.
    @Published private(set) var conversations: [ConversationThread] = []
    /// The open moment. On a blank page it is the id the moment will have once something is delivered.
    @Published private(set) var activeConversationID: String
    /// Set when a request needs the purchase, or by `presentPaywall()`. Nil closes the sheet.
    @Published var paywall: PaywallRequest?
    @Published private(set) var listenHistory: [ListenEntry] = []
    @Published private(set) var userTasteProfile: UserTasteProfile = .empty
    @Published var isBootstrapping = false
    @Published var hasBootstrapped = false
    @Published var isLoadingSearch = false
    @Published var globalError: String?

    /// Unsent words of the open moment.
    let draft = MomentDraft()
    /// The photo attached to the draft, with the cues read from it. Cleared whenever the draft is.
    let photo = PhotoAttachment()
    /// Price, purchase, restore and entitlement.
    let purchases = PurchaseStore()
    /// Real iCloud state for Settings: `sync.status.summary`.
    let sync: SyncMonitor
    /// The conversation whose music is playing now, if any. Set by the root view.
    var playingConversationID: () -> String? = { nil }

    private let requestAllowance: RequestAllowance
    private var deletions = Deletions()
    private var blankID: String
    private var drafts: [String: SavedDraft] = [:]
    private var draftSave: Task<Void, Never>?

    private let discoveryEngine: NativeDiscoveryEngine
    private let nativePersistence: NativePersistence?
    private let previewMode: Bool

    init(preview: Bool, modelContainer: ModelContainer? = nil) {
        let blank = UUID().uuidString
        self.blankID = blank
        self.activeConversationID = blank
        self.discoveryEngine = NativeDiscoveryEngine()
        self.nativePersistence = modelContainer.map(NativePersistence.init(container:))
        self.previewMode = preview
        self.sync = SyncMonitor(mirrors: !preview && NativeModelContainer.mirrors, containerID: NativeModelContainer.cloudID)
        self.requestAllowance = RequestAllowance(defaults: preview ? Self.sampleDefaults() : .standard, cloud: preview ? nil : .default)
        self.userSettings = .fallback

#if DEBUG
        if preview { loadSample(SampleScene.current) }
#endif

        if !preview, let nativePersistence, let modelContainer {
            do {
                apply(try LegacyData.load(with: nativePersistence, container: modelContainer,
                                          importsLocalStore: NativeModelContainer.mirrors))
            } catch {
                // The store cannot be read now. What earlier versions saved is still shown.
                if let old = LegacyData.mirror(in: EchoesStorage.defaults) { apply(old.snapshot) }
                globalError = Self.storageProblem(error, opening: true)
            }
            drafts = SavedDraft.current(EchoesStorage.load([String: SavedDraft].self, key: EchoesStorageKeys.drafts, fallback: [:]), now: Date())
            if let last = EchoesStorage.defaults.string(forKey: EchoesStorageKeys.activeConversationID),
               conversations.contains(where: { $0.id == last }) { activeConversationID = last }
            loadDraft(drafts[draftKey])
            draft.onEdit = { [weak self] in self?.scheduleDraftSave() }
            refreshMoment()
            sync.onRemoteChange = { [weak self] in self?.storeChanged() }
            sync.onAccountChange = { [weak self] in self?.accountChanged() }
            EchoesStorage.removeAccountLeftovers()
        }
        discoveryEngine.usesListeningHistory = usesAppleMusicHistory
        if let memory = userTasteProfile.memory, let date = memory.libraryAnalysedAt {
            libraryAnalysis = .analysed(date, songs: memory.librarySongCount ?? 0)
        }
    }

    /// Sample data counts its requests in a store of its own, emptied at each launch.
    private static func sampleDefaults() -> UserDefaults {
        let name = "echoes.sample"
        UserDefaults().removePersistentDomain(forName: name)
        return UserDefaults(suiteName: name) ?? .standard
    }

    var preferredColorScheme: ColorScheme? {
        userSettings.themePreference.colorScheme
    }

    var favorites: [Song] { keptSongs.map(\.song) }

    /// The open moment, or nil on a blank page.
    var activeConversation: ConversationThread? {
        conversations.first { $0.id == activeConversationID }
    }

    /// Nothing delivered yet in the open moment. A first request may be running or have failed in it.
    var isBlankMoment: Bool { activeConversation == nil }

    /// Free requests left today, or unlimited. Follows midnight, other devices and the purchase.
    var allowance: AllowanceStatus { requestAllowance.status(isUnlimited: purchases.isUnlimited) }

    func bootstrap() async {
        guard !hasBootstrapped, !isBootstrapping else { return }
        isBootstrapping = true
        defer {
            isBootstrapping = false
            hasBootstrapped = true
        }

        guard !previewMode else { return }

        Diagnostics.shared.configure(metrics.enabled, startup: true)
        metrics.record(.launch)
        purchases.start()
        // Local SwiftData is immediately available; CloudKit synchronizes opportunistically.
        prepareDiscovery()
        refreshLibraryAnalysis()
    }

    func updateTheme(_ theme: EchoesTheme) async {
        userSettings.theme = theme.rawValue
        userSettings.updatedAt = Date()
        persist()
    }

    func updateDescriptionLanguage(_ language: DescriptionLanguage) async {
        userSettings.descriptionLanguage = language.rawValue
        userSettings.updatedAt = Date()
        persist()
        prepareDiscovery()
    }

    func updateSyncFavoritesEchoesPlaylist(_ enabled: Bool) async {
        userSettings.syncFavoritesEchoesPlaylist = enabled
        userSettings.updatedAt = Date()
        persist()
    }

    // MARK: Moments

    /// Opens the blank page. There is only one, and it keeps its unsent words.
    /// A request still running in it goes on and becomes a moment of its own.
    func newMoment() {
        if activeRequest?.conversationID == blankID {
            // Its words are being answered: the new page starts empty.
            stashDraft()
            drafts[Self.blankDraft] = nil
            blankID = UUID().uuidString
            open(blankID, stashing: false)
        } else {
            open(blankID)
        }
        // An old failure does not belong on a new page.
        searchFailures[blankID] = nil
    }

    /// Opens a saved moment, or the one a request is running in.
    func selectConversation(_ id: String) {
        guard conversations.contains(where: { $0.id == id }) || activeRequest?.conversationID == id else { return }
        open(id)
    }

    /// Removes a moment on every device. If it was open, a blank page takes its place.
    func deleteConversation(_ id: String) {
        guard let thread = conversations.first(where: { $0.id == id }) else { return }
        if activeRequest?.conversationID == id { cancelSearch() }
        forget(id)
        // Not earlier than its last turn, whatever this device's clock says.
        deletions.mark(Deletions.conversation(id), at: max(Date(), thread.searches.map(\.timestamp).max() ?? .distantPast))
        conversations.removeAll { $0.id == id }
        if activeConversationID == id { open(blankID, stashing: false) }
        persist()
    }

    /// Call when the app comes back to the foreground: takes in what other devices did and opens a
    /// blank page if the moment has gone cold (`MomentRule.staysCurrent`).
    func resume() {
        guard !previewMode else { return }
        // The account may have changed while the app was in the background: then nothing in memory is written.
        if sync.accountSwitched() { accountChanged() } else { persist() }
        requestAllowance.refresh()
        sync.refreshAccount()
        refreshMoment()
    }

    /// Call when the app leaves the foreground.
    func suspend() {
        guard !previewMode else { return }
        saveDrafts()
    }

    private func refreshMoment(now: Date = Date()) {
        if draft.saved != nil, !MomentRule.isCurrent(draft.editedAt, now: now) { loadDraft(nil) }
        drafts = SavedDraft.current(drafts, now: now)
        guard let thread = activeConversation else { return }
        let last = MomentRule.lastActivity(in: thread, listens: listenHistory, failure: searchFailures[thread.id]?.date)
        if MomentRule.opensFresh(lastActivity: last, draftEditedAt: draft.editedAt, playing: playingConversationID() == thread.id,
                                 busy: activeRequest?.conversationID == thread.id, now: now) {
            open(blankID)
        }
    }

    private func open(_ id: String, stashing: Bool = true) {
        guard id != activeConversationID else { return }
        if stashing { stashDraft() }
        activeConversationID = id
        loadDraft(SavedDraft.current(drafts, now: Date())[draftKey])
        rememberOpenMoment()
        saveDrafts()
    }

    private func rememberOpenMoment() {
        guard !previewMode else { return }
        // Local on purpose: each device has its own open moment.
        EchoesStorage.defaults.set(isBlankMoment ? nil : activeConversationID, forKey: EchoesStorageKeys.activeConversationID)
    }

    private func forget(_ id: String) {
        summaryTasks[id]?.cancel()
        pausedSummaries.remove(id)
        searchFailures[id] = nil
        drafts[id] = nil
    }

    // MARK: Drafts

    private static let blankDraft = "blank"
    private var draftKey: String { activeConversationID == blankID ? Self.blankDraft : activeConversationID }

    private func stashDraft() { drafts[draftKey] = draft.saved }

    /// Other words take the place of the draft: the attached photo and its cues leave with the old ones.
    private func loadDraft(_ saved: SavedDraft?) {
        draft.load(saved)
        photo.reset()
    }

    private func saveDrafts() {
        guard !previewMode else { return }
        draftSave?.cancel()
        draftSave = nil
        stashDraft()
        EchoesStorage.save(drafts, key: EchoesStorageKeys.drafts)
    }

    private func scheduleDraftSave() {
        guard draftSave == nil else { return }
        draftSave = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            self?.saveDrafts()
        }
    }

    // MARK: Paywall

    func presentPaywall() { paywall = PaywallRequest() }

    /// Closes the paywall and sends the request that was waiting, if there was one.
    @discardableResult
    func continueAfterPurchase() async -> SearchOutcome {
        let pending = paywall?.pending
        paywall = nil
        guard let pending else { return .ignored }
        if pending.mode != .lucky { selectConversation(pending.conversationID) }
        // The answer appears in the chat, wherever the request was made from.
        selectedSection = .moment
        return await runSearch(prompt: pending.prompt, mode: pending.mode, scene: pending.scene)
    }

    /// `origin`: the moment the song was proposed in, shown next to it among the kept songs.
    func toggleFavorite(_ song: Song, origin: MomentReference? = nil) {
        if let kept = keptSongs.first(where: { $0.id == song.id }) {
            metrics.record(.favoriteRemoved)
            deletions.mark(Deletions.favorite(song.id), at: max(Date(), kept.keptAt))
            keptSongs.removeAll { $0.id == song.id }
            remember { $0.noteKept(song, added: false) }
        } else {
            metrics.record(.favoriteAdded)
            // Stored dates have whole seconds: always later than the removal it follows.
            let removed = deletions.favorite(song.id).map { $0.addingTimeInterval(1) } ?? .distantPast
            keptSongs.insert(KeptSong(song: song, keptAt: max(Date(), removed), origin: origin), at: 0)
            remember { $0.noteKept(song, added: true) }
        }
        persist()
    }

    func isFavorite(_ song: Song) -> Bool {
        keptSongs.contains { $0.id == song.id }
    }

    func clearFavorites() {
        deletions.mark(Deletions.allFavorites, at: max(Date(), keptSongs.map(\.keptAt).max() ?? .distantPast))
        keptSongs.removeAll()
        persist()
    }

    /// What a play has shown so far (`ListeningMeter` has the rules). Starting is only counted;
    /// the memory learns from a play that settled, a meaningful listen, or an early skip.
    func recordListening(_ event: ListeningEvent, song: Song, prompt: String, conversationID: String, searchID: String) {
        switch event {
        case .started:
            metrics.record(.listen)
            if metrics.enabled, let result = conversations.first(where: { $0.id == conversationID })?.searches.first(where: { $0.id == searchID }),
               let rank = result.songs.firstIndex(where: { $0.id == song.id }) {
                metrics.record(rank == 0 ? .rank1 : rank < 3 ? .rank2to3 : .rank4plus)
            }
            return
        case .settled:
            recordListen(song: song, prompt: prompt, conversationID: conversationID, searchID: searchID)
        case .listened:
            metrics.record(.listenCompleted)
            noteListening(.listened, song: song, conversationID: conversationID, searchID: searchID)
        case .skipped:
            metrics.record(.skip)
            noteListening(.skipped, song: song, conversationID: conversationID, searchID: searchID)
        }
        remember { $0.noteListening(event, song: song) }
        persist()
    }

    /// Keeps what a play showed with the result it came from, so the chat learns from it as a weak
    /// signal below explicit answers. A song heard through stays so even if skipped another time.
    private func noteListening(_ signal: ListeningSignal, song: Song, conversationID: String, searchID: String) {
        guard let threadIndex = conversations.firstIndex(where: { $0.id == conversationID }),
              let searchIndex = conversations[threadIndex].searches.firstIndex(where: { $0.id == searchID }) else { return }
        var thread = conversations[threadIndex]
        var search = thread.searches[searchIndex]
        // A play of another edition belongs to the row that shows it.
        guard let row = search.songs.first(where: { row in
            row.id == song.id || (row.alternateVersions ?? []).contains { $0.id == song.id }
        }) else { return }
        let merged = ListeningSignal.merged(search.listening, [row.id: signal])
        guard merged != search.listening else { return }
        search.listening = merged
        thread.searches[searchIndex] = search
        thread.conversationMemory = (thread.conversationMemory ?? .blank()).reconciled(with: thread.searches)
        conversations[threadIndex] = thread
    }

    /// Adds a play to "Recently Played". A replay within 90 seconds stays one row.
    private func recordListen(song: Song, prompt: String, conversationID: String, searchID: String) {
        if let latest = listenHistory.first,
           latest.song.id == song.id,
           latest.conversationID == conversationID,
           latest.searchID == searchID,
           Date().timeIntervalSince(latest.listenedAt) < 90 {
            return
        }

        let entry = ListenEntry(
            id: UUID().uuidString,
            listenedAt: max(Date(), deletions[Deletions.allListens].map { $0.addingTimeInterval(1) } ?? .distantPast),
            conversationID: conversationID,
            searchID: searchID,
            prompt: prompt,
            song: song
        )
        listenHistory.insert(entry, at: 0)
        listenHistory = Array(listenHistory.prefix(SyncMerge.listenLimit))
    }

    func clearListenHistory() {
        deletions.mark(Deletions.allListens, at: max(Date(), listenHistory.first?.listenedAt ?? .distantPast))
        listenHistory.removeAll()
        persist()
    }

    func renameConversation(_ id: String, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].title = String(trimmed.prefix(80))
        conversations[index].titleUpdatedAt = Date()
        persist()
    }

    // MARK: Discovery

    /// Loads the on-device model ahead of the first request. Cheap to call again.
    func prepareDiscovery() {
        guard !previewMode else { return }
        discoveryEngine.prewarm(language: userSettings.descriptionPreference)
    }

    /// Runs one request in the open moment. A surprise always starts a new one. Returns when it is delivered, failed or cancelled.
    /// A failure is published in `searchFailures` for that chat, never as `globalError`.
    /// A cancelled request leaves no record and no failure.
    @discardableResult
    func runSearch(prompt: String, mode: MusicSearchMode = .search, scene: String? = nil) async -> SearchOutcome {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if mode == .search, trimmed.isEmpty { return .ignored }
        if isLoadingSearch { return .ignored }

        // One request at a time, also while the purchase is being checked.
        isLoadingSearch = true
        if !allowance.canInterpret { await purchases.refreshEntitlement() }
        if mode == .lucky {
            if !allowance.canInterpret, discoveryEngine.intelligenceAvailable {
                isLoadingSearch = false
                paywall = PaywallRequest(pending: PendingRequest(conversationID: activeConversationID, prompt: "", mode: mode, scene: scene))
                return .allowanceExhausted
            }
            if !isBlankMoment { open(blankID) }
        }
        let conversationID = activeConversationID

        // The model serves one thing at a time: a request always goes before background summaries.
        pauseSummaries()
        searchFailures[conversationID] = nil
        let requestID = UUID().uuidString
        activeRequest = SearchRequestState(id: requestID, conversationID: conversationID,
                                           prompt: mode == .lucky ? "" : trimmed, surprise: mode == .lucky,
                                           stage: nil, stageSince: Date(),
                                           kind: Self.waitKind(mode: mode, prompt: trimmed, photo: scene != nil,
                                                               followsUp: !isBlankMoment),
                                           cues: scene?.components(separatedBy: ", ") ?? [])
        // A photo or a surprise already says what the wait is like; words say it once they are read.
        activeRequest?.breathe(nil)
        let task = Task {
            await self.performSearch(requestID: requestID, conversationID: conversationID, prompt: trimmed,
                                     mode: mode, scene: scene)
        }
        searchTask = task
        let outcome = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        searchTask = nil
        activeRequest = nil
        isLoadingSearch = false
        if case .allowanceExhausted = outcome {
            paywall = PaywallRequest(pending: PendingRequest(conversationID: conversationID, prompt: trimmed, mode: mode, scene: scene))
        }
        settleDraft(outcome, prompt: trimmed, scene: scene, conversationID: conversationID)
        resumeSummaries()
        prepareDiscovery()
        if case .delivered = outcome { refreshLibraryAnalysis() }
        return outcome
    }

    /// The words leave the draft only once they have been answered. If their blank page was left
    /// behind and nothing came of it, they go back to the current blank page.
    private func settleDraft(_ outcome: SearchOutcome, prompt: String, scene: String?, conversationID: String) {
        let open = conversationID == activeConversationID
        if case .delivered = outcome {
            if open, draft.text.trimmingCharacters(in: .whitespacesAndNewlines) == prompt || scene != nil && photo.cues == scene {
                loadDraft(nil)
            } else if drafts[conversationID]?.text.trimmingCharacters(in: .whitespacesAndNewlines) == prompt {
                drafts[conversationID] = nil
            }
        } else if !open, conversationID != blankID, !prompt.isEmpty,
                  deletions[Deletions.conversation(conversationID)] == nil, !conversations.contains(where: { $0.id == conversationID }) {
            searchFailures[conversationID] = nil
            if activeConversationID == blankID, draft.text.isEmpty { draft.text = prompt }
            else if activeConversationID != blankID, drafts[Self.blankDraft] == nil {
                drafts[Self.blankDraft] = SavedDraft(text: prompt, editedAt: Date())
            }
        }
        saveDrafts()
    }

    /// The kind of wait, from what the words alone show before the engine starts. The engine then
    /// says what it understood (`DiscoveryEvent.understood`) and the lines follow it.
    static func waitKind(mode: MusicSearchMode, prompt: String, photo: Bool, followsUp: Bool) -> WaitKind {
        if mode == .lucky { return .surprise }
        if photo { return .photo }
        let guess = ListeningRequest.parse(prompt).mode
        if followsUp, ChatRefinement.isFollowUp(prompt), !guess.comparison { return .refine }
        // A bare title-like phrase is only known once the catalogue has answered.
        return waitKind(guess == .automatic ? .mood : guess, followsUp: followsUp)
    }

    /// Without Apple Intelligence a description is matched word by word; a named song, album or artist is still looked up.
    static func waitKind(_ kind: ListeningMode, followsUp: Bool) -> WaitKind {
        switch kind {
        case .song, .artist, .album, .automatic: return .exact
        case .melody: return .melody
        case .voice: return .voice
        case .genre: return .genre
        case .lyrics: return .lyrics
        case .similar: return .similar
        case .mood: return IntelligenceStatus.current != .available ? .keyword : followsUp ? .refine : .mood
        }
    }

    /// Stops the running request. It leaves no record; the caller restores the words if it wants to.
    func cancelSearch() {
        searchTask?.cancel()
#if DEBUG
        if previewMode { endSampleWait(with: nil) }
#endif
    }

    func dismissSearchFailure(conversationID: String) {
        searchFailures[conversationID] = nil
    }

    private func performSearch(requestID: String, conversationID: String, prompt trimmed: String,
                               mode: MusicSearchMode, scene: String?) async -> SearchOutcome {
        let trace = ModelTrace()
        let generation = metrics.generation
        let started = ContinuousClock.now
        func measure(_ result: Result<NativeDiscoveryResult, Error>) {
            metrics.search(generation: generation, model: trace.category, lucky: mode == .lucky,
                           photo: scene != nil, elapsed: started.duration(to: .now), result: result)
        }
        do {
            let thread = conversations.first { $0.id == conversationID } ?? .blank(id: conversationID)
            // Chats saved before the memory existed get it rebuilt from what they showed.
            let memory = thread.searches.isEmpty ? thread.conversationMemory
                : (thread.conversationMemory ?? .blank()).reconciled(with: thread.searches)
            // A surprise keeps away from what was proposed lately; so does a request for music the person does not know.
            let recent = ProposalIndex.recent(in: conversations, since: Date().addingTimeInterval(-30 * 86_400))
            discoveryEngine.usesListeningHistory = usesAppleMusicHistory
            let response = try await ModelTrace.$current.withValue(trace) {
                try await discoveryEngine.discover(
                    prompt: trimmed,
                    mode: mode,
                    language: userSettings.descriptionPreference,
                    memory: memory,
                    history: thread.searches,
                    taste: userTasteProfile.personalised(favorites: favorites, history: listenHistory),
                    scene: scene,
                    recent: recent,
                    mayInterpret: allowance.canInterpret,
                    progress: { [weak self] event in self?.apply(event, to: requestID) }
                )
            }
            try Task.checkCancellation()

            measure(.success(response))
            let result = SearchRecord(
                ordering: response.ordering,
                styleEstimate: response.styleEstimate,
                lyricsChecked: response.lyricsChecked,
                withheldCount: response.withheld,
                limitedByExclusion: response.limitedByExclusion,
                surprise: mode == .lucky,
                listeningMode: response.listeningMode,
                reference: response.reference,
                hadPhoto: scene != nil,
                usedIntelligence: response.usedIntelligence,
                id: UUID().uuidString,
                prompt: mode == .lucky ? "Surprise me" : trimmed,
                timestamp: Date(),
                emotionalProfile: response.emotionalProfile,
                songs: response.songs,
                adjacentInterpretations: response.adjacentInterpretations,
                narrativeReply: response.narrativeReply
            )

            // Every chat enriches the shared memory: the kind of request and its musical categories.
            let insight = response.insight
            remember { $0.noteRequest(kind: insight.kind, genres: insight.genres, eras: insight.eras, languages: insight.languages) }
            mergeUserTaste(response.tasteUpdate, save: false)
            mergeSearchResult(result, into: conversationID, memory: response.conversationMemory)
            // Without a limit nothing is counted: the count syncs, and would use up the free requests of a device that has one.
            if AllowanceLedger.counts(result.ordering, songs: result.songs.count), !previewMode, !purchases.isUnlimited { requestAllowance.record() }
            scheduleSummary(for: conversationID)
            return .delivered(searchID: result.id)
        } catch NativeDiscoveryError.allowanceExhausted {
            return .allowanceExhausted
        } catch {
            measure(.failure(error))
            guard !Task.isCancelled, let kind = DiscoveryFailure(error) else { return .cancelled }
            searchFailures[conversationID] = SearchFailure(
                id: requestID, conversationID: conversationID, prompt: mode == .lucky ? "" : trimmed, kind: kind,
                surprise: mode == .lucky, hadPhoto: scene != nil, date: Date(), scene: scene)
            return .failed(kind)
        }
    }

    private func apply(_ event: DiscoveryEvent, to requestID: String) {
        guard var request = activeRequest, request.id == requestID else { return }
        switch event {
        case .stage(let stage):
            request.stage = stage
            request.stageSince = Date()
        case .reading(let reading):
            // What the model read is never shown or said: it only decides what the liquid of the wait is like.
            request.breathe(WaitingAtmosphere.Reading(energy: reading.energy, intimacy: reading.intimacy, catharsis: reading.catharsis,
                                                      tension: reading.tension, words: [reading.mood] + reading.themes))
        case .understood(let kind):
            guard !request.surprise, request.kind != .photo else { return }
            let known = Self.waitKind(kind, followsUp: request.kind == .refine)
            guard known != request.kind else { return }
            request.kind = known
        }
        activeRequest = request
    }

    // MARK: Feedback

    /// The listener's answer for a song of one result, or nil if none was given.
    func feedback(for song: Song, searchID: String, conversationID: String) -> SongVerdict? {
        conversations.first { $0.id == conversationID }?.searches.first { $0.id == searchID }?.feedback?[song.id]
    }

    /// Records whether a proposed song is what the listener was looking for. Nil clears the answer.
    /// It counts from the next request in that chat, moves the shared memory a little, and is
    /// reported to analytics as fixed categories only if the user opted in.
    func setFeedback(_ verdict: SongVerdict?, for song: Song, searchID: String, conversationID: String) {
        guard let threadIndex = conversations.firstIndex(where: { $0.id == conversationID }),
              let searchIndex = conversations[threadIndex].searches.firstIndex(where: { $0.id == searchID }) else { return }
        var thread = conversations[threadIndex]
        var search = thread.searches[searchIndex]
        // An answer about another edition belongs to the row that shows it.
        guard let rank = search.songs.firstIndex(where: { row in
            row.id == song.id || (row.alternateVersions ?? []).contains { $0.id == song.id }
        }) else { return }
        let row = search.songs[rank]
        let previous = search.feedback?[row.id]
        guard previous != verdict else { return }
        var answers = search.feedback ?? [:]
        answers[row.id] = verdict
        search.feedback = answers.isEmpty ? nil : answers
        search.feedbackDates = (search.feedbackDates ?? [:]).merging([row.id: Date()]) { $1 }
        thread.searches[searchIndex] = search
        thread.conversationMemory = (thread.conversationMemory ?? .blank()).reconciled(with: thread.searches)
        conversations[threadIndex] = thread
        remember { $0.noteVerdict(from: previous, to: verdict, song: row, mood: search.emotionalProfile.mood) }
        metrics.feedback(verdict, rank: rank, mode: search.listeningMode, surprise: search.surprise == true,
                         ordering: search.ordering, energy: search.emotionalProfile.energy)
        persist()
        scheduleSummary(for: conversationID, delay: .seconds(4))
    }

    /// Remembers which edition a row shows and plays in this moment. The row's own recording clears it.
    func chooseVersion(_ version: Song, for row: Song, searchID: String, conversationID: String) {
        guard let threadIndex = conversations.firstIndex(where: { $0.id == conversationID }),
              let searchIndex = conversations[threadIndex].searches.firstIndex(where: { $0.id == searchID }) else { return }
        var chosen = conversations[threadIndex].searches[searchIndex].chosenVersions ?? [:]
        chosen[row.id] = version.id == row.id ? nil : version.id
        guard chosen != conversations[threadIndex].searches[searchIndex].chosenVersions ?? [:] else { return }
        conversations[threadIndex].searches[searchIndex].chosenVersions = chosen.isEmpty ? nil : chosen
        // Stamped also when the row goes back to its own recording, so another device does not bring the old pick back.
        let dates = conversations[threadIndex].searches[searchIndex].chosenVersionDates ?? [:]
        conversations[threadIndex].searches[searchIndex].chosenVersionDates = dates.merging([row.id: Date()]) { $1 }
        persist()
    }

    /// Sets the answer, or clears it when it is already the current one.
    func toggleFeedback(_ verdict: SongVerdict, for song: Song, searchID: String, conversationID: String) {
        let current = feedback(for: song, searchID: searchID, conversationID: conversationID)
        setFeedback(current == verdict ? nil : verdict, for: song, searchID: searchID, conversationID: conversationID)
    }

    // MARK: User memory

    /// Shared memory of all chats, the Apple Music library and listening. On device and private iCloud only.
    var userMemory: UserMemory { userTasteProfile.memory ?? UserMemory() }

    private func remember(_ change: (inout UserMemory) -> Void) {
        var memory = userMemory
        change(&memory)
        userTasteProfile.memory = memory
    }

    /// Forgets everything learned about the person's taste. The Apple Music library is analysed again later.
    func clearUserMemory() {
#if DEBUG
        if previewMode {
            userTasteProfile.memory = UserMemory()
            return
        }
#endif
        libraryTask?.cancel()
        // A summary being written was drawn from what is now forgotten: none of them may land.
        memoryGeneration += 1
        memorySummaryTask?.cancel()
        for task in summaryTasks.values { task.cancel() }
        pausedSummaries = []
        var memory = UserMemory()
        memory.clear()
        userTasteProfile = UserTasteProfile(globalSummary: "", userStandardAxes: .empty, genreAffinityTags: [],
                                            preferredLanguages: [], memory: memory, updatedAt: Date())
        lastLibraryAttempt = nil
        libraryAnalysis = MusicLibraryInsight.authorised ? .never : .notAuthorised
        persist()
    }

    /// "Use my Apple Music listening history". On unless the person turned it off.
    var usesAppleMusicHistory: Bool { userSettings.useAppleMusicHistory ?? true }

    func setUseAppleMusicHistory(_ enabled: Bool) {
        guard enabled != usesAppleMusicHistory else { return }
        userSettings.useAppleMusicHistory = enabled
        userSettings.updatedAt = Date()
        if enabled {
            discoveryEngine.usesListeningHistory = true
            persist()
            restartLibraryAnalysis()
        } else {
            // Turning it off removes what was imported, and the words written from it: the summary
            // is emptied with a stamp of its own, so no other device brings the old one back, and
            // written again from what is left. The library is read again without anything about playing.
            memoryGeneration += 1
            remember { memory in
                memory.remove(source: .appleMusic)
                memory.summary = nil
                memory.summaryUpdatedAt = Date()
            }
            discoveryEngine.usesListeningHistory = false
            persist()
            rewriteMemorySummary()
            restartLibraryAnalysis()
        }
    }

    /// The switch changed what the analysis may read: one that is running stops, and a new one starts.
    private func restartLibraryAnalysis() {
        let running = libraryTask
        running?.cancel()
        Task { [weak self] in
            await running?.value
            self?.refreshLibraryAnalysis(force: true)
        }
    }

    /// Writes the summary of the shared memory again from the signals it still holds.
    private func rewriteMemorySummary() {
        memorySummaryTask?.cancel()
        guard !previewMode, !userMemory.entries.isEmpty else { return }
        let generation = memoryGeneration
        let notes = """
        Summary so far: none
        Signals: \(userMemory.fallbackSummary())
        """
        memorySummaryTask = Task { [weak self] in
            guard let self, let written = await self.discoveryEngine.userSummary(input: notes),
                  !Task.isCancelled, self.memoryGeneration == generation else { return }
            self.remember { memory in
                memory.summary = written
                memory.summaryUpdatedAt = Date()
                memory.compact()
            }
            self.persist()
        }
    }

    /// Analyses the Apple Music library (and recent listening, if allowed) in the background.
    /// At most once a day unless forced. Never asks for access and never delays a search.
    func refreshLibraryAnalysis(force: Bool = false) {
        guard !previewMode, libraryTask == nil else { return }
        guard MusicLibraryInsight.authorised else {
            libraryAnalysis = .notAuthorised
            return
        }
        if libraryAnalysis == .notAuthorised { libraryAnalysis = .never }
        let now = Date()
        if !force {
            if let last = userMemory.libraryAnalysedAt, now.timeIntervalSince(last) < 86_400 { return }
            if let attempt = lastLibraryAttempt, now.timeIntervalSince(attempt) < 3_600 { return }
        }
        lastLibraryAttempt = now
        libraryAnalysis = .running
        let listening = usesAppleMusicHistory
        let generation = memoryGeneration
        libraryTask = Task { [weak self] in
            defer { self?.libraryTask = nil }
            do {
                let library = try await MusicLibraryInsight.library(listening: listening)
                try Task.checkCancellation()
                // The switch was turned or the memory cleared meanwhile: this reading is not used.
                guard let self, self.usesAppleMusicHistory == listening, self.memoryGeneration == generation else { throw CancellationError() }
                var history: [ListeningSample]?
                if self.usesAppleMusicHistory {
                    history = try? await MusicLibraryInsight.recentlyPlayed()
                    try Task.checkCancellation()
                }
                self.remember { memory in
                    memory.foldLibrary(library)
                    // The setting may have been turned off while the import was running.
                    if let history, self.usesAppleMusicHistory, self.memoryGeneration == generation { memory.foldHistory(history) }
                }
                self.libraryAnalysis = .analysed(Date(), songs: library.count)
                self.persist()
            } catch {
                guard let self else { return }
                if Task.isCancelled || error is CancellationError {
                    // Stopped on purpose (memory cleared, switch turned): the line says what the memory holds now,
                    // never what it held before.
                    if self.libraryAnalysis == .running {
                        self.libraryAnalysis = self.userMemory.libraryAnalysedAt.map { .analysed($0, songs: self.userMemory.librarySongCount ?? 0) } ?? .never
                    }
                } else {
                    self.libraryAnalysis = .failed(Date())
                }
            }
        }
    }

    // MARK: Background summaries

    private func pauseSummaries() {
        for (id, task) in summaryTasks {
            task.cancel()
            pausedSummaries.insert(id)
        }
    }

    private func resumeSummaries() {
        let ids = pausedSummaries
        pausedSummaries = []
        for id in ids where conversations.contains(where: { $0.id == id }) { scheduleSummary(for: id) }
    }

    /// Compacts a chat's memory with the on-device model after its result is on screen, then
    /// folds the chat into the shared user memory. One task per chat at a time: a newer
    /// one cancels the older and waits for it to end. Without the model the deterministic
    /// rolling summary already in the memory stays.
    private func scheduleSummary(for conversationID: String, delay: Duration = .seconds(1)) {
        guard !previewMode else { return }
        let previous = summaryTasks[conversationID]
        previous?.cancel()
        let token = (summaryTokens[conversationID] ?? 0) + 1
        summaryTokens[conversationID] = token
        summaryTasks[conversationID] = Task { [weak self] in
            await previous?.value
            defer {
                if let self, self.summaryTokens[conversationID] == token {
                    self.summaryTasks[conversationID] = nil
                    self.summaryTokens[conversationID] = nil
                }
            }
            guard (try? await Task.sleep(for: delay)) != nil, let self, !self.isLoadingSearch,
                  let thread = self.conversations.first(where: { $0.id == conversationID }),
                  let memory = thread.conversationMemory else { return }
            let turns = memory.turnCount
            let covered = memory.summarizedTurns ?? 0
            let pending = thread.searches.suffix(max(1, min(6, turns - covered)))
            let input = ConversationMemory.compactionInput(memory: memory, searches: Array(pending))
            guard let summary = await self.discoveryEngine.chatSummary(input: input), !Task.isCancelled,
                  let index = self.conversations.firstIndex(where: { $0.id == conversationID }),
                  var current = self.conversations[index].conversationMemory, current.turnCount == turns else { return }
            current.threadSummary = summary
            current.summarizedTurns = turns
            self.conversations[index].conversationMemory = current.bounded()

            // Fold this chat into the written summary of the shared memory.
            let known = self.userMemory
            let generation = self.memoryGeneration
            let notes = """
            Summary so far: \(known.summary ?? "none")
            Signals: \(known.fallbackSummary())
            Latest chat: \(summary)
            """
            // Cleared here or on another device while the model was writing: those words describe a memory that is gone.
            if let written = await self.discoveryEngine.userSummary(input: notes), !Task.isCancelled,
               self.memoryGeneration == generation, self.userMemory.clearedAt == known.clearedAt {
                self.remember { memory in
                    memory.summary = written
                    memory.summaryUpdatedAt = Date()
                    memory.compact()
                }
            }
            self.persist()
        }
    }

    private func mergeSearchResult(_ result: SearchRecord, into conversationID: String, memory: ConversationMemory?) {
        if let index = conversations.firstIndex(where: { $0.id == conversationID }) {
            var thread = conversations[index]
            thread.updatedAt = result.timestamp
            thread.searches.append(result)
            if thread.searches.count == 1 {
                thread.title = title(for: result)
            }
            // The chat is the source of truth for verdicts and for what was shown.
            thread.conversationMemory = (memory ?? thread.conversationMemory ?? .blank()).reconciled(with: thread.searches)
            conversations[index] = thread
        } else {
            let created = ConversationThread(
                id: conversationID,
                title: title(for: result),
                updatedAt: result.timestamp,
                searches: [result],
                conversationMemory: (memory ?? .blank()).reconciled(with: [result])
            )
            conversations.insert(created, at: 0)
            if conversationID == blankID {
                // The page became a moment. What is typed on it now is its follow-up.
                drafts[Self.blankDraft] = nil
                blankID = UUID().uuidString
            }
        }

        conversations.sort { $0.updatedAt > $1.updatedAt }
        // Whoever moved to another moment meanwhile stays there.
        rememberOpenMoment()
        persist()
    }

    private func title(for result: SearchRecord) -> String {
        MomentTitle.make(prompt: PhraseText.shown(result), surprise: result.surprise == true, date: result.timestamp,
                         italian: Locale.current.language.languageCode?.identifier == "it")
    }

    private func mergeUserTaste(_ update: UserTasteProfileUpdate?, save: Bool = true) {
        guard let update else { return }
        let before = userTasteProfile
        if let summary = update.globalSummary, !summary.isEmpty {
            userTasteProfile.globalSummary = summary
        }
        if let axes = update.userStandardAxes {
            userTasteProfile.userStandardAxes = axes
        }
        if let tags = update.genreAffinityTags, !tags.isEmpty {
            userTasteProfile.genreAffinityTags = tags
        }
        if let languages = update.preferredLanguages, !languages.isEmpty {
            userTasteProfile.preferredLanguages = languages
        }
        if userTasteProfile != before { userTasteProfile.updatedAt = Date() }
        if save { persist() }
    }

    // MARK: Saving

    /// Saves what changed here and takes in what other devices changed, in one step.
    private func persist() {
        guard !previewMode, let nativePersistence else { return }
        do {
            apply(try nativePersistence.sync(SyncSnapshot(
                conversations: conversations, kept: keptSongs, listens: listenHistory,
                taste: userTasteProfile, settings: userSettings, deletions: deletions)))
        } catch {
            globalError = Self.storageProblem(error, opening: false)
        }
    }

    /// What to say when the data cannot be opened or saved: the cause when it is one the person can act on.
    static func storageProblem(_ error: Error, opening: Bool) -> String {
        var causes = [error as NSError], full = false
        while let cause = causes.popLast() {
            if cause.domain == NSCocoaErrorDomain && cause.code == NSFileWriteOutOfSpaceError
                || cause.domain == NSPOSIXErrorDomain && cause.code == Int(ENOSPC)
                || cause.domain == NSSQLiteErrorDomain && cause.code == 13 { full = true }
            causes += cause.underlyingErrors.map { $0 as NSError }
        }
        if full { return String(localized: "This device is out of space, so Echoes can’t save. Free some space and it will catch up.") }
        return opening
            ? String(localized: "Echoes couldn’t open its saved data. Close Echoes and open it again.")
            : String(localized: "Echoes couldn’t save the latest change. It will try again with the next one.")
    }

    /// The store changed underneath the app. Normally what is in memory is merged with it and
    /// saved; right after an account change the store alone is followed.
    private func storeChanged() {
        if let until = followsStoreUntil, Date() < until { reloadFromStore() } else { persist() }
    }

    /// The iCloud account changed while the app was open. What is in memory came from the account
    /// that left and is not written into the new one: the page shows what the store holds, and
    /// keeps following it while iCloud takes the old rows away and brings the new ones.
    private func accountChanged() {
        guard !previewMode else { return }
        followsStoreUntil = Date().addingTimeInterval(180)
        memoryGeneration += 1
        memorySummaryTask?.cancel()
        libraryTask?.cancel()
        for task in summaryTasks.values { task.cancel() }
        pausedSummaries = []
        reloadFromStore()
    }

    private func reloadFromStore() {
        guard !previewMode, let nativePersistence else { return }
        do {
            let state = try nativePersistence.sync(SyncSnapshot())
            apply(state)
            // `apply` keeps the taste when the store has none; here it belonged to the other account.
            if state.taste == nil, userTasteProfile != .empty { userTasteProfile = .empty }
            if let date = userMemory.libraryAnalysedAt {
                libraryAnalysis = .analysed(date, songs: userMemory.librarySongCount ?? 0)
            } else if libraryAnalysis != .notAuthorised, libraryAnalysis != .running {
                libraryAnalysis = .never
            }
        } catch {
            globalError = Self.storageProblem(error, opening: true)
        }
    }

    /// Publishes only what differs, so a sync that brings nothing new redraws nothing.
    private func apply(_ state: SyncSnapshot) {
        deletions = state.deletions
        if conversations != state.conversations {
            let gone = Set(conversations.map(\.id)).subtracting(state.conversations.map(\.id))
            let wasOpen = gone.contains(activeConversationID)
            conversations = state.conversations
            gone.forEach(forget)
            // Deleted on another device while open here: a blank page, unless an answer is on its way.
            if wasOpen, activeRequest?.conversationID != activeConversationID { open(blankID, stashing: false) }
        }
        if keptSongs != state.kept { keptSongs = state.kept }
        if listenHistory != state.listens { listenHistory = state.listens }
        if let taste = state.taste, taste != userTasteProfile { userTasteProfile = taste }
        if let settings = state.settings, settings != userSettings { userSettings = settings }
    }

#if DEBUG
    // MARK: Sample data (`--ui-results`)

    /// The sample wait ends as a real one does: a turn on the page, a failure in its place, or nothing.
    private func endSampleWait(with ending: SampleData.Ending?) {
        guard let request = activeRequest else { return }
        if let record = ending?.record {
            mergeSearchResult(record, into: request.conversationID, memory: nil)
        } else if let failure = ending?.failure {
            searchFailures[request.conversationID] = failure
        }
        activeRequest = nil
        isLoadingSearch = false
    }

    private func loadSample(_ scene: SampleScene) {
        let sample = SampleData(scene: scene)
        conversations = sample.conversations
        keptSongs = sample.kept
        listenHistory = sample.listens
        if let open = sample.openConversationID { activeConversationID = open }
        if let request = sample.request(conversationID: activeConversationID) { activeRequest = request; isLoadingSearch = true }
        for (after, atmosphere) in sample.atmospheres {
            Task {
                try? await Task.sleep(for: .seconds(after))
                activeRequest?.atmosphere = atmosphere
            }
        }
        if let ending = sample.ending(conversationID: activeConversationID) {
            for step in ending.stages {
                Task {
                    try? await Task.sleep(for: .seconds(step.at))
                    if let id = activeRequest?.id { apply(.stage(step.stage), to: id) }
                }
            }
            Task {
                try? await Task.sleep(for: .seconds(ending.after))
                endSampleWait(with: ending)
            }
        }
        if let failure = sample.failure(conversationID: activeConversationID) { searchFailures[activeConversationID] = failure }
        loadDraft(nil)
        if let text = sample.draft { draft.text = text }
        for _ in 0..<sample.requestsUsed { requestAllowance.record() }
        if let memory = sample.memory { userTasteProfile.memory = memory }
        libraryAnalysis = SampleScene.library ?? (sample.memory == nil ? .notAuthorised : .analysed(Date().addingTimeInterval(-3 * 3_600), songs: 312))
        if let status = SampleScene.sync { sync.loadSample(status) }
        purchases.loadSample(SampleScene.argument("--ui-store"))
        switch SampleScene.shown {
        case "kept": selectedSection = .kept
        case "recent": selectedSection = .recent
        case "catalogue": selectedSection = .catalogue
        case "paywall": paywall = PaywallRequest(pending: SampleScene.argument("--ui-draft").map {
            PendingRequest(conversationID: activeConversationID, prompt: $0, mode: .search, scene: nil)
        })
        default: break
        }
    }
#endif
}
