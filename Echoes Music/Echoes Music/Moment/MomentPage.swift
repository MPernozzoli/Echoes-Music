import MusicKit
import SwiftUI

/// The page the app opens on: a blank page, or the turns of a moment, with the dock in the safe area.
struct MomentPage: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(PageSignals.self) private var signals
    @Environment(FeedbackPrompter.self) private var prompter
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @FocusState private var composing: Bool
    /// The store owns the photo with its cues, so they leave the page together.
    private var photo: PhotoAttachment { store.photo }
    /// Width of the detail column, and the height left between the bars.
    @State private var width: CGFloat = 0
    @State private var viewport: CGFloat = 0
    /// The height of the page between the toolbar and the dock: what the waiting liquid has to live in.
    @State private var page: CGFloat = 0
    @State private var nearBottom = true
    /// Where the person was while the request ran: by the time it is known to have ended, the page has already grown.
    @State private var waitedNearBottom = true
    /// A turn that arrived while the person was reading further up.
    @State private var unseen: String?
    @State private var baseline: (conversationID: String, last: String?)?
    @State private var arrivals = 0
    @State private var failures = 0
    @State private var sends = 0
    @State private var renaming: ConversationThread?
    @State private var deleting: ConversationThread?
    /// The liquid that keeps the wait company, and what becomes of it.
    @State private var shape = ShapeHandoff()

    private var margin: CGFloat { Space.page(sizeClass) }
    /// At 900pt each turn becomes a spread of two columns.
    private var wide: Bool { width >= 900 }
    private var column: CGFloat { max(0, min(width - margin * 2, wide ? 1120 : 680)) }

    private var pending: SearchRequestState? {
        guard let request = store.activeRequest, request.conversationID == store.activeConversationID else { return nil }
        // The songs are already on the page: the wait is over, even if the request closes a moment later.
        if let baseline, baseline.conversationID == request.conversationID,
           store.activeConversation?.searches.last?.id != baseline.last { return nil }
        return request
    }

    private var failure: SearchFailure? {
        pending == nil ? store.searchFailures[store.activeConversationID] : nil
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .frame(width: column, alignment: .leading)
                .coordinateSpace(.named(ShapeHandoff.space))
                .background(alignment: .topLeading) { LiquidOnPage(shape: shape) }
                .frame(maxWidth: .infinity)
                .padding(.bottom, Space.block)
            }
#if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
#endif
            .onScrollGeometryChange(for: Bool.self) { geometry in
                // The container is what shows between the toolbar and the dock; the offset starts above it by the top inset.
                geometry.contentOffset.y + geometry.contentInsets.top + geometry.containerSize.height
                    >= geometry.contentSize.height - 160
            } action: { _, near in
                nearBottom = near
                if pending != nil { waitedNearBottom = near }
                if near { unseen = nil }
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom
            } action: { _, height in
                viewport = max(0, height)
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.containerSize.height } action: { _, height in
                page = max(0, height)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .background(Color.ground)
            .dock {
                Dock(photo: photo, composing: $composing, working: pending != nil,
                     showsNewSongs: unseen != nil,
                     onNewSongs: { reveal(unseen, with: proxy) },
                     onSend: { send(proxy) },
                     onSurprise: surprise)
            }
            .onChange(of: pending?.id, initial: true) { old, new in
                requestChanged(from: old, to: new, proxy: proxy)
            }
            .onChange(of: signals.reveal, initial: true) { _, id in
                // The player and the kept songs lead back to the turn a song came from.
                guard let id else { return }
                signals.reveal = nil
                Task {
                    try? await Task.sleep(for: .milliseconds(120))
                    withAnimation(.echoes) { proxy.scrollTo(id, anchor: .top) }
                }
            }
            .onChange(of: store.activeConversationID) { _, _ in
                photo.reset()
                unseen = nil
                signals.arrived = nil
                prompter.clearNote()
                shape.clear()
            }
        }
        .environment(shape)
        .task(id: photo.item) { await photo.read() }
        .onChange(of: signals.focus) { _, _ in composing = true }
        .onChange(of: composing) { _, active in signals.setTyping("page", active) }
        .onDisappear { signals.setTyping("page", false) }
        .onChange(of: renaming == nil) { _, closed in signals.setTyping("rename-title", !closed) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { resumeAfterPermission() }
        }
        .echoArrivalHaptic(trigger: arrivals)
        .sensoryFeedback(.warning, trigger: failures)
        .sensoryFeedback(.impact(weight: .light), trigger: sends)
        .navigationTitle(store.activeConversation?.title ?? "")
