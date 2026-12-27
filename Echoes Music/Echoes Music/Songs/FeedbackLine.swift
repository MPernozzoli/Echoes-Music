import SwiftUI

/// The line under a song row: the question after 20 seconds of play, or the answer already given.
struct FeedbackLine: View {
    enum Content: Equatable { case question, fits }

    let content: Content
    let onAnswer: (SongVerdict?) -> Void

    var body: some View {
        switch content {
        case .question:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.row) { question; answers }
                VStack(alignment: .leading, spacing: 0) { question.padding(.top, Space.tight); answers }
            }
            .accessibilityElement(children: .contain)
        case .fits:
            Button {
                onAnswer(nil)
            } label: {
                Label("This is it", systemImage: "checkmark")
                    .font(.action)
                    .foregroundStyle(.glow)
                    .frame(minHeight: Space.target)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Removes your answer")
        }
    }

    private var question: some View {
        Text("Is this what you were looking for?")
            .font(.subheadline)
            .foregroundStyle(.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var answers: some View {
        HStack(spacing: 0) {
            answer("Yes", .fits)
            Text(verbatim: "·").font(.action).foregroundStyle(.ink3).accessibilityHidden(true)
            answer("No", .doesNotFit)
        }
    }

    private func answer(_ title: LocalizedStringKey, _ verdict: SongVerdict) -> some View {
        Button {
            onAnswer(verdict)
        } label: {
            Text(title)
                .font(.action)
                .foregroundStyle(.ink)
                .frame(minWidth: Space.target, minHeight: Space.target)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Shown once, after the first answer given in a moment.
struct FeedbackNote: View {
    var body: some View {
        Text("It will count from your next request in this moment.")
            .font(.fact)
            .foregroundStyle(.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, Space.tight)
    }
}
