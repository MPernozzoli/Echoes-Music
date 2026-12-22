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
        var preview = false
#if DEBUG
        preview = CommandLine.arguments.contains("--ui-results")
#endif
        _store = StateObject(wrappedValue: EchoesStore(preview: preview, modelContainer: preview ? nil : container))
        _previewPlayer = StateObject(wrappedValue: PreviewPlayerStore())
    }

    var body: some Scene {
        WindowGroup {
            Group {
#if DEBUG
                if CommandLine.arguments.contains("--echoes-check") {
                    DeviceCheck()
                } else if CommandLine.arguments.contains("--ui-results") {
                    EchoesRootView().tint(.pink)
                } else {
                    ContentView()
                }
#else
                ContentView()
#endif
            }
            .environmentObject(store)
            .environmentObject(previewPlayer)
        }
        .modelContainer(modelContainer)
#if os(macOS)
        .defaultSize(width: 1060, height: 820)
#endif
    }
}