#if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbarTitleMenu {
            if let moment = store.activeConversation {
                Button("Rename", systemImage: "pencil") { renaming = moment }
                Button("Delete", systemImage: "trash", role: .destructive) { deleting = moment }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New moment", systemImage: "square.and.pencil") {
                    store.newMoment()
                    composing = true
                }
                .tint(.ink)
            }
        }
        .momentDialogs(renaming: $renaming, deleting: $deleting)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        let turns = store.activeConversation?.searches ?? []
        ForEach(Array(turns.enumerated()), id: \.element.id) { index, record in
            let last = index == turns.count - 1 && pending == nil && failure == nil
            block(first: index == 0, fills: last && turns.count > 1) {
                TurnView(record: record, conversationID: store.activeConversationID, first: index == 0,
                         newest: last, wide: wide, width: column)
            }
            .id(record.id)
        }
        if let pending {
            // The wait always has the whole page under the phrase: that is where the liquid lives.
            block(first: turns.isEmpty, fills: true) {
                PendingTurn(request: pending, first: turns.isEmpty, hadPhoto: store.photo.cues != nil,
                            wide: wide, width: column, margin: margin,
                            fill: max(0, page - Space.block - (turns.isEmpty ? Space.section : Space.turn)))
            }
            .id(Anchor.pending)
        } else if let failure {
            block(first: turns.isEmpty, fills: !turns.isEmpty) {
                FailedTurn(failure: failure, first: turns.isEmpty,
                           onEdit: { edit(failure) },
                           onRetry: { retry(failure) },
                           onNewMoment: {
                               store.newMoment()
                               composing = true
                           })
            }
            .id(Anchor.failure)
        } else if store.isBlankMoment {
            BlankPage(draft: store.draft, photo: photo, composing: $composing, onSend: { send(nil) })
                .padding(.top, Space.section)
                .frame(minHeight: max(0, viewport - Space.block), alignment: .top)
                .contentShape(.rect)
                .onTapGesture { composing = true }
        }
    }

    /// A turn starts 28pt below the toolbar, 72pt below the turn before it. The newest one can
    /// fill the page, so its phrase reaches the top when it arrives.
    private func block(first: Bool, fills: Bool, @ViewBuilder _ content: () -> some View) -> some View {
        content()
            .padding(.top, first ? Space.section : Space.turn)
            .frame(minHeight: fills ? max(0, viewport - Space.block) : nil, alignment: .top)
    }

    private enum Anchor { static let pending = "pending", failure = "failure" }

    // MARK: Requests

    private func send(_ proxy: ScrollViewProxy?) {
        let draft = store.draft
        let words = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = words.isEmpty && photo.cues != nil ? PhraseText.photoPrompt : words
        guard !text.isEmpty, !store.isLoadingSearch, !photo.isAttached || photo.cues != nil else { return }
        composing = false
        sends += 1
        FirstRun.noteWritten()
        prompter.clearNote()
        Task {
            // The store clears the draft once the words have been answered.
            let outcome = await store.runSearch(prompt: text, scene: photo.cues)
            if case .delivered = outcome { photo.reset() }
        }
    }

    private func surprise() {
        composing = false
        sends += 1
        Task { await store.runSearch(prompt: "", mode: .lucky) }
    }

    private func retry(_ failure: SearchFailure) {
        guard !store.isLoadingSearch else { return }
        Task {
            if failure.surprise {
                await store.runSearch(prompt: "", mode: .lucky)
            } else {
                // A photo request is asked again with the cues it had, also after another moment was opened meanwhile.
                let outcome = await store.runSearch(prompt: failure.prompt, scene: failure.scene ?? photo.cues)
                if case .delivered = outcome { photo.reset() }
            }
        }
    }

    /// The words are still in the field: the failure leaves and the caret goes there.
    private func edit(_ failure: SearchFailure) {
        if store.draft.text.isEmpty, !failure.surprise, failure.prompt != PhraseText.photoPrompt {
            store.draft.text = failure.prompt
        }
        store.dismissSearchFailure(conversationID: failure.conversationID)
        composing = true
    }

    /// Back from Settings with Apple Music allowed: the request that was waiting goes out by itself.
    private func resumeAfterPermission() {
        guard let failure, failure.kind == .musicNotAuthorised, MusicAuthorization.currentStatus == .authorized else { return }
        Task {
            await player.refreshAppleMusicStatus()
            retry(failure)
        }
    }

    private func requestChanged(from old: String?, to new: String?, proxy: ScrollViewProxy) {
        if let request = pending, new != nil {
            let last = store.conversations.first { $0.id == request.conversationID }?.searches.last?.id
            baseline = (request.conversationID, last)
            unseen = nil
            waitedNearBottom = nearBottom
            guard request.conversationID == store.activeConversationID else { return }
            // Whoever sends is moved to the phrase; it sits 28pt below the toolbar.
            Task {
                try? await Task.sleep(for: .milliseconds(50))
                withAnimation(.echoes) { proxy.scrollTo(Anchor.pending, anchor: .top) }
            }
        } else if old != nil, let baseline {
            self.baseline = nil
            guard baseline.conversationID == store.activeConversationID else { return }
            if let last = store.activeConversation?.searches.last, last.id != baseline.last {
                signals.arrived = last.id
                // Reduce Motion: the liquid fades where it stands and the songs cross-fade in.
                shape.finish(into: TurnView.leadsWithCover(last) && !reduceMotion ? last.id : nil)
                if scenePhase == .active { arrivals += 1 }
                AccessibilityNotification.Announcement(String(localized: "\(Song.grouped(last.songs).count) songs found")).post()
                // The first turn of a moment arrives under the phrase the person is already looking at.
                if waitedNearBottom || baseline.last == nil {
                    reveal(last.id, with: proxy)
                } else {
                    // Reading further up: nobody is moved.
                    unseen = last.id
                }
            } else {
                shape.finish(into: nil)
                if store.searchFailures[baseline.conversationID] != nil { failures += 1 }
            }
        }
    }

    private func reveal(_ id: String?, with proxy: ScrollViewProxy) {
        guard let id else { return }
        unseen = nil
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            withAnimation(.echoes) { proxy.scrollTo(id, anchor: .top) }
        }
    }
}

