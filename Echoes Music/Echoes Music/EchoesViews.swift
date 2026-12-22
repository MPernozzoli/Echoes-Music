//
//  EchoesViews.swift
//  Echoes Music
//

import FoundationModels
import PhotosUI
import SwiftUI
import MusicKit
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct EchoesRootView: View {
    @EnvironmentObject private var store: EchoesStore
#if !os(macOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
#endif

    var body: some View {
#if os(macOS)
        wideLayout
#else
        if horizontalSizeClass == .compact {
            compactLayout
        } else {
            wideLayout
        }
#endif
    }

    private var compactLayout: some View {
        TabView(selection: $store.selectedSection) {
            NavigationStack { MusicHomeScreen() }.withPlaybackInset()
                .tag(AppSection.discover)
                .tabItem { Label(AppSection.discover.title, systemImage: AppSection.discover.systemImage) }

            NavigationStack { MusicLibraryScreen() }.withPlaybackInset()
                .tag(AppSection.favorites)
                .tabItem { Label(AppSection.favorites.title, systemImage: AppSection.favorites.systemImage) }

            NavigationStack { DiscoverScreen() }
                .tag(AppSection.history)
                .tabItem { Label(AppSection.history.title, systemImage: AppSection.history.systemImage) }

            NavigationStack { MusicSearchScreen() }.withPlaybackInset()
                .tag(AppSection.profile)
                .tabItem { Label(AppSection.profile.title, systemImage: AppSection.profile.systemImage) }
        }
    }

    private var wideLayout: some View {
        NavigationSplitView {
            SidebarPanel()
                .navigationSplitViewColumnWidth(min: 170, ideal: 214, max: 280)
        } detail: {
            NavigationStack {
                switch store.selectedSection {
                case .discover:
                    MusicHomeScreen().withPlaybackInset()
                case .favorites:
                    MusicLibraryScreen().withPlaybackInset()
                case .history:
                    DiscoverScreen()
                case .profile:
                    MusicSearchScreen().withPlaybackInset()
                }
            }
        }
    }
}

private extension View {
    func withPlaybackInset() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            CompactPlayerBar().padding(.horizontal, 14).padding(.bottom, 6)
        }
    }
}

struct SidebarPanel: View {
    @EnvironmentObject private var store: EchoesStore

    var body: some View {
        List(AppSection.allCases, id: \.self, selection: Binding<AppSection?>(
            get: { store.selectedSection },
            set: { if let section = $0 { store.selectedSection = section } }
        )) { section in
            Label(section.title, systemImage: section.systemImage)
                .tag(section)
        }
        .listStyle(.sidebar)
        .navigationTitle("Echoes")
    }
}

