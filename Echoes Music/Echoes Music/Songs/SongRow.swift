import SwiftUI

/// The turn a row belongs to. Rows outside a moment (kept songs, the catalogue) have none.
struct TurnContext: Hashable {
    let conversationID: String
    let searchID: String
    /// The phrase as shown, kept with a song when it is kept from here.
    let phrase: String
    /// Rows of an interpreted or keyword result take an answer; exact catalogue rows do not.
    let takesFeedback: Bool
    /// What the model-facing prompt was, for the listening record.
    let prompt: String

    var playback: PlaybackQueueContext {
        PlaybackQueueContext(prompt: prompt, conversationID: conversationID, searchID: searchID)
    }
}

/// One song. Shared by every list: the size says where it stands, never a score.
struct SongRow: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(FeedbackPrompter.self) private var prompter
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.coverArrival) private var coverArrival

    /// The row's work, with its other editions in `alternateVersions`.
    let song: Song
    /// Artwork side: 148 for the lead of an interpreted result, then 72, then 52.
    var side: CGFloat = 52
    /// The recordings of the list in order, each as its row shows it.
    let queue: [Song]
    var turn: TurnContext? = nil
    var verdict: SongVerdict? = nil
    /// The edition picked for this row in its moment.
    var chosenID: String? = nil
    /// Album results show the track number in place of the cover: that order is real.
    var trackNumber: Int? = nil
    /// "1 of 5", for VoiceOver.
    var position: (index: Int, count: Int)? = nil
    /// Kept and recently played songs: the phrase of the moment the song came from, and the way back to it.
    var origin: (phrase: String, open: (() -> Void)?)? = nil
    /// The catalogue: "Start from this song", the bridge back to a moment.
    var onStartFrom: (() -> Void)? = nil
    /// Kept songs take the song away with a few seconds to undo.
    var onRemoveKept: (() -> Void)? = nil

#if DEBUG
    @State private var showsVersions = CommandLine.arguments.contains("--ui-expanded")
#else
    @State private var showsVersions = false
