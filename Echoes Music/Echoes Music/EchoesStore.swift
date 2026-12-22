//
//  EchoesStore.swift
//  Echoes Music
//

import Combine
import Foundation
import SwiftData
import SwiftUI

@MainActor
final class EchoesStore: ObservableObject {
    @Published var metrics = ImprovementMetrics()
    @Published var selectedSection: AppSection = .discover
    @Published var session: SupabaseSession?
    @Published var profile: UserProfileRecord?
    @Published var tokenBalance: UserTokensRecord?
    @Published var subscription: SubscriptionRecord?
    @Published var userSettings: UserSettingsRecord
    @Published var favorites: [Song]
    @Published var conversations: [ConversationThread]
    @Published var activeConversationID: String?
    @Published var listenHistory: [ListenEntry]
    @Published var userTasteProfile: UserTasteProfile
    @Published var isBootstrapping = false
    @Published var hasBootstrapped = false
    @Published var isLoadingSearch = false
    @Published var isAuthenticating = false
    @Published var isAuthScreenPresented = false
    @Published var authPrompt: String?
    @Published var globalError: String?

    let anonymousSessionID: String

    private lazy var service = SupabaseService()
    private let discoveryEngine: NativeDiscoveryEngine
    private let nativePersistence: NativePersistence?
    private let previewMode: Bool

    init(preview: Bool, modelContainer: ModelContainer? = nil) {
        self.discoveryEngine = NativeDiscoveryEngine()
        self.nativePersistence = modelContainer.map(NativePersistence.init(container:))
        self.previewMode = preview
        self.session = EchoesStorage.load(SupabaseSession?.self, key: EchoesStorageKeys.session, fallback: nil)
        self.favorites = EchoesStorage.load([Song].self, key: EchoesStorageKeys.favorites, fallback: [])
        self.conversations = EchoesStorage.load([ConversationThread].self, key: EchoesStorageKeys.conversations, fallback: [ConversationThread.blank()])
        self.listenHistory = EchoesStorage.load([ListenEntry].self, key: EchoesStorageKeys.listens, fallback: [])
        self.userTasteProfile = EchoesStorage.load(UserTasteProfile.self, key: EchoesStorageKeys.tasteProfile, fallback: .empty)
        self.userSettings = EchoesStorage.load(UserSettingsRecord.self, key: EchoesStorageKeys.settings, fallback: .fallback)
        self.activeConversationID = EchoesStorage.defaults.string(forKey: EchoesStorageKeys.activeConversationID)

        if let existingAnonymousID = EchoesStorage.defaults.string(forKey: EchoesStorageKeys.anonymousSessionID) {
            self.anonymousSessionID = existingAnonymousID
        } else {
            let newID = UUID().uuidString
            EchoesStorage.defaults.set(newID, forKey: EchoesStorageKeys.anonymousSessionID)
            self.anonymousSessionID = newID
        }

        if preview {
            selectedSection = .history
            func sample(_ title: String, _ artist: String, _ album: String, _ score: Int) -> Song {
                Song(id: title, title: title, artist: artist, album: album, releaseYear: nil,
                     artwork: "", emotionalTags: [], explanation: "", relevanceScore: score,
                     provider: .mock, spotifyURI: nil, appleMusicID: nil, previewURL: nil)
            }
            self.session = nil
            self.profile = nil
            self.tokenBalance = nil
            self.subscription = nil
            self.userSettings = .fallback
            self.userTasteProfile = UserTasteProfile(
                globalSummary: "Tender songwriting, nocturnal pop and intimate indie textures.",
                userStandardAxes: StandardAxes(
                    moodLabel: "Melancholic but open",
                    energy: "medium",
                    intimacy: 4,
                    catharsis: "medium",
                    emotionalTension: "medium",
                    dominantThemes: ["nostalgia", "glow", "longing"]
                ),
                genreAffinityTags: ["indie", "dream-pop", "alternative"],
                preferredLanguages: ["en", "it"]
            )
            self.favorites = []
            self.listenHistory = []
            self.conversations = [
                ConversationThread(
                    id: UUID().uuidString,
                    title: "Late-night city walks",
                    updatedAt: Date(),
                    searches: [
                        SearchRecord(
                            id: UUID().uuidString,
                            prompt: "Music for walking alone through a city at night",
                            timestamp: Date(),
                            emotionalProfile: EmotionalProfile(
                                themes: ["solitude", "neon", "freedom"],
                                mood: "Reflective and alive",
                                energy: "Steady, cinematic pulse",
                                intimacy: "High",
                                catharsis: "Gentle release",
                                emotionalTension: "The thrill of being alone"
                            ),
                            songs: [
                                sample("Midnight City", "M83", "Hurry Up, We’re Dreaming", 126),
                                sample("Midnight City (Live)", "M83", "Live in Concert", 98),
                                sample("Midnight City (Remastered)", "M83", "Anniversary Edition", 93),
                                sample("Nightcall", "Kavinsky", "OutRun", 109),
                                sample("A Real Hero", "College & Electric Youth", "Drive", 96),
                                sample("Space Song", "Beach House", "Depression Cherry", 86),
                                sample("Intro", "The xx", "xx", 79)
                            ],
                            adjacentInterpretations: [],
                            narrativeReply: "A steady beat for the walk, with softer synths as the streets get quieter."
                        )
                    ],
                    conversationMemory: nil
                )
            ]
            self.activeConversationID = conversations.first?.id
        }

        if activeConversation == nil {
            activeConversationID = conversations.first?.id
        }

        if !preview, let cloud = nativePersistence?.load() {
            if !cloud.conversations.isEmpty { conversations = cloud.conversations }
            if !cloud.favorites.isEmpty { favorites = cloud.favorites }
            if !cloud.listens.isEmpty { listenHistory = cloud.listens }
            if let taste = cloud.taste { userTasteProfile = taste }
            if let settings = cloud.settings { userSettings = settings }
            if let activeID = cloud.activeID { activeConversationID = activeID }
        }
    }

