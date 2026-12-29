//
//  EchoesModels.swift
//  Echoes Music
//

import Foundation
import SwiftUI

/// What the detail column shows. The moment page is the default; the rest sits behind it in the Collection.
enum AppSection: String, CaseIterable, Hashable {
    case moment
    case kept
    case recent
    case catalogue
}

enum EchoesTheme: String, CaseIterable, Codable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum DescriptionLanguage: String, CaseIterable, Codable, Identifiable {
    case auto
    case it
    case en
    case es
    case fr
    case de
    case pt

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: "Automatic"
        case .it: "Italiano"
        case .en: "English"
        case .es: "Español"
        case .fr: "Français"
        case .de: "Deutsch"
        case .pt: "Português"
        }
    }
}

enum MusicSearchMode: String, Codable {
    case search
    case lucky
    case memoryCompact = "memory_compact"
}

enum SongProvider: String, Codable {
    case appleMusic = "apple_music"
    case mock

    /// A provider this version does not know (songs saved by much earlier versions) must not make
    /// the moment that holds it undecodable.
    init(from decoder: Decoder) throws {
        self = SongProvider(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .mock
    }
}

struct UserSettingsRecord: Codable, Hashable {
    var id: String
    var allowAnonymizedImprovementData: Bool
    var descriptionLanguage: String?
    var syncFavoritesEchoesPlaylist: Bool
    var theme: String?
    var uiLanguage: String?
    /// "Use my Apple Music listening history". Missing means on.
    var useAppleMusicHistory: Bool? = nil
    /// When the person last changed a setting on any device. The newest record wins in a merge.
    var updatedAt: Date? = nil

    enum CodingKeys: String, CodingKey {
        case id
        case allowAnonymizedImprovementData = "allow_anonymized_improvement_data"
        case descriptionLanguage = "description_language"
        case syncFavoritesEchoesPlaylist = "sync_favorites_echoes_playlist"
        case theme
        case uiLanguage = "ui_language"
        case useAppleMusicHistory = "use_apple_music_history"
        case updatedAt = "local_updated_at"
    }

    static let fallback = UserSettingsRecord(
        id: "local-settings",
        allowAnonymizedImprovementData: true,
        descriptionLanguage: DescriptionLanguage.auto.rawValue,
        syncFavoritesEchoesPlaylist: false,
        theme: EchoesTheme.system.rawValue,
        uiLanguage: Locale.current.language.languageCode?.identifier
    )

    var themePreference: EchoesTheme {
        EchoesTheme(rawValue: theme ?? EchoesTheme.system.rawValue) ?? .system
    }

    var descriptionPreference: DescriptionLanguage {
        DescriptionLanguage(rawValue: descriptionLanguage ?? DescriptionLanguage.auto.rawValue) ?? .auto
    }
}

struct EmotionalProfile: Codable, Hashable {
    let themes: [String]
    let mood: String
    let energy: String
    let intimacy: String
    let catharsis: String
    let emotionalTension: String

    enum CodingKeys: String, CodingKey {
        case themes
        case mood
        case energy
        case intimacy
        case catharsis
        case emotionalTension = "emotionalTension"
    }
}

struct StandardAxes: Codable, Hashable {
    let moodLabel: String
    let energy: String
    let intimacy: Int
    let catharsis: String
    let emotionalTension: String
    let dominantThemes: [String]

