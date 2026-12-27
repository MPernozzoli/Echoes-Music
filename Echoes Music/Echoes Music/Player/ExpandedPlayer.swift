import AVKit
import MusicKit
import SwiftUI

/// The player, opened from the strip: a sheet on iPhone, a trailing inspector on iPad and Mac.
/// It starts with why the song is here; no other player can say that.
struct ExpandedPlayer: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(PageSignals.self) private var signals
    @Environment(FeedbackPrompter.self) private var prompter
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    /// Closes the sheet or the inspector.
    let onClose: () -> Void

    /// While the slider is held, the time it points at.
    @State private var scrub: TimeInterval?
#if os(iOS)
    @State private var showsOffer = false
#endif
    @State private var answers = 0
    @State private var keeps = 0

    private var margin: CGFloat { Space.margin }
    private var large: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if let song = player.currentSong {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        artwork(song).padding(.top, Space.margin)
                        titles(song).padding(.top, Space.margin)
                        timeline.padding(.top, Space.row)
                        transport.padding(.top, Space.block)
                        // The answer stays within reach without scrolling; Apple's offer comes after it.
                        if let origin, origin.takesFeedback { verdicts(origin).padding(.top, Space.margin) }
                        actions(song) { withAnimation(.echoes) { proxy.scrollTo(Anchor.queue, anchor: .top) } }
                            .padding(.top, Space.section)
                        if player.engine == .preview { previewNote.padding(.top, Space.section) }
                        queue.padding(.top, Space.turnGap).id(Anchor.queue)
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, Space.block)
                    .padding(.bottom, Space.section)
                    .frame(maxWidth: 460)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .background(Color.ground)
        .sensoryFeedback(.selection, trigger: answers)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: keeps)
        .onChange(of: player.currentSongID) { _, id in
            scrub = nil
            if id == nil { onClose() }
        }
#if os(iOS)
        .musicSubscriptionOffer(isPresented: $showsOffer)
