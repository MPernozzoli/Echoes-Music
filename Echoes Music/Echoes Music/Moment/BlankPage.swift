import SwiftUI

/// The blank page: Home, and the empty moment. The field is the page.
struct BlankPage: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(PageSignals.self) private var signals

    @Bindable var draft: MomentDraft
    @Bindable var photo: PhotoAttachment
    var composing: FocusState<Bool>.Binding
    let onSend: () -> Void

    /// Nothing was ever written here: the placeholder carries a still trail until the first keystroke.
    private var firstRun: Bool { store.conversations.isEmpty && !FirstRun.hasWritten }
    private var empty: Bool { draft.text.isEmpty }
    private var role: DisplayRole { .phrase(draft.text, first: true) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if photo.isAttached || photo.status == .failed {
                VStack(alignment: .leading, spacing: Space.tight) {
                    PhotoPreview(photo: photo) { photo.remove() }
                    PhotoStatusLine(photo: photo)
                }
                .padding(.bottom, Space.block)
            }

            ZStack(alignment: .topLeading) {
                if empty {
                    EchoPhrase(text: String(localized: placeholder), role: .phraseXL,
                               trail: firstRun && !photo.isAttached ? .full : .none,
                               color: .ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
                TextField("Request", text: $draft.text, prompt: Text(verbatim: ""), axis: .vertical)
                    .textFieldStyle(.plain)
                    .displayField(empty ? .phraseXL : role)
                    .foregroundStyle(.ink)
                    .tint(.glow)
                    .focused(composing)
                    .onKeyPress(.return, phases: .down) { press in
                        guard !press.modifiers.contains(.shift), !press.modifiers.contains(.option) else { return .ignored }
                        onSend()
                        return .handled
                    }
                    .accessibilityLabel(Text(placeholder))
            }

            if empty {
                suggestions
                    .padding(.top, Space.turnGap)
                    .transition(.opacity)
            }
        }
        .animation(.echoes, value: empty)
    }

    private var placeholder: LocalizedStringResource {
        photo.isAttached ? "What music fits? (optional)" : "What kind of moment is it?"
    }

    // MARK: Under the field

    @ViewBuilder private var suggestions: some View {
        let status = IntelligenceStatus.current
        VStack(alignment: .leading, spacing: 0) {
            if status != .available {
                IntelligenceNotice(status: status).padding(.bottom, Space.section)
            }
            if store.conversations.isEmpty {
                Text("For example").font(.fact).foregroundStyle(.ink3).padding(.bottom, Space.hair)
                ForEach(Self.examples.indices, id: \.self) { index in
                    Button {
                        draft.text = String(localized: Self.examples[index])
                        signals.focus += 1
                    } label: {
                        Text(Self.examples[index])
                            .font(.reading)
                            .foregroundStyle(.ink2)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 11)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Writes it in the field")
                }
            } else {
                Text("Pick up again").font(.fact).foregroundStyle(.ink3).padding(.bottom, Space.tight)
                VStack(alignment: .leading, spacing: Space.block) {
                    ForEach(store.conversations.prefix(2)) { moment in
                        Button {
                            store.selectConversation(moment.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(moment.title)
                                    .display(.momentTitle)
                                    .foregroundStyle(.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text(MomentDate.stamp(moment.updatedAt))
                                    .font(.fact).monospacedDigit().foregroundStyle(.ink3)
                            }
                            .frame(maxWidth: .infinity, minHeight: Space.target, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    static let examples: [LocalizedStringResource] = [
        "A summer evening I still remember, warm and a little bitter",
        "Something like Dreams by Fleetwood Mac, but slower",
        "The album Kind of Blue by Miles Davis"
    ]
}

/// Whether anything was ever sent from this device. Until then the first-run page is shown.
enum FirstRun {
    private static let key = "echoes.first-run.written"

    static var hasWritten: Bool {
#if DEBUG
        if SampleScene.isActive { return false }
#endif
        return UserDefaults.standard.bool(forKey: key)
    }

    static func noteWritten() { UserDefaults.standard.set(true, forKey: key) }
}