struct DiscoverScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @State private var draft = ""
    @State private var preference: ListeningMode = .automatic
    @State private var photo: PhotosPickerItem?
    @State private var scene: String?
    @FocusState private var composing: Bool
    @State private var renameTarget: ConversationThread?
    @State private var renameDraft = ""

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    if store.activeConversation?.searches.isEmpty != false && !store.isLoadingSearch {
                        Text("What do you feel like hearing?")
                            .font(.title2.bold())
                        ForEach(["Play the album Kind of Blue by Miles Davis", "Songs like Dreams by Fleetwood Mac",
                                 "A summer evening I still remember, warm and bittersweet"], id: \.self) { example in
                            Button {
                                preference = .automatic
                                draft = example
                                composing = true
                            } label: {
                                Label(example, systemImage: "waveform")
                                    .multilineTextAlignment(.leading)
                            }
                        }
                    }
                    if let thread = store.activeConversation {
                        ForEach(thread.searches) { result in
                            response(result, threadID: thread.id).id(result.id)
                        }
                    }
                    if store.isLoadingSearch {
                        ProgressView("Finding music…").id("loading")
                    }
                }
                .frame(maxWidth: 700, alignment: .leading)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: store.activeConversation?.searches.last?.id, initial: true) { _, id in
                if let id { reader.scrollTo(id, anchor: .top) }
            }
            .onChange(of: store.isLoadingSearch) { _, busy in
                if busy { reader.scrollTo("loading", anchor: .bottom) }
            }
        }
        .navigationTitle("Echoes")
        .onChange(of: store.activeConversationID) { _, _ in
            draft = ""
            photo = nil
            scene = nil
            preference = .automatic
        }
        .task(id: photo) {
            scene = nil
            guard let photo else { return }
            do {
                guard let data = try await photo.loadTransferable(type: Data.self) else { throw PhotoScene.Failure.unreadable }
                let cues = try await PhotoScene.describe(data)
                try Task.checkCancellation()
                preference = .mood
                scene = cues
            } catch {
                guard !Task.isCancelled else { return }
                self.photo = nil
                store.globalError = PhotoScene.Failure.unreadable.localizedDescription
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Menu {
                    ForEach(store.conversations) { thread in
                        Button(thread.title) { store.selectConversation(thread.id) }
                    }
                    if let active = store.activeConversation {
                        Divider()
                        Button("Rename", systemImage: "pencil") {
                            renameDraft = active.title
                            renameTarget = active
                        }
                        Button("Delete Chat", systemImage: "trash", role: .destructive) {
                            store.deleteConversation(active.id)
                        }
                    }
                } label: { Label("Conversations", systemImage: "bubble.left.and.bubble.right") }
                .disabled(store.isLoadingSearch)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("New Chat", systemImage: "square.and.pencil") {
                    store.createConversation()
                    draft = ""
                    composing = true
                }
                .disabled(store.isLoadingSearch)
            }
        }
        .sheet(item: $renameTarget) { thread in
            RenameConversationSheet(title: $renameDraft, onSave: {
                store.renameConversation(thread.id, title: renameDraft)
                renameTarget = nil
            }, onCancel: { renameTarget = nil })
            .presentationDetents([.height(220)])
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                if player.hasActivePlayer && !composing {
                    CompactPlayerBar().padding(.horizontal)
                }
                composer.frame(maxWidth: 732)
            }
        }
    }

    private var composer: some View {
            VStack(alignment: .leading, spacing: 6) {
                if photo != nil {
                    HStack {
                        Label(scene ?? String(localized: "Analyzing on this device…"), systemImage: "photo")
                            .font(.caption)
                        Spacer()
                        Button("Remove", systemImage: "xmark.circle.fill") {
                            photo = nil
                            scene = nil
                            preference = .automatic
                        }.labelStyle(.iconOnly)
                    }
                }
                HStack {
                    Menu {
                        Picker("Request", selection: $preference) {
                            ForEach(ListeningMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                        }
                    } label: {
                        Label(preference.rawValue, systemImage: "slider.horizontal.3").font(.subheadline)
                    }.disabled(photo != nil)
                    Spacer()
                    Button("Surprise Me", systemImage: "shuffle") {
                        composing = false
                        Task { await store.runSearch(prompt: "", mode: .lucky) }
                    }.labelStyle(.iconOnly).disabled(photo != nil)
                }
                HStack(spacing: 10) {
                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Choose a photo", systemImage: "photo.on.rectangle")
                }
                TextField(photo == nil ? preference.hint : "Music for this scene", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .focused($composing)
                    .lineLimit(1...5)
                    .padding(.vertical, 7)
                Button("Send", systemImage: "arrow.up.circle.fill") {
                    composing = false
                    let original = draft
                    let text = draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "A soundtrack for this scene" : draft
                    let previousID = store.activeConversation?.searches.last?.id
                    Task {
                        await store.runSearch(prompt: text, preference: preference, scene: scene)
                        if store.activeConversation?.searches.last?.id != previousID && draft == original {
                            draft = ""
                            photo = nil
                            scene = nil
                            preference = .automatic
                        }
                    }
                }
                .font(.title)
                .disabled(photo == nil ? draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : scene == nil)
                }
                .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .disabled(store.isLoadingSearch)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .glassEffect(in: .rect(cornerRadius: 26))
            .padding(.horizontal)
            .padding(.bottom, 6)
    }

    private func response(_ result: SearchRecord, threadID: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(result.prompt)
                .padding(12)
                .background(.pink.opacity(0.12), in: RoundedRectangle(cornerRadius: 18))
                .frame(maxWidth: .infinity, alignment: .trailing)
            if result.hadPhoto == true {
                Label("Photo analyzed on device", systemImage: "photo").font(.caption)
            }
            if result.listeningMode?.exact == true {
                Label(result.listeningMode?.rawValue ?? "Apple Music", systemImage: "music.note")
            } else if let ai = result.usedIntelligence {
                Label(ai ? "Apple Intelligence" : "Local keyword matching",
                      systemImage: ai ? "sparkles" : "text.magnifyingglass")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            if let mode = result.listeningMode, mode.comparison, let reference = result.reference {
                Text("\(mode.rawValue) · \(reference)").font(.headline)
            }
            Text(result.narrativeReply)
            if result.listeningMode?.exact != true {
            DisclosureGroup(result.emotionalProfile.mood) {
                let profile = result.emotionalProfile
                LabeledContent("Energy", value: profile.energy)
                LabeledContent("Intimacy", value: profile.intimacy)
                LabeledContent("Catharsis", value: profile.catharsis)
                LabeledContent("Tension", value: profile.emotionalTension)
                Text(profile.themes.joined(separator: " · "))
            }
            .font(.subheadline)
            }
            let songs = Song.grouped(result.songs)
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("Songs").font(.title3.bold())
                    Text(songs.count, format: .number).foregroundStyle(.secondary)
                    Spacer()
                    if result.listeningMode?.exact != true {
                        Text("Match").font(.subheadline).foregroundStyle(.secondary)
                            .padding(.trailing, 56)
                    }
                }
                ForEach(songs) { song in
                    SongResultRow(song: song, queue: songs, context: PlaybackQueueContext(
                        prompt: result.prompt, conversationID: threadID, searchID: result.id),
                        scored: result.listeningMode?.exact != true)
                    if song.id != songs.last?.id { Divider().padding(.leading, 64) }
                }
            }
            ForEach(result.adjacentInterpretations.indices, id: \.self) { index in
                Button(result.adjacentInterpretations[index]) {
                    draft = result.adjacentInterpretations[index]
                    composing = true
                }
                .multilineTextAlignment(.leading)
            }
        }
    }
}

