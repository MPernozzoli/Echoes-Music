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
    @State private var signals = PageSignals()
    @State private var prompter = FeedbackPrompter()

    init() {
        _ = DisplayType.family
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
                } else {
                    IntelligenceGate { ContentView() }
                }
#else
                IntelligenceGate { ContentView() }
#endif
            }
            .environmentObject(store)
            .environmentObject(previewPlayer)
            .environment(signals)
            .environment(prompter)
        }
        .modelContainer(modelContainer)
        .commands { EchoesCommands(store: store, player: previewPlayer, signals: signals, prompter: prompter) }
#if os(macOS)
        .defaultSize(width: 1060, height: 820)
#endif

#if os(macOS)
        Settings {
            SettingsRoot { EmptyView() }
                .frame(width: 520, height: 640)
                .environmentObject(store)
                .environmentObject(previewPlayer)
                .environment(signals)
                .preferredColorScheme(store.preferredColorScheme)
        }
#endif
    }
}
