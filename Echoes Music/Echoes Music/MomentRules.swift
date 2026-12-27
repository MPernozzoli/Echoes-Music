import Foundation
import Observation

/// When the app opens a fresh page instead of the last moment.
enum MomentRule {
    /// How long a moment, or words not sent yet, stay current.
    static let staysCurrent: TimeInterval = 30 * 60

    static func isCurrent(_ date: Date?, now: Date) -> Bool {
        guard let date else { return false }
        return now.timeIntervalSince(date) <= staysCurrent
    }

    /// The last request, play or answer in a chat. Opening it or renaming it is not activity.
    static func lastActivity(in thread: ConversationThread, listens: [ListenEntry], failure: Date? = nil) -> Date {
        let answers = thread.searches.flatMap { ($0.feedbackDates ?? [:]).values }
        let plays = listens.filter { $0.conversationID == thread.id }.map(\.listenedAt)
        return ([thread.updatedAt] + answers + plays + [failure].compactMap { $0 }).max() ?? thread.updatedAt
    }

    /// `playing`: music from this chat is playing now. `busy`: a request is running in it.
    static func opensFresh(lastActivity: Date, draftEditedAt: Date?, playing: Bool, busy: Bool, now: Date) -> Bool {
        if playing || busy || isCurrent(draftEditedAt, now: now) { return false }
        return !isCurrent(lastActivity, now: now)
    }
}

enum MomentTitle {
    static let limit = 60

    static func make(prompt: String, surprise: Bool, date: Date, italian: Bool) -> String {
        if surprise {
            let day = date.formatted(Date.FormatStyle(locale: Locale(identifier: italian ? "it_IT" : "en_GB")).day().month(.wide))
            return italian ? "Sorpresa del \(day)" : "Surprise, \(day)"
        }
        let flat = prompt.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard flat.count > limit else { return flat }
        let cut = flat.prefix(limit - 1)
        let words = cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut
        return words + "…"
    }
}

/// Drafts saved when a way of starting could still be chosen carry a `preference` key: it is ignored.
struct SavedDraft: Codable, Hashable {
    var text: String
    var editedAt: Date

    static func current(_ drafts: [String: SavedDraft], now: Date) -> [String: SavedDraft] {
        drafts.filter { !$0.value.text.isEmpty && MomentRule.isCurrent($0.value.editedAt, now: now) }
    }
}

/// The unsent words of the open moment. Bind to it with `@Bindable`: typing redraws only
/// the views that read it. The store swaps its contents when another moment opens.
@MainActor @Observable
final class MomentDraft {
    var text = "" {
        didSet {
            guard text != oldValue else { return }
            editedAt = text.isEmpty ? nil : Date()
            onEdit?()
        }
    }
    private(set) var editedAt: Date?
    @ObservationIgnored var onEdit: (() -> Void)?

    var saved: SavedDraft? { editedAt.map { SavedDraft(text: text, editedAt: $0) } }

    func load(_ draft: SavedDraft?) {
        text = draft?.text ?? ""
        editedAt = draft?.editedAt
    }
}