    static let empty = StandardAxes(
        moodLabel: "",
        energy: "medium",
        intimacy: 3,
        catharsis: "medium",
        emotionalTension: "medium",
        dominantThemes: []
    )
}

struct ConversationMemory: Codable, Hashable {
    /// Rolling written summary of the chat. Bounded, see `ChatMemoryLimits`.
    var threadSummary: String
    var standardAxes: StandardAxes
    // Added later: all optional so chats saved earlier still decode.
    /// Every recording already proposed in this chat, with the listener's verdict.
    var proposed: [ProposedTrack]? = nil
    /// Refinements still in force ("slower", "in Italian").
    var constraints: [String]? = nil
    /// The last standalone requests, oldest first.
    var recentRequests: [String]? = nil
    var turns: Int? = nil
    /// Turns covered by the model-written summary.
    var summarizedTurns: Int? = nil
    /// The person asked in this moment for music they do not know yet; it holds until they say otherwise.
    var novelty: NoveltyWish? = nil
}

struct UserTasteProfile: Codable, Hashable {
    // Recomputed for each request. Never send listening events to the catalog.
    func personalised(favorites: [Song], history: [ListenEntry], now: Date = Date()) -> UserTasteProfile {
        let saved = favorites.prefix(30)
        let recent = history.prefix(40).map(\.song)
        let learned = memory ?? UserMemory()
        guard !saved.isEmpty || !recent.isEmpty || !learned.entries.isEmpty else { return self }
        var genres: [String: Int] = [:]
        var artists: [String: Int] = [:]
        for (tracks, weight) in [(Array(saved), 3), (recent, 1)] {
            for track in tracks {
                artists[track.artist, default: 0] += weight
                for tag in track.emotionalTags.prefix(2) where !tag.isEmpty {
                    genres[tag, default: 0] += weight
                }
            }
        }
        // What landed or not across all chats, the library and listening: a bounded nudge.
        for item in learned.ranked(.genre, now: now) + learned.ranked(.genre, positive: false, now: now) {
            genres[item.name, default: 0] += Int((item.weight * 2).rounded())
        }
        for name in artists.keys {
            let value = learned.weight(.artist, name, now: now)
            if value != 0 { artists[name, default: 0] += Int((value * 2).rounded()) }
        }
        func top(_ weights: [String: Int]) -> [String] {
            weights.keys.filter { weights[$0, default: 0] > 0 }.sorted {
                weights[$0] == weights[$1] ? $0 < $1 : weights[$0, default: 0] > weights[$1, default: 0]
            }.prefix(4).map { String($0.prefix(60)) }
        }
        var context = self
        let preferred = top(genres)
        context.genreAffinityTags = preferred + genreAffinityTags.filter { !preferred.contains($0) }.prefix(4)
        let names = top(artists)
        var parts: [String] = []
        let digest = learned.promptSummary(now: now)
        if !digest.isEmpty { parts.append(digest) }
        if !names.isEmpty { parts.append("Recent and saved artists: " + names.joined(separator: ", ")) }
        context.globalSummary = parts.joined(separator: " ")
        return context
    }

    var globalSummary: String
    var userStandardAxes: StandardAxes
    var genreAffinityTags: [String]
    var preferredLanguages: [String]
    /// Shared memory of all chats, the Apple Music library and listening. Optional for older data.
    var memory: UserMemory? = nil
    /// When the fields above `memory` last changed. The memory merges entry by entry on its own.
    var updatedAt: Date? = nil

    static let empty = UserTasteProfile(
        globalSummary: "",
        userStandardAxes: .empty,
        genreAffinityTags: [],
        preferredLanguages: []
    )
}

struct UserTasteProfileUpdate: Codable {
    let globalSummary: String?
    let userStandardAxes: StandardAxes?
    let genreAffinityTags: [String]?
    let preferredLanguages: [String]?
}

struct Song: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let releaseYear: Int?
    let artwork: String
    let emotionalTags: [String]
    let explanation: String
    var alternateVersions: [Song]? = nil
    let relevanceScore: Int
    let provider: SongProvider?
    let appleMusicID: String?
    let previewURL: String?
    var catalogURL: String? = nil

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case artist
        case album
        case releaseYear = "releaseYear"
        case artwork
        case emotionalTags
        case explanation
        case alternateVersions, relevanceScore
        case provider
        case appleMusicID = "appleMusicId"
        case previewURL = "previewUrl"
        case catalogURL
    }

    var artworkURL: URL? { URL(string: artwork) }
    var previewURLValue: URL? { previewURL.flatMap(URL.init(string:)) }

    var providerLabel: String {
        switch provider {
        case .appleMusic: "Apple Music"
        case .mock, .none: "Echoes"
        }
    }

    var deepLinkURL: URL? {
        if let catalogURL, let url = URL(string: catalogURL), url.host == "music.apple.com" { return url }
        if let appleMusicID {
            let term = "\(title) \(artist)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? appleMusicID
            return URL(string: "https://music.apple.com/search?term=\(term)")
        }

        return nil
    }
}

