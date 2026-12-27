import SwiftUI

/// What was played in Echoes, by day, with the moment each song came from.
struct RecentSongsScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(PageSignals.self) private var signals
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var confirmsClear = false

    private struct Day: Identifiable {
        let id: Date
        var entries: [ListenEntry]
    }

    /// Newest first; a song played several times in a day is listed once for that day.
    private var days: [Day] {
        let calendar = Calendar.current
        var days: [Day] = []
        var seen = Set<String>()
        for entry in store.listenHistory {
            let day = calendar.startOfDay(for: entry.listenedAt)
            guard seen.insert("\(day.timeIntervalSinceReferenceDate)|\(entry.song.id)").inserted else { continue }
            if days.last?.id == day {
                days[days.count - 1].entries.append(entry)
            } else {
                days.append(Day(id: day, entries: [entry]))
            }
        }
        return days
    }

    var body: some View {
        let days = days
        let songs = days.flatMap { $0.entries.map(\.song) }
        SongListFrame(empty: days.isEmpty ? "The songs you play appear here." : nil) {
            ForEach(days) { day in
                Section {
                    ForEach(day.entries) { entry in
                        SongRow(song: entry.song, queue: songs,
                                origin: store.origin(conversationID: entry.conversationID, searchID: entry.searchID, signals: signals))
                            .songListRow(sizeClass)
                    }
                } header: {
                    Text(Self.title(day.id)).songListHeader()
                }
            }
        } notice: {
            EmptyView()
        }
        .navigationTitle("Recently played")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("More", systemImage: "ellipsis") {
                    Button("Clear history", systemImage: "trash", role: .destructive) { confirmsClear = true }
                }
                .disabled(days.isEmpty)
            }
        }
        .tint(.ink)
        .confirmationDialog("Clear the list of played songs?", isPresented: $confirmsClear, titleVisibility: .visible) {
            Button("Clear history", role: .destructive) { store.clearListenHistory() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It will be cleared on all your devices. Moments and kept songs stay.")
        }
    }

    /// "Today", "Yesterday", then the weekday and the date.
    static func title(_ day: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDate(day, inSameDayAs: now) { return String(localized: "Today") }
        if calendar.isDateInYesterday(day) { return String(localized: "Yesterday") }
        let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: now)
        let text = day.formatted(sameYear ? .dateTime.weekday(.wide).day().month(.wide) : .dateTime.day().month(.wide).year())
        return text.prefix(1).capitalized + text.dropFirst()
    }
}
