//
//  ContentView.swift
//  Echoes Music
//
//  Created by Massimo Pernozzoli on 09/04/2026.
//

import SwiftUI
import MusicKit

struct ContentView: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var previewPlayer: PreviewPlayerStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingError = false

    var body: some View {
        RootSplitView()
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { store.resume() } else { store.suspend() }
            }
            .sheet(item: $store.paywall) { PaywallSheet(request: $0) }
            .task {
                store.playingConversationID = { [previewPlayer] in
                    previewPlayer.isPlaying ? previewPlayer.currentItem?.context?.conversationID : nil
                }
                await store.bootstrap()
                previewPlayer.onListening = { [store] item, event in
                    store.recordListening(
                        event,
                        song: item.song,
                        prompt: item.context?.prompt ?? "",
                        conversationID: item.context?.conversationID ?? "",
                        searchID: item.context?.searchID ?? ""
                    )
                }
#if DEBUG
                if SampleScene.isActive { return }
#endif
                await previewPlayer.refreshAppleMusicStatus()
                previewPlayer.scheduleFavoritesSync(
                    favorites: store.favorites,
                    enabled: store.userSettings.syncFavoritesEchoesPlaylist
                )
            }
            .preferredColorScheme(store.preferredColorScheme)

            // Also at launch: the data may already have failed to open before this view existed.
            .onChange(of: store.globalError, initial: true) { _, newValue in
                showingError = newValue != nil
            }
            .onChange(of: previewPlayer.lastError) { _, newValue in
#if DEBUG
                // The simulator has no Apple Music account; sample screens are not about that.
                if SampleScene.isActive { return }
#endif
                if newValue != nil { store.metrics.record(.playbackError) }
                showingError = newValue != nil || store.globalError != nil
            }
            .onChange(of: store.favorites) { _, newValue in
                previewPlayer.scheduleFavoritesSync(
                    favorites: newValue,
                    enabled: store.userSettings.syncFavoritesEchoesPlaylist
                )
            }
            .onChange(of: store.userSettings.syncFavoritesEchoesPlaylist) { _, newValue in
                previewPlayer.scheduleFavoritesSync(
                    favorites: store.favorites,
                    enabled: newValue
                )
            }
            .onChange(of: previewPlayer.appleAuthorizationStatus.rawValue) { _, _ in
                previewPlayer.scheduleFavoritesSync(
                    favorites: store.favorites,
                    enabled: store.userSettings.syncFavoritesEchoesPlaylist
                )
            }
            .alert("Echoes", isPresented: $showingError, actions: {
                Button("OK") {
                    store.globalError = nil
                    previewPlayer.lastError = nil
                }
            }, message: {
                Text(store.globalError ?? previewPlayer.lastError ?? "")
            })
    }
}

#Preview {
    ContentView()
        .environmentObject(EchoesStore(preview: true))
        .environmentObject(PreviewPlayerStore())
        .environment(PageSignals())
        .environment(FeedbackPrompter())
}