struct SearchRecord: Codable, Identifiable, Hashable {
    // Added later: optional so saved chats still decode.
    /// The listener's verdict per song id. A missing id means no answer.
    var feedback: [String: SongVerdict]? = nil
    /// When each answer was given or cleared, per song id, so two devices merge answer by answer.
    var feedbackDates: [String: Date]? = nil
    /// What playing each song showed, per song id: heard through or skipped early. A weak signal.
    var listening: [String: ListeningSignal]? = nil
    /// Who chose the order of `songs`.
    var ordering: ResultOrdering? = nil
    /// Similarity estimated from style and metadata, without audio or lyric analysis.
    var styleEstimate: Bool? = nil
    /// Lyrics were actually read to verify language or subject.
    var lyricsChecked: Bool? = nil
    /// Qualifying recordings left out because they were already proposed in this chat.
    var withheldCount: Int? = nil
    /// The list is shorter than usual because of those exclusions.
    var limitedByExclusion: Bool? = nil
    var surprise: Bool? = nil
    var listeningMode: ListeningMode? = nil
    var reference: String? = nil
    var hadPhoto: Bool? = nil
    var usedIntelligence: Bool? = nil
    /// Stored by earlier versions, when a way of starting could be chosen. No longer written or read;
    /// kept so that saved moments decode and sync unchanged.
    var opener: ListeningMode? = nil
    /// The edition picked for a row, by the row's song id. The row shows and plays that one.
    var chosenVersions: [String: String]? = nil
    /// When each edition was picked or put back, per row, so two devices merge row by row.
    var chosenVersionDates: [String: Date]? = nil
    let id: String
    let prompt: String
    let timestamp: Date
    let emotionalProfile: EmotionalProfile
    let songs: [Song]
    let adjacentInterpretations: [String]
    let narrativeReply: String
}

struct ConversationThread: Codable, Identifiable, Hashable {
    let id: String
    var title: String
    var updatedAt: Date
    var searches: [SearchRecord]
    var conversationMemory: ConversationMemory?
    /// When the person renamed the chat. Kept apart from `updatedAt`, which orders chats by activity.
    var titleUpdatedAt: Date? = nil

    static func blank(id: String = UUID().uuidString) -> ConversationThread {
        ConversationThread(
            id: id,
            title: "New conversation",
            updatedAt: Date(),
            searches: [],
            conversationMemory: nil
        )
    }
}

struct ListenEntry: Codable, Identifiable, Hashable {
    let id: String
    let listenedAt: Date
    let conversationID: String
    let searchID: String
    let prompt: String
    let song: Song
}

extension Song {
    // Only strip edition metadata at the end. "Live Forever" is a title.
    static func workTitle(_ title: String) -> String {
        let marker = #"(?i)(?:\s*[(\[]|\s+[-–—]\s+)(?:[^()\[\]]*?\b(?:live|remaster(?:ed)?|remix|demo|acoustic|unplugged|instrumental|radio edit|extended mix|club mix|stereo|mono|alternate take|in concerto|dal vivo|rimasterizzat[ao]|version|versione|edit|mix|bonus track)\b[^()\[\]]*)[)\]]?\s*$"#
        var base = title
        while let range = base.range(of: marker, options: .regularExpression), range.lowerBound != base.startIndex {
            base.removeSubrange(range)
        }
        return base.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: #"['’]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Input is already ranked. Keep catalog order and the best recording per work.
    static func grouped(_ songs: [Song]) -> [Song] {
        var seen = Set<String>()
        var positions = [String: Int]()
        var rows = [Song]()
        for song in songs where seen.insert(song.id).inserted {
            let key = song.artist.lowercased() + "|" + workTitle(song.title)
            if let index = positions[key] {
                if rows[index].alternateVersions == nil { rows[index].alternateVersions = [] }
                rows[index].alternateVersions?.append(song)
            } else {
                positions[key] = rows.count
                rows.append(song)
            }
        }
        return rows
    }
}
