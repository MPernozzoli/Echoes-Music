import SwiftUI

/// What is said while a phrase is being answered: one line that keeps the wait company, in the
/// voice of a friend at work, over the liquid that takes shape (`TakingShape`). No spinner, no skeleton, no
/// percentage, no clock, no name of a step. The line changes every few seconds; where the engine
/// really is only chooses what the friend may truthfully say, and it never claims more than is known.
struct WorkingLine: View {
    let request: SearchRequestState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var line: WaitingScript.Line?
    @State private var visible = false

    var body: some View {
        // One line at a time: the old one leaves before the new one arrives, so two never overlap.
        Text(line.map(Self.text) ?? " ")
            .opacity(visible ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : 5)
            .font(.reading)
        .foregroundStyle(.ink)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: request.id) { await speak() }
    }

    /// One line every three seconds for as long as the request runs.
    private func speak() async {
        var script = WaitingScript(seed: request.id)
        var first = true
        while !Task.isCancelled {
            let next = script.next(kind: request.kind, stage: request.stage.flatMap { WaitStage(rawValue: $0.rawValue) },
                                   elapsed: Date().timeIntervalSince(request.startedAt))
            if !first {
                withAnimation(.easeIn(duration: 0.18)) { visible = false }
                guard (try? await Task.sleep(for: .seconds(0.2))) != nil else { return }
            }
            // The text and the room it takes change while nothing is visible.
            withAnimation(.echoes) { line = next }
            withAnimation(.easeOut(duration: 0.35)) { visible = true }
            if first {
                // VoiceOver hears the first line, not every rotation.
                AccessibilityNotification.Announcement(Self.text(next)).post()
                first = false
            }
            guard (try? await Task.sleep(for: .seconds(WaitingLines.rotation))) != nil else { return }
        }
    }

    /// The line in the reader's language. The keys are the English lines of `WaitingLines`.
    static func text(_ line: WaitingScript.Line) -> String {
        String(localized: String.LocalizationValue(line.key))
    }
}
