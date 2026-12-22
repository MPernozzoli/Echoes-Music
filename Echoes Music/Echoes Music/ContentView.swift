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
    @State private var showingError = false

    var body: some View {
        EchoesRootView()
            .task {
                await store.bootstrap()
                previewPlayer.onPlaybackStarted = { item in
                    store.recordListen(
                        song: item.song,
                        prompt: item.context?.prompt ?? "",
                        conversationID: item.context?.conversationID ?? "",
                        searchID: item.context?.searchID ?? ""
                    )
                }
                await previewPlayer.bootstrap(session: store.session, anonymousSessionID: store.anonymousSessionID)
                previewPlayer.scheduleFavoritesSync(
                    favorites: store.favorites,
                    enabled: store.userSettings.syncFavoritesEchoesPlaylist
                )
            }
            .preferredColorScheme(store.preferredColorScheme)
            .tint(.pink)

            .onChange(of: store.globalError) { _, newValue in
                showingError = newValue != nil
            }
            .onChange(of: previewPlayer.lastError) { _, newValue in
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
}
