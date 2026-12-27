import SwiftUI

/// The Collection: the destinations, then every moment by its last activity.
struct CollectionSidebar: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(PageSignals.self) private var signals

    @Binding var compactColumn: NavigationSplitViewColumn

    enum Item: Hashable {
        case newMoment, kept, recent, catalogue
        case moment(String)
    }

    @State private var selection: Item?
    /// The next change of `selection` comes from the app, not from a tap.
    @State private var syncing = false
    @State private var renaming: ConversationThread?
    @State private var deleting: ConversationThread?
#if DEBUG
    /// Sample data: `--ui-term` opens the screen with a search already typed.
    @State private var query = SampleScene.isActive ? SampleScene.argument("--ui-term") ?? "" : ""
#else
    @State private var query = ""
#endif
    @FocusState private var searching: Bool

    private var compact: Bool { signals.isCompact }
    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// What the detail column shows now.
    private var current: Item {
        switch store.selectedSection {
        case .kept: .kept
        case .recent: .recent
        case .catalogue: .catalogue
        case .moment: store.isBlankMoment ? .newMoment : .moment(store.activeConversationID)
        }
    }

    var body: some View {
        let found = term.isEmpty ? store.conversations : store.conversations.filter { MomentSearch.matches($0, term) }
        List(selection: $selection) {
            if term.isEmpty {
                Section {
                    Destination(title: "New moment", symbol: "square.and.pencil").tag(Item.newMoment)
                    Destination(title: "Kept songs", symbol: "bookmark").badge(store.keptSongs.count).tag(Item.kept)
                    Destination(title: "Recently played", symbol: "clock").tag(Item.recent)
                    Destination(title: "Apple Music catalogue", symbol: "magnifyingglass").tag(Item.catalogue)
                }
                .collectionRow(compact)
                if store.conversations.isEmpty {
                    Section {
                        Text("The moments you write stay here.")
                            .font(.fact)
                            .foregroundStyle(.ink2)
                            .selectionDisabled()
                    }
                    .collectionRow(compact)
                }
            }
            ForEach(MomentGroup.make(found)) { group in
                Section {
                    ForEach(group.moments) { moment in
                        MomentRow(moment: moment, found: term.isEmpty ? nil : MomentSearch.reason(moment, term), lines: compact ? 2 : 3)
                            .tag(Item.moment(moment.id))
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                // No destructive role here: the row must stay until the dialog is answered.
                                Button("Delete", systemImage: "trash") { deleting = moment }.tint(.danger)
                                Button("Rename", systemImage: "pencil") { renaming = moment }.tint(.edge)
                            }
                            .contextMenu {
                                Button("Rename", systemImage: "pencil") { renaming = moment }
                                Button("Delete", systemImage: "trash", role: .destructive) { deleting = moment }
                            }
                            .accessibilityAction(named: "Rename") { renaming = moment }
                            .accessibilityAction(named: "Delete") { deleting = moment }
                    }
                } header: {
                    Text(group.title)
                }
                .collectionRow(compact)
            }
        }
        .collectionStyle(compact)
        .overlay {
            if !term.isEmpty, found.isEmpty { ContentUnavailableView.search(text: term) }
        }
        .navigationTitle("Collection")
        .searchable(text: $query, placement: placement, prompt: "Search your moments")
        .searchFocused($searching)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { settingsButton }
        }
        .compactPlayerStrip(compact)
        .onAppear(perform: sync)
        .onChange(of: current) { _, _ in sync() }
        .onChange(of: compact) { _, _ in sync() }
        .onChange(of: selection) { _, new in
            if syncing {
                syncing = false
                return
            }
            guard let new else { return }
            open(new)
            sync()
        }
        .onChange(of: signals.searchMoments) { _, _ in
            Task {
                // The column comes forward first; the field can take the focus once it is on screen.
                try? await Task.sleep(for: .milliseconds(compact ? 450 : 50))
                searching = true
            }
        }
        .onChange(of: searching) { _, active in signals.setTyping("collection", active) }
        .onChange(of: renaming == nil) { _, closed in signals.setTyping("rename", !closed) }
        .momentDialogs(renaming: $renaming, deleting: $deleting)
    }

    private var placement: SearchFieldPlacement {
#if os(macOS)
        .sidebar
#else
        compact ? .automatic : .sidebar
#endif
    }

    @ViewBuilder private var settingsButton: some View {
#if os(macOS)
        SettingsLink { Label("Settings", systemImage: "gearshape") }
#else
        Button("Settings", systemImage: "gearshape") { signals.showsSettings = true }
            .tint(.ink)
#endif
    }

    /// Beside the page the list marks what is open. As a page of its own (compact width) it marks
    /// nothing, so every tap is a choice, also of the row that is already open.
    private func sync() {
        let wanted: Item? = compact ? nil : current
        guard selection != wanted else { return }
        syncing = true
        selection = wanted
    }

    private func open(_ item: Item) {
        switch item {
        case .newMoment:
            store.selectedSection = .moment
            store.newMoment()
            signals.focus += 1
        case .kept: store.selectedSection = .kept
        case .recent: store.selectedSection = .recent
        case .catalogue: store.selectedSection = .catalogue
        case .moment(let id):
            store.selectedSection = .moment
            store.selectConversation(id)
        }
        compactColumn = .detail
    }
}