#endif
    @State private var answers = 0
    @State private var keeps = 0

    private var lead: Bool { side >= 148 }
    /// The row whose cover the waiting field gathers into.
    private var firstOfTurn: Bool { turn != nil && position?.index == 1 }
    private var large: Bool { typeSize.isAccessibilitySize }
    private var artworkSide: CGFloat { large && !lead ? 52 : side }

    private var recordings: [Song] {
        var main = song
        main.alternateVersions = nil
        return [main] + (song.alternateVersions ?? [])
    }

    /// The recording the row shows and plays.
    private var shown: Song { recordings.first { $0.id == chosenID } ?? recordings[0] }
    private var others: [Song] { recordings.filter { $0.id != shown.id } }
    private var playable: Bool { player.canPlay(shown) }
    private var kept: Bool { store.isFavorite(shown) }

    private func isCurrent(_ recording: Song) -> Bool {
        player.currentSongID == recording.id && player.currentItem?.context?.searchID == turn?.searchID
    }

    private var target: QuestionRule.Target? {
        turn.map { QuestionRule.Target(conversationID: $0.conversationID, searchID: $0.searchID, songID: song.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if verdict == .doesNotFit {
                folded
            } else {
                full
                if !others.isEmpty, showsVersions {
                    VersionsList(versions: others, isCurrent: isCurrent, onPlay: choose)
                        .padding(.leading, textEdge)
                        .transition(.opacity)
                }
                if let line = feedbackLine {
                    FeedbackLine(content: line, onAnswer: answer)
                        .padding(.leading, textEdge)
                        .transition(.opacity)
                }
            }
            if target != nil, prompter.firstAnswer == target {
                FeedbackNote().padding(.leading, verdict == .doesNotFit ? 0 : textEdge)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .fold, value: verdict)
        .animation(.echoes, value: feedbackLine)
        .contextMenu { menu }
        .sensoryFeedback(.selection, trigger: answers)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: keeps)
    }

    /// Where the text column starts, so lines under the row align with it.
    private var textEdge: CGFloat {
        if lead { return 0 }
        return trackNumber != nil ? 28 + Space.row : artworkSide + Space.row
    }

    private var feedbackLine: FeedbackLine.Content? {
        guard turn?.takesFeedback == true else { return nil }
        if verdict == .fits { return .fits }
        return prompter.current == target ? .question : nil
    }

    // MARK: Full row

    @ViewBuilder private var full: some View {
        if lead && large {
            // Accessibility sizes: the lead stacks, artwork above the text.
            VStack(alignment: .leading, spacing: Space.row) {
                HStack(alignment: .top) {
                    Button { play(shown) } label: { Artwork(shown, side: 148) }
                        .buttonStyle(.plain).disabled(!playable).accessibilityHidden(true)
                        .modifier(ResolvingCover(first: firstOfTurn))
                    Spacer(minLength: 0)
                    more.modifier(ArrivesWithCover(active: coverArrival != nil))
                }
                textColumn.modifier(ArrivesWithCover(active: coverArrival != nil))
            }
        } else {
            HStack(alignment: lead ? .top : .center, spacing: 0) {
                Button { play(shown) } label: { leadingMark }
                    .buttonStyle(.plain).disabled(!playable).accessibilityHidden(true)
                    .modifier(ResolvingCover(first: firstOfTurn))
                    .padding(.trailing, lead ? Space.block : Space.row)
                textColumn.modifier(ArrivesWithCover(active: coverArrival != nil))
                Spacer(minLength: Space.hair)
                more.modifier(ArrivesWithCover(active: coverArrival != nil))
            }
            .hoverRow()
        }
    }

    @ViewBuilder private var leadingMark: some View {
        if let trackNumber {
            Text(trackNumber, format: .number)
                .font(.fact)
                .monospacedDigit()
                .foregroundStyle(.ink3)
                .frame(width: 28, alignment: .leading)
                .frame(minHeight: 52)
                .contentShape(.rect)
        } else {
            Artwork(shown, side: artworkSide)
        }
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { play(shown) } label: {
                VStack(alignment: .leading, spacing: lead ? 4 : 2) {
                    title
                    if !playable {
                        Text(shown.artist).font(.meta).foregroundStyle(.ink3).lineLimit(large ? nil : 1)
                        Text("Not available in your country or with your subscription")
                            .font(.fact).foregroundStyle(.ink2)
                    } else if lead {
                        Text(shown.artist).font(.meta).foregroundStyle(.ink2).lineLimit(large ? nil : 2)
                        if !facts.isEmpty { Text(facts).font(.fact).foregroundStyle(.ink3) }
                    } else {
                        Text(subtitle).font(.meta).foregroundStyle(.ink2).lineLimit(large ? nil : 1)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: lead ? nil : Space.target)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!playable)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)
            .accessibilityValue(spokenValue)
            .accessibilityAddTraits(.isButton)
            .accessibilityActions { spokenActions }

            if !others.isEmpty {
                VersionsToggle(count: others.count, isOpen: $showsVersions)
            }
            if let origin { originLine(origin.phrase, open: origin.open) }
        }
    }

    /// "from: Walking alone…": why the song is in this list.
    @ViewBuilder private func originLine(_ phrase: String, open: (() -> Void)?) -> some View {
        let line = Text("from: \(phrase)")
            .font(.fact)
            .foregroundStyle(.ink3)
            .lineLimit(large ? nil : 1)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        if let open {
            Button(action: open) {
                line.contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Goes back to that moment")
        } else {
            line
        }
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(shown.title)
                .font(lead ? .songLead : .song)
                .foregroundStyle(!playable ? Color.ink3 : isCurrent(shown) ? Color.glow : Color.ink)
                .lineLimit(large ? nil : lead ? 3 : 2)
            if isCurrent(shown) {
                Image(systemName: "waveform")
                    .font(lead ? .body.weight(.medium) : .subheadline.weight(.medium))
                    .foregroundStyle(.glow)
                    .symbolEffect(.variableColor.iterative, isActive: player.isPlaying && !reduceMotion)
                    .accessibilityHidden(true)
            }
        }
    }

    /// Genre and year: facts only, never a reason.
    private var facts: String {
        [shown.emotionalTags.first ?? "", shown.releaseYear.map { String($0) } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var subtitle: String {
        [shown.artist, shown.releaseYear.map { String($0) } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var more: some View {
        Menu { menu } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.medium))
                .foregroundStyle(.ink3)
                .frame(width: Space.target, height: Space.target)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
#if os(macOS)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
#endif
        .accessibilityLabel("More")
        .accessibilityInputLabels(["More", "Options"])
    }

    // MARK: Folded row ("Not this")

    private var folded: some View {
        HStack(spacing: Space.row) {
            Text(verbatim: "\(shown.title) · \(shown.artist)")
                .font(.meta)
                .foregroundStyle(.ink3)
                .lineLimit(large ? 2 : 1)
                .accessibilityLabel(Text("\(shown.title), \(shown.artist)"))
                .accessibilityValue(Text("Not this"))
            Spacer(minLength: Space.tight)
            Button("Undo") { answer(nil) }
                .font(.action)
                .foregroundStyle(.ink)
                .buttonStyle(.plain)
                .frame(minHeight: Space.target)
                .contentShape(.rect)
        }
        .frame(minHeight: Space.target)
    }

    // MARK: Menu

    @ViewBuilder private var menu: some View {
        if let onStartFrom {
            Section {
                Button("Start from this song", systemImage: "square.and.pencil", action: onStartFrom)
            }
        }
        if turn?.takesFeedback == true {
            Section {
                Toggle(isOn: Binding(get: { verdict == .fits }, set: { answer($0 ? .fits : nil) })) {
                    Label("This is it", systemImage: "checkmark")
                }
                Toggle(isOn: Binding(get: { verdict == .doesNotFit }, set: { answer($0 ? .doesNotFit : nil) })) {
                    Label("Not this", systemImage: "xmark")
                }
            }
        }
        Section {
            Button(kept ? "Remove from kept" : "Keep", systemImage: kept ? "bookmark.fill" : "bookmark", action: keep)
#if !os(macOS)
            if shown.appleMusicID != nil {
                Button("Add to Apple Music library", systemImage: "plus", action: addToLibrary)
            }
#endif
            if !others.isEmpty {
                Button("Other versions", systemImage: "square.stack") {
                    withAnimation(.echoes) { showsVersions.toggle() }
                }
            }
        }
        if let url = shown.deepLinkURL {
            Section {
                Button("Open in Apple Music", systemImage: "arrow.up.forward.app") { openURL(url) }
                ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
            }
        }
    }

    // MARK: Actions

    private func play(_ recording: Song) {
        guard player.canPlay(recording) else { return }
        let list = queue.map { $0.id == shown.id ? recording : $0 }
        player.toggle(song: recording, queue: list, context: turn?.playback)
    }

    /// Playing another edition makes it the row's recording for this moment.
    private func choose(_ version: Song) {
        if let turn {
            store.chooseVersion(version, for: recordings[0], searchID: turn.searchID, conversationID: turn.conversationID)
        }
        guard player.canPlay(version) else { return }
        let list = queue.map { $0.id == shown.id ? version : $0 }
        player.play(songs: list, startingAt: version, context: turn?.playback)
    }

    private func answer(_ verdict: SongVerdict?) {
        guard let turn, let target else { return }
        let first = !(store.conversations.first { $0.id == turn.conversationID }?.searches ?? [])
            .contains { !($0.feedbackDates ?? [:]).isEmpty }
        store.setFeedback(verdict, for: song, searchID: turn.searchID, conversationID: turn.conversationID)
        answers += 1
        if verdict != nil { prompter.answered(target, firstInMoment: first) }
    }

    /// Keeping saves the song. It is separate from an answer and never gives one.
    private func keep() {
        if kept, let onRemoveKept {
            onRemoveKept()
            keeps += 1
            return
        }
        let origin = turn.map { MomentReference(conversationID: $0.conversationID, searchID: $0.searchID, phrase: $0.phrase) }
        store.toggleFavorite(shown, origin: origin)
        keeps += 1
    }

    private func addToLibrary() {
        Task {
            if !player.appleIsAuthorized { await player.authorizeAppleMusic() }
            if player.appleIsAuthorized { await player.saveToAppleLibrary(song: shown) }
        }
    }

    // MARK: VoiceOver

    private var spokenLabel: Text {
        var parts = [shown.title, shown.artist]
        parts += [shown.emotionalTags.first ?? "", shown.releaseYear.map { String($0) } ?? ""].filter { !$0.isEmpty }
        var label = parts.joined(separator: ", ") + "."
        if let position {
            label += " " + String(localized: "\(position.index) of \(position.count).")
        }
        return Text(verbatim: label)
    }

    private var spokenValue: Text {
        var states: [String] = []
        if !playable { states.append(String(localized: "Not available in your country or with your subscription")) }
        if isCurrent(shown), player.isPlaying { states.append(String(localized: "Playing")) }
        if verdict == .fits { states.append(String(localized: "This is it")) }
        if kept { states.append(String(localized: "Kept")) }
        return Text(verbatim: states.joined(separator: ", "))
    }

    @ViewBuilder private var spokenActions: some View {
        if turn?.takesFeedback == true {
            Button("This is it") { answer(.fits) }
            Button("Not this") { answer(.doesNotFit) }
        }
        if let onStartFrom { Button("Start from this song", action: onStartFrom) }
        Button(kept ? "Remove from kept" : "Keep", action: keep)
        if !others.isEmpty {
            Button("Other versions") { showsVersions.toggle() }
        }
        if let open = origin?.open { Button("Go to the moment", action: open) }
#if !os(macOS)
        if shown.appleMusicID != nil {
            Button("Add to Apple Music library", action: addToLibrary)
        }
#endif
    }
}