struct ProfileScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var previewPlayer: PreviewPlayerStore
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            Section {
                LabeledContent("Matching", value: SystemLanguageModel.default.isAvailable
                               ? "Apple Intelligence" : "Local keywords")
                Label("Private iCloud storage", systemImage: "icloud")
            } footer: {
                Text("Echoes interprets requests on this device. For uncertain matches, it may send the theme, setting and song summaries to Apple Private Cloud Compute. Apple Music and LRCLIB receive search terms. Chats and favorites sync with iCloud when available.")
            }

            Section("Apple Music") {
                Text(appleMusicSubtitle).foregroundStyle(.secondary)
                if previewPlayer.appleAuthorizationStatus == .denied {
                    Button("Open Settings") {
#if os(macOS)
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Media") { openURL(url) }
#else
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
#endif
                    }
                } else if previewPlayer.appleIsAuthorized {
                    Button("Refresh") { Task { await previewPlayer.refreshAppleMusicStatus() } }
                } else {
                    Button("Allow Apple Music Access") { Task { await previewPlayer.authorizeAppleMusic() } }
                        .disabled(previewPlayer.appleAuthorizationStatus == .restricted)
                }
                Toggle("Sync favorites to the Echoes playlist", isOn: Binding(
                    get: { store.userSettings.syncFavoritesEchoesPlaylist },
                    set: { value in Task { await store.updateSyncFavoritesEchoesPlaylist(value) } }
                ))
            }
            Section("Preferences") {
                Picker("Appearance", selection: Binding(
                    get: { store.userSettings.themePreference },
                    set: { value in Task { await store.updateTheme(value) } }
                )) {
                    ForEach(EchoesTheme.allCases) { Text($0.title).tag($0) }
                }
                Picker("Reply language", selection: Binding(
                    get: { store.userSettings.descriptionPreference },
                    set: { value in Task { await store.updateDescriptionLanguage(value) } }
                )) {
                    ForEach(DescriptionLanguage.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Share usage and crash reports", isOn: Binding(
                    get: { store.metrics.enabled },
                    set: { store.metrics.setEnabled($0) }
                ))
                Text("Sends request categories, Apple model usage, timing, plays and favorites to Supabase, and crash reports with technical identifiers to Firebase Crashlytics. No prompts or photos in usage metrics. Turning this off stops new uploads and clears local counters.")
                    .font(.footnote).foregroundStyle(.secondary)
                if store.metrics.enabled {
                    NavigationLink("Improvement report") {
                        ScrollView {
                            Text(store.metrics.report.isEmpty ? "No activity yet." : store.metrics.report)
                                .monospacedDigit().textSelection(.enabled).padding()
                        }
                        .navigationTitle("Improvement report")
                        .toolbar {
                            ShareLink(item: store.metrics.report).disabled(store.metrics.report.isEmpty)
                        }
                    }
                }
            }
        }
        .navigationTitle("Settings")