    var preferredColorScheme: ColorScheme? {
        userSettings.themePreference.colorScheme
    }

    var isSignedIn: Bool {
        true
    }

    var activeConversation: ConversationThread? {
        guard let activeConversationID else { return conversations.first }
        return conversations.first(where: { $0.id == activeConversationID }) ?? conversations.first
    }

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
        // Local SwiftData is immediately available; CloudKit synchronizes opportunistically.
    }

    func beginGoogleSignIn() -> URL {
        let pkce = PKCEPayload.generate()
        EchoesStorage.defaults.set(pkce.verifier, forKey: EchoesStorageKeys.pkceVerifier)
        isAuthenticating = true
        return service.makeOAuthURL(provider: "google", redirectTo: EchoesConfig.shared.redirectURL, pkce: pkce)
    }

    func presentAuth(reason: String? = nil) {
        authPrompt = reason
        isAuthScreenPresented = true
    }

    func dismissAuth() {
        authPrompt = nil
        isAuthScreenPresented = false
    }

    func handleIncomingURL(_ url: URL) async {
        guard url.scheme == EchoesConfig.shared.redirectScheme else { return }

        let fragment = URLComponents(string: "echoes://callback?\(url.fragment ?? "")")
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)

        if let errorDescription = query?.queryItems?.first(where: { $0.name == "error_description" })?.value ??
            fragment?.queryItems?.first(where: { $0.name == "error_description" })?.value {
            isAuthenticating = false
            globalError = errorDescription
            return
        }

        if
            let accessToken = fragment?.queryItems?.first(where: { $0.name == "access_token" })?.value,
            let refreshToken = fragment?.queryItems?.first(where: { $0.name == "refresh_token" })?.value,
            let userID = fragment?.queryItems?.first(where: { $0.name == "user_id" })?.value
        {
            let session = SupabaseSession(
                accessToken: accessToken,
                refreshToken: refreshToken,
                tokenType: "bearer",
                expiresIn: nil,
                expiresAt: Int(Date().addingTimeInterval(3600).timeIntervalSince1970),
                user: SupabaseUser(
                    id: userID,
                    email: fragment?.queryItems?.first(where: { $0.name == "email" })?.value,
                    appMetadata: nil,
                    userMetadata: nil
                )
            )
            applyAuthenticatedSession(session)
            isAuthenticating = false
            return
        }

        guard let code = query?.queryItems?.first(where: { $0.name == "code" })?.value else {
            isAuthenticating = false
            return
        }

        let verifier = EchoesStorage.defaults.string(forKey: EchoesStorageKeys.pkceVerifier)
        EchoesStorage.remove(EchoesStorageKeys.pkceVerifier)

        guard let verifier else {
            isAuthenticating = false
            globalError = "Missing PKCE verifier for authentication."
            return
        }

        do {
            let newSession = try await service.exchangeCodeForSession(code: code, verifier: verifier)
            applyAuthenticatedSession(newSession)
            try await service.linkAnonymousSettings(
                accessToken: newSession.accessToken,
                userID: newSession.user.id,
                anonymousSessionID: anonymousSessionID
            )
            try await refreshRemoteState()
            dismissAuth()
        } catch {
            globalError = error.localizedDescription
        }

        isAuthenticating = false
    }

    func signOut() async {
        if let accessToken = session?.accessToken {
            await service.revokeSession(accessToken: accessToken)
        }
        session = nil
        profile = nil
        tokenBalance = nil
        subscription = nil
        dismissAuth()
        persist()

        do {
            if let settings = try await service.fetchUserSettings(accessToken: nil, userID: nil, anonymousSessionID: anonymousSessionID) {
                userSettings = settings
                persist()
            }
        } catch {
            globalError = error.localizedDescription
        }
    }

    func refreshRemoteState() async throws {
        let accessToken = try await validAccessToken()
        let userID = session?.user.id

        if let accessToken, let userID {
            async let fetchedProfile = service.fetchProfile(accessToken: accessToken, userID: userID)
            async let fetchedTokens = service.fetchTokens(accessToken: accessToken, userID: userID)
            async let fetchedSubscription = service.fetchSubscription(accessToken: accessToken, userID: userID)
            async let fetchedSettings = service.fetchUserSettings(accessToken: accessToken, userID: userID, anonymousSessionID: anonymousSessionID)

            profile = try await fetchedProfile
            tokenBalance = try await fetchedTokens
            subscription = try await fetchedSubscription
            userSettings = try await fetchedSettings ?? userSettings
        } else {
            userSettings = try await service.fetchUserSettings(accessToken: nil, userID: nil, anonymousSessionID: anonymousSessionID) ?? userSettings
        }

        persist()
    }

    func updateTheme(_ theme: EchoesTheme) async {
        userSettings = UserSettingsRecord(
            id: userSettings.id,
            userID: userSettings.userID,
            anonymousSessionID: userSettings.anonymousSessionID,
            allowAnonymizedImprovementData: userSettings.allowAnonymizedImprovementData,
            descriptionLanguage: userSettings.descriptionLanguage,
            syncFavoritesEchoesPlaylist: userSettings.syncFavoritesEchoesPlaylist,
            theme: theme.rawValue,
            uiLanguage: userSettings.uiLanguage
        )
        persist()
    }

    func updateDescriptionLanguage(_ language: DescriptionLanguage) async {
        userSettings = UserSettingsRecord(
            id: userSettings.id,
            userID: userSettings.userID,
            anonymousSessionID: userSettings.anonymousSessionID,
            allowAnonymizedImprovementData: userSettings.allowAnonymizedImprovementData,
            descriptionLanguage: language.rawValue,
            syncFavoritesEchoesPlaylist: userSettings.syncFavoritesEchoesPlaylist,
            theme: userSettings.theme,
            uiLanguage: userSettings.uiLanguage
        )
        persist()
    }

    func updateSyncFavoritesEchoesPlaylist(_ enabled: Bool) async {
        userSettings = UserSettingsRecord(
            id: userSettings.id,
            userID: userSettings.userID,
            anonymousSessionID: userSettings.anonymousSessionID,
            allowAnonymizedImprovementData: userSettings.allowAnonymizedImprovementData,
            descriptionLanguage: userSettings.descriptionLanguage,
            syncFavoritesEchoesPlaylist: enabled,
            theme: userSettings.theme,
            uiLanguage: userSettings.uiLanguage
        )
        persist()
    }

    func createConversation() {
        let thread = ConversationThread.blank()
        conversations.insert(thread, at: 0)
        activeConversationID = thread.id
        persist()
    }

    func selectConversation(_ id: String) {
        activeConversationID = id
        EchoesStorage.defaults.set(id, forKey: EchoesStorageKeys.activeConversationID)
    }

    func deleteConversation(_ id: String) {
        conversations.removeAll { $0.id == id }
        if activeConversationID == id {
            activeConversationID = conversations.first?.id
        }
        persist()
    }

    func toggleFavorite(_ song: Song) {
        if isFavorite(song) {
            metrics.record(.favoriteRemoved)
            favorites.removeAll { $0.id == song.id }
        } else {
            metrics.record(.favoriteAdded)
            favorites.insert(song, at: 0)
        }
        persist()
    }

    func isFavorite(_ song: Song) -> Bool {
        favorites.contains { $0.id == song.id }
    }

    func clearFavorites() {
        favorites.removeAll()
        persist()
    }

    func recordListen(song: Song, prompt: String, conversationID: String, searchID: String) {
        if let latest = listenHistory.first,
           latest.song.id == song.id,
           latest.conversationID == conversationID,
           latest.searchID == searchID,
           Date().timeIntervalSince(latest.listenedAt) < 90 {
            return
        }

        metrics.record(.listen)
        if metrics.enabled, let result = conversations.first(where: { $0.id == conversationID })?.searches.first(where: { $0.id == searchID }),
           let rank = result.songs.firstIndex(where: { $0.id == song.id }) {
            metrics.record(rank == 0 ? .rank1 : rank < 3 ? .rank2to3 : .rank4plus)
        }
        let entry = ListenEntry(
            id: UUID().uuidString,
            listenedAt: Date(),
            conversationID: conversationID,
            searchID: searchID,
            prompt: prompt,
            song: song
        )
        listenHistory.insert(entry, at: 0)
        listenHistory = Array(listenHistory.prefix(150))
        persist()
    }

    func clearListenHistory() {
        listenHistory.removeAll()
        persist()
    }

    func renameConversation(_ id: String, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].title = String(trimmed.prefix(48))
        persist()
    }

    func runSearch(prompt: String, mode: MusicSearchMode = .search,
                   preference: ListeningMode = .automatic, scene: String? = nil) async {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if mode == .search, trimmed.isEmpty { return }
        if isLoadingSearch { return }

        if activeConversation == nil {
            conversations = [ConversationThread.blank()]
            activeConversationID = conversations.first?.id
        }

        guard let conversationID = activeConversationID ?? conversations.first?.id else { return }

        let trace = ModelTrace()
        let generation = metrics.generation
        let started = ContinuousClock.now
        func measure(_ result: Result<NativeDiscoveryResult, Error>) {
            metrics.search(generation: generation, model: trace.category, requested: preference, lucky: mode == .lucky,
                           photo: scene != nil, elapsed: started.duration(to: .now), result: result)
        }
        isLoadingSearch = true
        defer { isLoadingSearch = false }

        do {
            let thread = activeConversation ?? .blank(id: conversationID)
            let response = try await ModelTrace.$current.withValue(trace) {
                try await discoveryEngine.discover(
                prompt: trimmed,
                mode: mode,
                language: userSettings.descriptionPreference,
                memory: thread.conversationMemory,
                taste: userTasteProfile.personalised(favorites: favorites, history: listenHistory),
                preference: preference,
                scene: scene
                )
            }

            measure(.success(response))
            let result = SearchRecord(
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

            mergeSearchResult(result, into: conversationID, memory: response.conversationMemory)
            mergeUserTaste(response.tasteUpdate)
        } catch {
            measure(.failure(error))
            globalError = error.localizedDescription
        }
    }

    func refreshProfileData() async {
        do {
            try await refreshRemoteState()
        } catch {
            globalError = error.localizedDescription
        }
    }

    private func mergeSearchResult(_ result: SearchRecord, into conversationID: String, memory: ConversationMemory?) {
        if let index = conversations.firstIndex(where: { $0.id == conversationID }) {
            var thread = conversations[index]
            thread.updatedAt = result.timestamp
            thread.searches.append(result)
            if thread.searches.count == 1 {
                let seed = result.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
                let limited = String(seed.prefix(44))
                thread.title = limited.isEmpty ? "New conversation" : limited
            }
            thread.conversationMemory = memory ?? thread.conversationMemory
            conversations[index] = thread
        } else {
            let created = ConversationThread(
                id: conversationID,
                title: String(result.prompt.prefix(44)),
                updatedAt: result.timestamp,
                searches: [result],
                conversationMemory: memory
            )
            conversations.insert(created, at: 0)
        }

        conversations.sort { $0.updatedAt > $1.updatedAt }
        activeConversationID = conversationID
        persist()
    }

    private func mergeUserTaste(_ update: UserTasteProfileUpdate?) {
        guard let update else { return }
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
        persist()
    }

    private func applyAuthenticatedSession(_ newSession: SupabaseSession) {
        session = newSession
        EchoesStorage.save(newSession, key: EchoesStorageKeys.session)
    }

    private func refreshSessionIfNeeded(force: Bool = false) async throws {
        guard let current = session else { return }
        guard force || current.isNearExpiry else { return }
        let refreshed = try await service.refreshSession(refreshToken: current.refreshToken)
        applyAuthenticatedSession(refreshed)
    }

    private func validAccessToken() async throws -> String? {
        guard session != nil else { return nil }
        do {
            try await refreshSessionIfNeeded()
            return session?.accessToken
        } catch {
            session = nil
            EchoesStorage.remove(EchoesStorageKeys.session)
            throw error
        }
    }

    private func persist() {
        EchoesStorage.save(session, key: EchoesStorageKeys.session)
        EchoesStorage.save(favorites, key: EchoesStorageKeys.favorites)
        EchoesStorage.save(conversations, key: EchoesStorageKeys.conversations)
        EchoesStorage.save(listenHistory, key: EchoesStorageKeys.listens)
        EchoesStorage.save(userTasteProfile, key: EchoesStorageKeys.tasteProfile)
        EchoesStorage.save(userSettings, key: EchoesStorageKeys.settings)
        EchoesStorage.defaults.set(activeConversationID, forKey: EchoesStorageKeys.activeConversationID)
        do {
            try nativePersistence?.save(
                conversations: conversations,
                favorites: favorites,
                listens: listenHistory,
                taste: userTasteProfile,
                settings: userSettings,
                activeID: activeConversationID
            )
        } catch {
            globalError = "iCloud sync could not save the latest change: \(error.localizedDescription)"
        }
    }
}
