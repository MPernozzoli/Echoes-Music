import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// One turn of a moment: the phrase with its trail, what the friend says, the songs, and where to go next.
/// Nothing here names how the songs were found. The songs shrink down the list when they were chosen
/// for the words, closest first: that is expression, not a label.
struct TurnView: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(PageSignals.self) private var signals
    @Environment(ShapeHandoff.self) private var shape
    @Environment(\.dynamicTypeSize) private var typeSize

    let record: SearchRecord
    let conversationID: String
    /// The first turn of the moment sets the phrase large; refinements are smaller.
    let first: Bool
    /// Only the newest turn keeps its trail and its refinements.
    let newest: Bool
    /// Two columns: words in the leading 38%, songs in the trailing 62%.
    let wide: Bool
    let width: CGFloat

    @State private var lastPass = false
    /// The first cover of this turn came up through the liquid that kept the wait company.
    @State private var resolved = false

    private var exact: Bool { record.listeningMode?.exact == true }
    private var interpreted: Bool { record.ordering == .intelligence }
    private var phrase: String { PhraseText.shown(record) }
    private var songs: [Song] { Song.grouped(record.songs) }
    private var arrived: Bool { signals.arrived == record.id }
    private var coverArrival: ShapeHandoff.Ending? { shape.ending.flatMap { $0.turnID == record.id ? $0 : nil } }

    /// An album is listed by track number: there is no first cover for the liquid to pour into.
    static func leadsWithCover(_ record: SearchRecord) -> Bool {
        record.listeningMode != .album && !record.songs.isEmpty
    }

    private var trail: EchoPhrase.Trail {
        guard newest, interpreted else { return .none }
        return lastPass ? .full : .rest
    }

    var body: some View {
        Group {
            if wide {
                HStack(alignment: .top, spacing: Space.turnGap) {
                    words.frame(width: max(0, (width - Space.turnGap) * 0.38), alignment: .leading)
                    list.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    words
                    list.padding(.top, Space.section)
                }
            }
        }
        .onChange(of: coverArrival != nil, initial: true) { _, resolving in
            if resolving { resolved = true }
        }
        .onChange(of: arrived, initial: true) { _, arrived in
            guard arrived, interpreted else { return }
            // One last pass at full strength, then the trail comes to rest.
            lastPass = true
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                lastPass = false
            }
        }
    }

    // MARK: Words

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            if record.hadPhoto == true {
                Text("With a photo").font(.fact).foregroundStyle(.ink3).padding(.bottom, Space.tight)
            }
            EchoPhrase(text: phrase, role: .phrase(phrase, first: first), trail: trail)
                .fixedSize(horizontal: false, vertical: true)
#if os(macOS)
                .textSelection(.enabled)
#endif
                .contextMenu { phraseMenu }
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel(Text("Your request: \(phrase)"))

            if !spoken.isEmpty {
                reply.padding(.top, Space.block)
                    .modifier(ArrivesWithCover(active: coverArrival != nil))
            }
            if wide, newest { refinements.padding(.top, Space.section) }
        }
    }

    /// What the friend says with the songs. Moments saved before replies were written this way stored
    /// a bare "Title · Artist" for a looked-up song or album: that is not something to say.
    private var spoken: String {
        let text = record.narrativeReply.trimmingCharacters(in: .whitespacesAndNewlines)
        return exact && text == record.reference ? "" : text
    }

    /// Said whole: it is short by construction, and what is honest in it often comes last.
    private var reply: some View {
        Text(spoken)
            .font(.reading)
            .foregroundStyle(.ink)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
#if os(macOS)
            .textSelection(.enabled)
#endif
    }

    @ViewBuilder private var phraseMenu: some View {
        Button("Copy", systemImage: "doc.on.doc") { Pasteboard.copy(phrase) }
        if record.surprise != true {
            Button("Edit and resend", systemImage: "pencil") {
                store.draft.text = record.prompt == PhraseText.photoPrompt ? "" : record.prompt
                signals.focus += 1
            }
        }
    }

    // MARK: Songs

    private var list: some View {
        let rows = songs
        let feedback = record.feedback ?? [:]
        let chosen = record.chosenVersions ?? [:]
        let queue = rows.map { row -> Song in
            var main = row
            main.alternateVersions = nil
            return ([main] + (row.alternateVersions ?? [])).first { $0.id == chosen[row.id] } ?? main
        }
        let turn = TurnContext(conversationID: conversationID, searchID: record.id, phrase: phrase,
                               takesFeedback: !exact, prompt: record.prompt)
        let album = record.listeningMode == .album
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Space.row) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, song in
                    SongRow(song: song, side: side(index, of: rows.count), queue: queue, turn: turn,
                            verdict: feedback[song.id], chosenID: chosen[song.id],
                            trackNumber: album ? index + 1 : nil,
                            position: (index + 1, rows.count))
                        .environment(\.coverArrival, index == 0 ? coverArrival : nil)
                        // The first row does not fade in or move when the liquid is pouring into its cover.
                        .modifier(Arrival(index: index, active: arrived && !(index == 0 && (resolved || coverArrival != nil)),
                                          after: resolved || coverArrival != nil ? 0.42 : 0))
                }
            }
            if !wide, newest { refinements.padding(.top, Space.section) }
        }
    }

    /// 148, 72, 72, then 52: the songs chosen for the words fade down the list like the echo above them.
    private func side(_ index: Int, of count: Int) -> CGFloat {
        guard interpreted, !exact else { return 52 }
        return index == 0 ? 148 : index < 3 ? 72 : 52
    }

    // MARK: Refinements

    @ViewBuilder private var refinements: some View {
        if !exact {
            let rejected = (record.feedback ?? [:]).values.filter { $0 == .doesNotFit }.count
            let more = rejected >= 2 ? String(localized: "Others, further from these") : String(localized: "More like these")
            let options = [more] + record.adjacentInterpretations.prefix(2)
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.tight))
                : AnyLayout(FlowLayout(spacing: Space.tight, lineSpacing: Space.tight))
            layout {
                ForEach(options, id: \.self) { option in
                    Button {
                        store.draft.text = option
                        signals.focus += 1
                    } label: {
                        Text(option)
                            .font(.action)
                            .foregroundStyle(.ink)
                            .multilineTextAlignment(.leading)
                            .padding(.horizontal, Space.block)
                            .frame(minHeight: Space.target)
                            .overlay { Capsule().strokeBorder(Color.edge, lineWidth: 1) }
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Writes it in the field")
                }
            }
        }
    }
}

/// Songs arriving: each fades in from 12pt below, 60ms apart, the first five only.
private struct Arrival: ViewModifier {
    let index: Int
    let active: Bool
    /// The liquid is on its way up to the first cover: the rows under it wait until it has passed.
    var after = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(active && !shown ? 0 : 1)
            .offset(y: active && !shown && !reduceMotion ? 12 : 0)
            // The turn can be on the page a moment before it is known to have just arrived.
            .onChange(of: active, initial: true) { _, active in
                guard active, !shown else { return }
                let animation: Animation = reduceMotion
                    ? .easeOut(duration: 0.20)
                    : .easeOut(duration: 0.40).delay(after + 0.06 * Double(min(index, 4)))
                withAnimation(animation) { shown = true }
            }
    }
}

enum Pasteboard {
    static func copy(_ text: String) {
#if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
#else
        UIPasteboard.general.string = text
#endif
    }
}