#if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .task(id: scenePhase) {
            if scenePhase == .active { await previewPlayer.refreshAppleMusicStatus() }
        }
    }

    private var appleMusicSubtitle: String {
        if previewPlayer.isAppleMusicLoading {
            return "Checking Apple Music availability…"
        }
        if previewPlayer.appleIsAuthorized {
            if previewPlayer.appleCanPlayCatalog {
                return previewPlayer.appleHasCloudLibrary
                    ? "Authorized and ready for full catalog playback."
                    : "Authorized for playback. Cloud library is currently unavailable."
            }
            return "Authorized, but this account cannot currently play catalog content."
        }
        switch previewPlayer.appleAuthorizationStatus {
        case .denied:
            return "Permission denied. Re-enable Apple Music access from system settings."
        case .restricted:
            return "Apple Music access is restricted on this device."
        case .notDetermined:
            return "Authorize Apple Music for full in-app playback."
        case .authorized:
            return "Apple Music is available."
        @unknown default:
            return "Apple Music availability is unknown."
        }
    }

}

struct CompactPlayerBar: View {
    @EnvironmentObject private var previewPlayer: PreviewPlayerStore

    var body: some View {
        if let song = previewPlayer.currentSong {
            VStack(spacing: 10) {
                Slider(
                    value: Binding(
                        get: { min(previewPlayer.currentTime, max(previewPlayer.duration, 0)) },
                        set: { previewPlayer.seek(to: $0) }
                    ),
                    in: 0...max(previewPlayer.duration, 1)
                )
                .accessibilityLabel("Playback position")
                .disabled(previewPlayer.duration <= 0)

                HStack(spacing: 10) {
                    AsyncImage(url: song.artworkURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Rectangle().fill(.white.opacity(0.08))
                    }
                    .frame(width: 42, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(song.title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("\(song.artist) • \(activeProviderLabel)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        Task { await previewPlayer.previous() }
                    } label: {
                        Image(systemName: "backward.fill")
                    }
                    .accessibilityLabel("Previous")
                    .disabled(!previewPlayer.canGoPrevious)

                    Button {
                        Task { await previewPlayer.toggleCurrentPlayback() }
                    } label: {
                        Image(systemName: previewPlayer.isPlaying ? "pause.fill" : "play.fill")
                            .frame(width: 18, height: 18)
                    }
                    .accessibilityLabel(previewPlayer.isPlaying ? "Pause" : "Play")

                    Button {
                        Task { await previewPlayer.next() }
                    } label: {
                        Image(systemName: "forward.fill")
                    }
                    .accessibilityLabel("Next")
                    .disabled(!previewPlayer.canGoNext)
                }
                .buttonStyle(.plain)
                .controlSize(.large)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .glassEffect(in: .rect(cornerRadius: 26))
        }
    }

    private var activeProviderLabel: String {
        switch previewPlayer.engine {
        case .appleMusic:
            "Apple Music"
        case .preview:
            "Preview"
        case .idle:
            songProviderFallback
        }
    }

    private var songProviderFallback: String {
        previewPlayer.currentSong?.providerLabel ?? "Echoes"
    }

}


struct RenameConversationSheet: View {
    @Binding var title: String
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Rename conversation")
                .font(.title3.weight(.semibold))

            TextField("Title", text: $title)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("Cancel", role: .cancel) {
                    onCancel()
                }
                Spacer()
                Button("Save") {
                    onSave()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
    }
}