/// "Search your moments": titles, phrases, songs and artists.
enum MomentSearch {
    static func matches(_ moment: ConversationThread, _ term: String) -> Bool {
        func has(_ text: String) -> Bool { text.range(of: term, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        if has(moment.title) { return true }
        return moment.searches.contains { record in
            has(PhraseText.shown(record)) || record.songs.contains { has($0.title) || has($0.artist) }
        }
    }

    /// What matched when it was not the title: the phrase, or the song. Shown under the title,
    /// so a result never looks unrelated to the search.
    static func reason(_ moment: ConversationThread, _ term: String) -> String? {
        func has(_ text: String) -> Bool { text.range(of: term, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        if has(moment.title) { return nil }
        for record in moment.searches {
            let phrase = PhraseText.shown(record)
            if has(phrase) { return phrase }
            if let song = record.songs.first(where: { has($0.title) || has($0.artist) }) {
                return "\(song.title) · \(song.artist)"
            }
        }
        return nil
    }
}

private extension View {
    /// In compact width the Collection is a page of its own: plain rows on `ground`, no containers.
    /// Beside the page it keeps the system's sidebar.
    @ViewBuilder func collectionStyle(_ compact: Bool) -> some View {
        if compact {
            listStyle(.plain).scrollContentBackground(.hidden).background(Color.ground)
        } else {
            listStyle(.sidebar)
        }
    }

    /// In compact width the player strip also stands at the bottom of the Collection.
    @ViewBuilder func compactPlayerStrip(_ compact: Bool) -> some View {
        if compact { playerStripInset() } else { self }
    }
}

private extension View {
    /// Rows of the compact Collection sit straight on the page.
    @ViewBuilder func collectionRow(_ compact: Bool) -> some View {
        if compact {
            listRowBackground(Color.ground).listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: Space.margin, bottom: 6, trailing: Space.margin))
        } else {
            self
        }
    }
}

/// A moment in the Collection: its title in the display face, when and how many songs, and its
/// first three covers stepping down in size: decay in miniature.
private struct MomentRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let moment: ConversationThread
    /// While searching: what matched, when it is not the title.
    var found: String?
    /// The sidebar column is narrow: a title gets one more line there.
    var lines = 2

    var body: some View {
        let count = moment.searches.reduce(0) { $0 + Song.grouped($1.songs).count }
        HStack(alignment: .bottom, spacing: Space.row) {
            VStack(alignment: .leading, spacing: 2) {
                Text(moment.title)
                    .display(.momentTitle)
                    .foregroundStyle(.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? 4 : lines)
                if let found {
                    Text(verbatim: found)
                        .font(.meta)
                        .foregroundStyle(.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                }
                Text(verbatim: stamp + " · " + String(localized: "\(count) songs"))
                    .font(.fact)
                    .monospacedDigit()
                    .foregroundStyle(.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize {
                HStack(alignment: .bottom, spacing: Space.hair) {
                    let covers = Array(Song.grouped(moment.searches.last?.songs ?? []).prefix(3))
                    ForEach(Array(covers.enumerated()), id: \.element.id) { index, song in
                        Artwork(song, side: [40, 28, 20][index])
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    /// The time for today and yesterday, the day for older moments.
    private var stamp: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(moment.updatedAt) || calendar.isDateInYesterday(moment.updatedAt) {
            return moment.updatedAt.formatted(date: .omitted, time: .shortened)
        }
        return moment.updatedAt.formatted(.dateTime.day().month(.abbreviated))
    }
}

/// Moments by last activity: Today, Yesterday, Last 7 days, Last 30 days, then month names.
struct MomentGroup: Identifiable {
    let id: String
    let title: String
    var moments: [ConversationThread]

    static func make(_ moments: [ConversationThread], now: Date = Date(), calendar: Calendar = .current) -> [MomentGroup] {
        var groups: [MomentGroup] = []
        let today = calendar.startOfDay(for: now)
        for moment in moments {
            let day = calendar.startOfDay(for: moment.updatedAt)
            let age = calendar.dateComponents([.day], from: day, to: today).day ?? 0
            let key: String, title: String
            switch age {
            case ...0: (key, title) = ("today", String(localized: "Today"))
            case 1: (key, title) = ("yesterday", String(localized: "Yesterday"))
            case 2...7: (key, title) = ("week", String(localized: "Last 7 days"))
            case 8...30: (key, title) = ("month", String(localized: "Last 30 days"))
            default:
                let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: now)
                let name = day.formatted(sameYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
                (key, title) = (day.formatted(.dateTime.year().month(.twoDigits)), name.prefix(1).capitalized + name.dropFirst())
            }
            if let index = groups.firstIndex(where: { $0.id == key }) {
                groups[index].moments.append(moment)
            } else {
                groups.append(MomentGroup(id: key, title: title, moments: [moment]))
            }
        }
        return groups
    }
}

/// A destination row. The symbol is drawn in `glow` by name: on the Mac a sidebar would otherwise
/// take the accent colour chosen in System Settings.
private struct Destination: View {
    let title: LocalizedStringKey
    let symbol: String

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).foregroundStyle(.glow)
        }
    }
}
