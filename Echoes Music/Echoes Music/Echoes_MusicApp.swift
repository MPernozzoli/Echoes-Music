//
//  Echoes_MusicApp.swift
//  Echoes Music
//
//  Created by Massimo Pernozzoli on 09/04/2026.
//

import SwiftUI
import SwiftData

@main
struct Echoes_MusicApp: App {
    private let modelContainer: ModelContainer
    @StateObject private var store: EchoesStore
    @StateObject private var previewPlayer: PreviewPlayerStore

    init() {
        let container = NativeModelContainer.make()
        modelContainer = container
        _store = StateObject(wrappedValue: EchoesStore(preview: false, modelContainer: container))
        _previewPlayer = StateObject(wrappedValue: PreviewPlayerStore())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(previewPlayer)
        }
        .modelContainer(modelContainer)
    }
}
