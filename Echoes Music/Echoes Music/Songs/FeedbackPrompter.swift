import Foundation
import Observation

/// When to ask "Is this what you were looking for?". One question at most, under the song that is
/// playing, after 20 seconds of it. It is part of every moment for everyone; there is no setting.
struct QuestionRule {
    struct Target: Hashable {
        let conversationID: String
        let searchID: String
        /// The row's song, also when another edition of it is playing.
        let songID: String
    }

    static let delay: TimeInterval = 20
    /// After this many questions ignored in a row, the moment is not asked again. The menu remains.
    static let patience = 2

    private(set) var current: Target?
    private var asked: [String: Set<String>] = [:]
    private var ignored: [String: Int] = [:]
    private var silenced: Set<String> = []

    /// Call with what is playing now. `answered`: the row already has an answer.
    mutating func playing(_ target: Target?, seconds: TimeInterval, answered: Bool) {
        if let open = current, open != target {
            // The song changed with the question still open: it was ignored, and is not asked again.
            current = nil
            ignored[open.conversationID, default: 0] += 1
            if ignored[open.conversationID, default: 0] >= Self.patience { silenced.insert(open.conversationID) }
        }
        guard let target else { return }
        if answered {
            if current == target { current = nil }
            return
        }
        guard current == nil, seconds >= Self.delay, !silenced.contains(target.conversationID),
              !asked[target.conversationID, default: []].contains(target.songID) else { return }
        asked[target.conversationID, default: []].insert(target.songID)
        current = target
    }

    /// An answer, from the question or from the menu, ends the run of ignored questions.
    mutating func answered(_ target: Target) {
        ignored[target.conversationID] = 0
        if current == target { current = nil }
    }
}

@MainActor @Observable
final class FeedbackPrompter {
    @ObservationIgnored private var rule = QuestionRule()
    /// The row that shows the question now. Changes only when the question opens or leaves.
    private(set) var current: QuestionRule.Target?
    /// The row whose first answer in its moment shows "It will count from your next request".
    private(set) var firstAnswer: QuestionRule.Target?

    func playing(_ target: QuestionRule.Target?, seconds: TimeInterval, answered: Bool) {
        rule.playing(target, seconds: seconds, answered: answered)
        if current != rule.current { current = rule.current }
    }

    func answered(_ target: QuestionRule.Target, firstInMoment: Bool) {
        rule.answered(target)
        if current != rule.current { current = rule.current }
        if firstInMoment { firstAnswer = target }
    }

    /// The note is shown once: a new request, or leaving the moment, takes it away.
    func clearNote() {
        if firstAnswer != nil { firstAnswer = nil }
    }
}

/// Small signals between the shell and the moment page.
@MainActor @Observable
final class PageSignals {
    /// Grows when the field should take the focus (New moment, an example, a refinement).
    var focus = 0
    /// The turn that has just arrived: its songs animate in and its trail makes one last pass.
    var arrived: String?
    /// The turn to scroll to: the expanded player and the kept songs lead back to where a song came from.
    var reveal: String?
    /// Settings are open (a sheet; the Mac has its own Settings window).
    var showsSettings = false
    /// The expanded player is open.
    var showsPlayer = false
    /// It is a sheet (compact width) rather than an inspector beside the page.
    /// The whole window is compact: the Collection is a page of its own. (A sidebar column always
    /// reports a compact size class, so the columns cannot tell by themselves.)
    var isCompact = false
    var playerIsSheet = false
    /// The player stands beside the page, so the strip would say the same thing twice.
    var playerBeside: Bool { showsPlayer && !playerIsSheet }
    /// Grows when the page should come forward in compact width, where the Collection is a page of its own.
    var leaveCollection = 0
    /// Grows when the Collection's search field should take the focus (⌘F).
    var searchMoments = 0
    /// The places where text is being typed now. Space and the arrow shortcuts belong to them meanwhile.
    private(set) var typing: Set<String> = []

    var isTyping: Bool { !typing.isEmpty }

    func setTyping(_ place: String, _ active: Bool) {
        if active { typing.insert(place) } else { typing.remove(place) }
    }
}
