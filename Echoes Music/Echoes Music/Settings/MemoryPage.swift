import SwiftUI

/// What Echoes has learned about the person's taste: only what really exists, readable and erasable.
struct MemoryPage: View {
    @EnvironmentObject private var store: EchoesStore
    @State private var confirmsClear = false

    private var authorised: Bool {
        store.libraryAnalysis != .notAuthorised
    }

    var body: some View {
        let memory = store.userMemory
        let signals = MemorySignals(memory)
        Form {
            Section {
                if signals.isEmpty {
                    Text("Nothing yet. It grows as you write moments, answer, keep and play songs.")
                        .foregroundStyle(.ink2)
                } else {
                    ForEach(signals.groups, id: \.title.key) { group in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.title).font(.fact).foregroundStyle(.ink2)
                            Text(verbatim: group.names.joined(separator: ", "))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("Your taste so far")
            } footer: {
                Text("Musical preferences only: what you ask for, what you answer, keep and play. It stays on this device and in your private iCloud.")
            }

            if let summary = memory.summary, !summary.isEmpty {
                Section {
                    Text(verbatim: summary).environment(\.locale, Locale(identifier: "en"))
                } header: {
                    Text("In words")
                } footer: {
                    Text("Written by the model on this device, in English, because that is how requests read it.")
                }
            }

            Section {
                Text(Self.line(store.libraryAnalysis))
                Button("Analyse again") { store.refreshLibraryAnalysis(force: true) }
                    .disabled(!authorised || store.libraryAnalysis == .running)
                Toggle("Use my Apple Music listening history", isOn: Binding(
                    get: { store.usesAppleMusicHistory },
                    set: { store.setUseAppleMusicHistory($0) }
                ))
                // Without access to Apple Music there is no history to read: the switch has nothing to do.
                .disabled(!authorised)
            } header: {
                Text("Apple Music library")
            } footer: {
                Text("With Apple Music connected, Echoes reads which songs, albums and artists are in your library. With this switch on it also reads what you play, also outside Echoes: recent listening, play counts and what Apple Music recommends to you. It keeps artists, genres, years and play counts, on this device and in your private iCloud; they are never sent to analytics. Turning the switch off removes what came from your listening and stops reading it.")
            }

            Section {
                Button("Clear memory", role: .destructive) { confirmsClear = true }
                    .disabled(memory.isEmpty)
            }
        }
        .settingsForm()
        .navigationTitle("Memory")
#if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .confirmationDialog("Clear what Echoes has learned?", isPresented: $confirmsClear, titleVisibility: .visible) {
            Button("Clear memory", role: .destructive) { store.clearUserMemory() }
            Button("Cancel", role: .cancel) {}
        } message: {
            // What the code really does next: the library is analysed again whenever Apple Music is connected.
            if !authorised {
                Text("It is forgotten on all your devices. Moments and kept songs stay.")
            } else if store.usesAppleMusicHistory {
                Text("It is forgotten on all your devices. What comes from your Apple Music library and listening history is rebuilt at the next analysis.")
            } else {
                Text("It is forgotten on all your devices. What comes from your Apple Music library is rebuilt at the next analysis.")
            }
        }
    }

    static func line(_ status: LibraryAnalysisStatus) -> LocalizedStringResource {
        switch status {
        case .notAuthorised: "Apple Music isn’t connected, so the library isn’t read."
        case .never: "Not analysed yet"
        case .running: "Analysing…"
        case .analysed(let date, let songs): "Analysed \(MomentDate.stamp(date)) · \(String(localized: "\(songs) songs"))"
        case .failed: "The last analysis didn’t finish."
        }
    }
}

/// The strongest names of the memory, by kind. Names are shown as they were learned.
struct MemorySignals {
    struct Group {
        let title: LocalizedStringResource
        let names: [String]
    }

    let groups: [Group]
    var isEmpty: Bool { groups.isEmpty }

    init(_ memory: UserMemory, now: Date = Date()) {
        func top(_ kind: UserMemory.Entry.Kind, positive: Bool = true, _ count: Int = 6) -> [String] {
            memory.ranked(kind, positive: positive, now: now).prefix(count).map(\.name)
        }
        let all: [Group] = [
            Group(title: "Artists", names: top(.artist)),
            Group(title: "Genres", names: top(.genre)),
            Group(title: "Eras", names: top(.era, 4).map(Self.decade)),
            Group(title: "Moods that landed", names: top(.mood)),
            Group(title: "Sung languages", names: top(.language, 4)),
            Group(title: "Rarely fits", names: top(.genre, positive: false, 4) + top(.artist, positive: false, 4))
        ]
        groups = all.filter { !$0.names.isEmpty }
    }

    /// Decades are stored as "1980s"; they are shown in the reader's language.
    static func decade(_ name: String) -> String {
        guard name.count == 5, name.hasSuffix("s"), let year = Int(name.dropLast()) else { return name }
        return String(localized: "the \(year.formatted(.number.grouping(.never)))s")
    }
}