/// A phrase that is being answered: it stays where it was written and its trail pulses. Under it one
/// friendly line keeps the wait company, where the reply will be, and the rest of the page is left to the liquid.
private struct PendingTurn: View {
    let request: SearchRequestState
    let first: Bool
    let hadPhoto: Bool
    /// The same two columns as a turn: words in the leading one, the liquid where the songs will be.
    let wide: Bool
    let width: CGFloat
    /// The page margin: the liquid's space runs past the column into it, since it has no edge of its own.
    let margin: CGFloat
    /// The height of the page left under the top of this turn.
    let fill: CGFloat

    @Environment(ShapeHandoff.self) private var shape
    @State private var form: FormState
    @State private var field = CGRect.zero
    /// Height of the phrase with its trail, and of the tallest line said so far.
    @State private var head: CGFloat = 0
    @State private var said: CGFloat = 0

    init(request: SearchRequestState, first: Bool, hadPhoto: Bool, wide: Bool, width: CGFloat, margin: CGFloat, fill: CGFloat) {
        self.request = request
        self.first = first
        self.hadPhoto = hadPhoto
        self.wide = wide
        self.width = width
        self.margin = margin
        self.fill = fill
        _form = State(initialValue: FormState(request))
    }

    /// Kept free at the top for the line, in one column. It only grows, so the liquid never jumps.
    private var clear: CGFloat { wide ? 0 : said + Space.block }

    var body: some View {
        // One layout for both shapes of the page, so the liquid keeps its place when the window changes width.
        let layout = wide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: Space.turnGap))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        return layout {
            VStack(alignment: .leading, spacing: 0) {
                words
                if wide { line }
            }
            .frame(width: wide ? max(0, (width - Space.turnGap) * 0.38) : nil, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { head = $0 }

            // The liquid itself is drawn by the page, behind everything; this is the room it is given.
            Color.clear
                .frame(height: max(Self.least, wide ? fill : fill - head))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(ShapeHandoff.space)) } action: { field = $0 }
                .padding(.leading, wide ? -Space.turnGap / 2 : -margin)
                .padding(.trailing, -margin)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .topLeading) {
                    if !wide { line }
                }
        }
        .onChange(of: request.id) { _, _ in form = FormState(request) }
        .onChange(of: request.stage) { _, stage in form.follow(stage, at: request.stageSince) }
        .onChange(of: request.atmosphere) { _, atmosphere in form.become(atmosphere, at: .now) }
        .onChange(of: ShapeHandoff.Waiting(state: form, field: field, clear: clear), initial: true) { _, new in
            if new.field != .zero { shape.waiting = new }
        }
    }

    /// The liquid's room is never shorter than this: with a long phrase or large text the page scrolls instead.
    private static let least: CGFloat = 260

    private var words: some View {
        let phrase = PhraseText.shown(prompt: request.prompt, surprise: request.surprise, hadPhoto: hadPhoto)
        return EchoPhrase(text: phrase, role: .phrase(phrase, first: first), trail: .working)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityLabel(Text("Your request: \(phrase)"))
    }

    /// Where the friend's reply will stand.
    private var line: some View {
        WorkingLine(request: request)
            .padding(.top, Space.block)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { said = max(said, $0) }
    }
}

/// A phrase that brought nothing: it stays, and the reason takes the place of the songs.
private struct FailedTurn: View {
    let failure: SearchFailure
    let first: Bool
    let onEdit: () -> Void
    let onRetry: () -> Void
    let onNewMoment: () -> Void

    var body: some View {
        let phrase = PhraseText.shown(prompt: failure.prompt, surprise: failure.surprise, hadPhoto: failure.hadPhoto)
        VStack(alignment: .leading, spacing: Space.block) {
            EchoPhrase(text: phrase, role: .phrase(phrase, first: first))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel(Text("Your request: \(phrase)"))
            TurnProblem(failure: failure, onEdit: onEdit, onRetry: onRetry, onNewMoment: onNewMoment)
        }
    }
}

private extension View {
    /// The dock belongs to the bottom safe area; on visionOS it is a bottom ornament.
    @ViewBuilder func dock(@ViewBuilder _ dock: () -> some View) -> some View {
#if os(visionOS)
        ornament(attachmentAnchor: .scene(.bottom), contentAlignment: .top) { dock().frame(width: 640) }
#else
        bottomBar(dock)
#endif
    }
}