#endif
    }

    private enum Anchor { static let queue = "queue" }

    // MARK: Why it is here

    /// The turn the song was proposed in: from the queue, else from where it was kept or last played.
    private var origin: PlayerOrigin? {
        guard let item = player.currentItem else { return nil }
        return PlayerOrigin.find(item, in: store)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Space.row) {
            if let origin {
                Button {
                    store.selectedSection = .moment
                    store.selectConversation(origin.conversationID)
                    signals.reveal = origin.searchID
                    signals.leaveCollection += 1
                    if signals.playerIsSheet { onClose() }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("From this moment").font(.fact).foregroundStyle(.ink3)
                        Text(origin.phrase)
                            .display(.momentTitle)
                            .foregroundStyle(.ink)
                            .lineLimit(large ? nil : 2)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: Space.target, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Goes back to that request")
            } else {
                Spacer(minLength: 0).frame(minHeight: Space.target)
            }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.ink)
                    .frame(width: Space.target, height: Space.target)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel("Close player")
            .accessibilityInputLabels(["Close player", "Close"])
        }
    }

    // MARK: Song

    private func artwork(_ song: Song) -> some View {
        // At accessibility sizes the cover shrinks so the controls stay on the first screen.
        Group {
            if large {
                Artwork(song, side: 148)
            } else {
                Artwork(song, fills: 420)
            }
        }
        .frame(maxWidth: .infinity, alignment: large ? .leading : .center)
    }

    private func titles(_ song: Song) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(song.title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.ink)
                .lineLimit(large ? nil : 2)
            Text(song.artist)
                .font(.body)
                .foregroundStyle(.ink2)
                .lineLimit(large ? nil : 1)
            let facts = [song.album, song.releaseYear.map { String($0) } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
            if !facts.isEmpty {
                Text(facts).font(.fact).foregroundStyle(.ink3).lineLimit(large ? nil : 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var timeline: some View {
        let length = max(player.duration, 0.1)
        let shown = min(scrub ?? player.currentTime, length)
        return VStack(spacing: 0) {
            Slider(value: Binding(get: { shown }, set: { scrub = $0 }), in: 0...length) { editing in
                if !editing, let scrub {
                    player.seek(to: scrub)
                    self.scrub = nil
                }
            }
            .tint(.glow)
            .disabled(player.duration <= 0)
            .accessibilityLabel("Position")
            .accessibilityValue(Text("\(Self.clock(shown)) of \(Self.clock(player.duration))"))
            HStack {
                Text(verbatim: Self.clock(shown))
                Spacer()
                Text(verbatim: "−" + Self.clock(max(0, player.duration - shown)))
            }
            .font(.fact)
            .monospacedDigit()
            .foregroundStyle(.ink3)
            .accessibilityHidden(true)
        }
    }

    static func clock(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.isFinite ? max(0, seconds.rounded(.down)) : 0).formatted(.time(pattern: .minuteSecond))
    }

    /// Apple's own subscription, offered by Apple's own sheet. It has nothing to do with Echoes' purchase.
    private var previewNote: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("You’re hearing a preview. With an Apple Music subscription, songs play in full.")
                .font(.fact)
                .foregroundStyle(.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Button {
#if os(iOS)
                showsOffer = true
#else
                if let url = URL(string: "https://music.apple.com/subscribe") { openURL(url) }
#endif
            } label: {
                Text("See Apple Music")
                    .font(.action)
                    .foregroundStyle(.ink)
                    .frame(minHeight: Space.target)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Apple’s subscription offer")
        }
    }

    // MARK: Transport

    private var transport: some View {
        HStack(spacing: Space.turnGap) {
            side("backward.fill", label: "Previous", enabled: player.canGoPrevious) { await player.previous() }
            Button {
                Task { await player.toggleCurrentPlayback() }
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.onGlow)
                    .frame(width: 64, height: 64)
                    .background(Color.glow, in: .circle)
                    .contentShape(.circle)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
            .accessibilityInputLabels(player.isPlaying ? ["Pause"] : ["Play"])
            side("forward.fill", label: "Next", enabled: player.canGoNext) { await player.next() }
        }
        .frame(maxWidth: .infinity)
    }

    private func side(_ symbol: String, label: LocalizedStringKey, enabled: Bool, action: @escaping () async -> Void) -> some View {
        Button {
            Task { await action() }
        } label: {
            Image(systemName: symbol)
                .font(.title2.weight(.medium))
                .foregroundStyle(.ink)
                .frame(width: max(Space.target, 52), height: max(Space.target, 52))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    // MARK: Answer

    private func verdicts(_ origin: PlayerOrigin) -> some View {
        let layout = large ? AnyLayout(VStackLayout(spacing: Space.tight)) : AnyLayout(HStackLayout(spacing: Space.tight))
        return layout {
            verdict("This is it", symbol: "checkmark", .fits, origin)
            verdict("Not this", symbol: "xmark", .doesNotFit, origin)
        }
    }

    private func verdict(_ title: LocalizedStringKey, symbol: String, _ value: SongVerdict, _ origin: PlayerOrigin) -> some View {
        let chosen = origin.verdict == value
        return Button {
            let first = !(store.conversations.first { $0.id == origin.conversationID }?.searches ?? [])
                .contains { !($0.feedbackDates ?? [:]).isEmpty }
            store.setFeedback(chosen ? nil : value, for: origin.row, searchID: origin.searchID, conversationID: origin.conversationID)
            answers += 1
            // The row under the page shows the same answer, and the note about when it counts.
            if !chosen {
                prompter.answered(QuestionRule.Target(conversationID: origin.conversationID, searchID: origin.searchID,
                                                      songID: origin.row.id), firstInMoment: first)
            }
        } label: {
            Label(title, systemImage: symbol)
                .font(.action)
                .foregroundStyle(chosen ? (value == .fits ? Color.onGlow : Color.ground) : Color.ink)
                .frame(maxWidth: .infinity, minHeight: max(Space.target, 44))
                .background {
                    if chosen {
                        Capsule().fill(value == .fits ? Color.glow : Color.ink)
                    } else {
                        Capsule().strokeBorder(Color.edge, lineWidth: 1)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    // MARK: Keep, versions, AirPlay, queue

    private func actions(_ song: Song, showQueue: @escaping () -> Void) -> some View {
        let kept = store.isFavorite(song)
        let versions = origin?.otherVersions(than: song) ?? []
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            tool(kept ? "Kept" : "Keep", symbol: kept ? "bookmark.fill" : "bookmark") {
                store.toggleFavorite(song, origin: origin.map {
                    MomentReference(conversationID: $0.conversationID, searchID: $0.searchID, phrase: $0.phrase)
                })
                keeps += 1
            }
            .accessibilityLabel(kept ? "Remove from kept" : "Keep")
            if !versions.isEmpty, let origin {
                Menu {
                    ForEach(versions) { version in
                        Button {
                            play(version, in: origin)
                        } label: {
                            Text(version.title)
                            Text([version.album, version.releaseYear.map { String($0) } ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                        }
                    }
                } label: {
                    toolLabel("Other versions") { symbol("square.stack") }
                }
                .buttonStyle(.plain)
#if os(macOS)
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
#endif
            }
#if !os(visionOS)
            // The system's own button, under the same kind of label as its neighbours.
            toolLabel("AirPlay") { RoutePicker().frame(width: 28, height: 28) }
#endif
            if player.queue.count - player.currentIndex > 1 {
                tool("Queue", symbol: "list.bullet", action: showQueue)
            }
        }
    }

    private func tool(_ title: LocalizedStringKey, symbol name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { toolLabel(title) { symbol(name) } }.buttonStyle(.plain)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.title3.weight(.medium)).foregroundStyle(.ink).frame(height: 28)
    }

    /// A symbol over its word; in a line at accessibility sizes.
    private func toolLabel(_ title: LocalizedStringKey, @ViewBuilder icon: () -> some View) -> some View {
        let layout = large ? AnyLayout(HStackLayout(spacing: Space.row)) : AnyLayout(VStackLayout(spacing: Space.hair))
        return layout {
            icon()
            Text(title)
                .font(large ? .body : .caption)
                .foregroundStyle(large ? .ink : .ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: large ? nil : .infinity, minHeight: Space.target)
        .contentShape(.rect)
    }

    /// Another edition replaces the row's recording in the queue, and the row remembers it.
    private func play(_ version: Song, in origin: PlayerOrigin) {
        store.chooseVersion(version, for: origin.row, searchID: origin.searchID, conversationID: origin.conversationID)
        guard player.canPlay(version), let current = player.currentSong else { return }
        let songs = player.queue.map { $0.song.id == current.id ? version : $0.song }
        player.play(songs: songs, startingAt: version, context: player.currentItem?.context)
    }

    // MARK: Up next

    @ViewBuilder private var queue: some View {
        let next = Array(player.queue.dropFirst(player.currentIndex + 1))
        if !next.isEmpty {
            VStack(alignment: .leading, spacing: Space.tight) {
                Text("Up next")
                    .font(.headline)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                ForEach(next) { item in
                    Button {
                        player.play(songs: player.queue.map(\.song), startingAt: item.song, context: item.context)
                    } label: {
                        HStack(spacing: Space.row) {
                            Artwork(item.song, side: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.song.title).font(.song).foregroundStyle(.ink).lineLimit(large ? nil : 1)
                                Text(item.song.artist).font(.meta).foregroundStyle(.ink2).lineLimit(large ? nil : 1)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .hoverRow()
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                }
            }
        }
    }
}

/// Where the playing song came from: the turn that proposed it.
struct PlayerOrigin {
    let conversationID: String
    let searchID: String
    /// The phrase as the page shows it.
    let phrase: String
    /// The row of that turn the song belongs to, with its other editions.
    let row: Song
    let verdict: SongVerdict?
    /// Rows of an interpreted or keyword result take an answer; exact catalogue rows do not.
    let takesFeedback: Bool

    func otherVersions(than song: Song) -> [Song] {
        var main = row
        main.alternateVersions = nil
        return ([main] + (row.alternateVersions ?? [])).filter { $0.id != song.id }
    }

    @MainActor static func find(_ item: PlaybackQueueItem, in store: EchoesStore) -> PlayerOrigin? {
        let song = item.song
        let kept = store.keptSongs.first { $0.id == song.id }?.origin
        let played = store.listenHistory.first { $0.song.id == song.id }
        let places: [(conversation: String, search: String)] = [
            item.context.map { ($0.conversationID, $0.searchID) },
            kept.map { ($0.conversationID, $0.searchID) },
            played.map { ($0.conversationID, $0.searchID) }
        ].compactMap { $0 }
        for place in places {
            guard let record = store.conversations.first(where: { $0.id == place.conversation })?
                    .searches.first(where: { $0.id == place.search }),
                  let row = Song.grouped(record.songs).first(where: { row in
                      row.id == song.id || (row.alternateVersions ?? []).contains { $0.id == song.id }
                  }) else { continue }
            // An answer belongs to the request that is playing, not to an older one the song was kept from.
            let live = item.context?.searchID == record.id
            return PlayerOrigin(conversationID: place.conversation, searchID: record.id, phrase: PhraseText.shown(record),
                                row: row, verdict: record.feedback?[row.id],
                                takesFeedback: live && record.listeningMode?.exact != true)
        }
        return nil
    }
}

#if !os(visionOS)
/// The system's route picker, in `ink`.
private struct RoutePicker {}

#if os(macOS)
extension RoutePicker: NSViewRepresentable {
    func makeNSView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.isRoutePickerButtonBordered = false
        return view
    }

    func updateNSView(_ view: AVRoutePickerView, context: Context) {
        view.setRoutePickerButtonColor(NSColor(Color.ink), for: .normal)
        view.setRoutePickerButtonColor(NSColor(Color.glow), for: .active)
    }
}
#else
extension RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {
        view.tintColor = UIColor(Color.ink)
        view.activeTintColor = UIColor(Color.glow)
    }
}
#endif
#endif
