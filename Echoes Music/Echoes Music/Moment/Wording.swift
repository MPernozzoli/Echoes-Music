import Foundation
import FoundationModels

// Words shown for values that are stored or sent to the model in English. The stored values never change.

/// The phrase as the page shows it. What was sent to the model is stored untouched.
enum PhraseText {
    /// Sent when a photo goes without words. Model-facing: not shown.
    static let photoPrompt = NativeDiscoveryEngine.photoStandIn

    static func shown(prompt: String, surprise: Bool, hadPhoto: Bool) -> String {
        if surprise { return String(localized: "Surprise me") }
        if hadPhoto, prompt == photoPrompt || prompt.isEmpty { return String(localized: "Music for this photo") }
        return prompt
    }

    static func shown(_ record: SearchRecord) -> String {
        shown(prompt: record.prompt, surprise: record.surprise == true, hadPhoto: record.hadPhoto == true)
    }

    /// What "Start from this song" and the catalogue write on a new page: plain words, as anyone would say them.
    static func similar(to title: String, by artist: String) -> String {
        artist.isEmpty ? String(localized: "Something similar to \(title)") : String(localized: "Something similar to \(title) by \(artist)")
    }

    static func album(_ title: String, by artist: String) -> String {
        artist.isEmpty ? String(localized: "The album \(title)") : String(localized: "The album \(title) by \(artist)")
    }
}

/// Why Apple Intelligence cannot help right now. The app still answers, following the words as they are.
enum IntelligenceStatus: Equatable {
    case available
    case notEnabled
    case preparing
    case unsupported

    static var current: IntelligenceStatus {
#if DEBUG
        if SampleScene.isActive {
            switch SampleScene.argument("--ui-ai") {
            case "off": return .notEnabled
            case "preparing": return .preparing
            case "unsupported": return .unsupported
            default: return .available
            }
        }
#endif
        switch SystemLanguageModel.default.availability {
        case .available: return .available
        case .unavailable(.appleIntelligenceNotEnabled): return .notEnabled
        case .unavailable(.modelNotReady): return .preparing
        case .unavailable: return .unsupported
        }
    }

    var line: LocalizedStringResource? {
        switch self {
        case .available: nil
        case .notEnabled: "Apple Intelligence is off, so for now I can only follow your words roughly."
        case .preparing: "Apple Intelligence is still getting ready. Until then I can only follow your words roughly."
        case .unsupported: "This device doesn’t have Apple Intelligence, so I can only follow your words roughly."
        }
    }

    /// Where to turn it on.
    static var path: LocalizedStringResource {
#if os(macOS)
        "System Settings › Apple Intelligence & Siri"
#else
        "Settings › Apple Intelligence & Siri"
#endif
    }
}

/// Dates as the page writes them.
enum MomentDate {
    /// "21:40" today, "Yesterday, 21:40", otherwise the day and the time.
    static func stamp(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDate(date, inSameDayAs: now) { return time }
        if calendar.isDateInYesterday(date) { return String(localized: "Yesterday, \(time)") }
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        let day = date.formatted(sameYear ? .dateTime.day().month(.wide) : .dateTime.day().month(.wide).year())
        return "\(day), \(time)"
    }
}

extension DiscoveryFailure {
    /// The inline sentence for a request that brought nothing.
    var message: LocalizedStringResource {
        switch self {
        case .noResults: "I couldn’t find anything that fits these words. Try leaving out a detail."
        case .nothingNew: "I’ve run out of songs this close. Change a word and I’ll look somewhere else."
        case .offline: "You’re offline, and I need a connection to reach Apple Music."
        case .catalogUnavailable: "Apple Music isn’t responding right now."
        case .modelFailed: "I didn’t quite get this one. Try saying it another way."
        case .lyricsNeedIntelligence: "To go by what the songs say, I need Apple Intelligence."
        case .musicNotAuthorised: "Echoes finds and plays songs on Apple Music. It needs your permission to do so."
        }
    }
}
