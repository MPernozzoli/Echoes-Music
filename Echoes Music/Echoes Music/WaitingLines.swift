import Foundation

/// What kind of request is being answered, as far as it is really known: first from the words,
/// then from what the engine understood.
enum WaitKind: String, CaseIterable, Sendable {
    case mood, photo, similar, melody, voice, genre, lyrics, exact, surprise, refine, keyword
}

/// The real stage of the engine, as the waiting lines need it.
enum WaitStage: String, CaseIterable, Sendable {
    case interpreting, searchingCatalog, checkingLyrics, selecting
}

/// The lines that keep a wait company, said by a friend at work. Each is the English source text
/// and the key of the String Catalog; Italian lives there. A line never says more than the app
/// knows: only the `checkingLyrics` set speaks of reading lyrics, and none claims to listen to
/// anything. None names a step, an index or a filter, and none repeats back what was understood.
enum WaitingLines {
    static let rotation: TimeInterval = 3
    /// After these many seconds the tone changes: still at it, taking longer, a tough one.
    static let tiers: [TimeInterval] = [6, 12, 20]

    static func opening(_ kind: WaitKind) -> [String] {
        switch kind {
        case .mood: [
            "Looking for the song that fits this moment.",
            "Turning your words over.",
            "Following the feeling, not the genre.",
            "Some moments already have a song. I’m looking for yours."
        ]
        case .photo: [
            "Starting from what the photo shows.",
            "Working out what this picture would sound like.",
            "Light, place, colours. Now the music.",
            "Looking for a soundtrack for this shot."
        ]
        case .similar: [
            "Looking for its close relatives.",
            "Starting from that song and widening the circle.",
            "Close, but not the same thing.",
            "Seeing who shares its world."
        ]
        case .melody: [
            "Looking for songs that move like that one.",
            "Looking for the same kind of tune.",
            "Same pace, other songs.",
            "Something you could hum just as easily."
        ]
        case .voice: [
            "Looking for a voice of that kind.",
            "Same grain, other singers.",
            "Going through who sings like that.",
            "A voice like that is not easy to match. Trying."
        ]
        case .genre: [
            "Staying in that territory.",
            "Same scene, other names.",
            "Going through the neighbours of that genre.",
            "Looking for what sits on the same shelf."
        ]
        case .lyrics: [
            "Looking for songs that talk about this.",
            "The theme first, the sound after.",
            "Someone has already put this in a song. Finding them.",
            "Looking for words that resemble yours."
        ]
        case .exact: [
            "I think I know the one. Getting it.",
            "Checking I have the right one.",
            "Title, artist, version. Sorting them out.",
            "This should be quick."
        ]
        case .surprise: [
            "Picking something you didn’t ask for.",
            "Looking a little off your usual path.",
            "No hints this time. I like that.",
            "Choosing a direction."
        ]
        case .refine: [
            "Keeping the moment, changing the angle.",
            "Adjusting from what was already here.",
            "Same thread, next step.",
            "Taking your correction on board."
        ]
        case .keyword: [
            "Going by your words, just as they are.",
            "Taking your words one by one.",
            "Keeping it simple this time: your words and what I can find.",
            "Looking for whatever answers to these words."
        ]
        }
    }

    /// Lines that play on the stage the engine is really in.
    static func staged(_ stage: WaitStage?) -> [String] {
        switch stage {
        case .searchingCatalog: [
            "Looking around on Apple Music.",
            "A lot of songs in there. Narrowing down.",
            "Pulling a few out for a closer look."
        ]
        case .checkingLyrics: [
            "Reading the lyrics, to be sure.",
            "Checking what the songs actually say.",
            "A good title can lie. Checking the words."
        ]
        case .selecting: [
            "Putting the closest ones first.",
            "Almost there. Choosing.",
            "Leaving out the ones that only half fit."
        ]
        case .interpreting, nil: []
        }
    }

    static let stillAtIt = [
        "Still on it.",
        "Not settling for the first thing that comes up.",
        "A moment more.",
        "This one deserves some care."
    ]

    static let takingLonger = [
        "It’s taking a little longer. Still working.",
        "Good things, slowly.",
        "Nothing is stuck. I’m just being thorough.",
        "Still looking. You can stop me below if you’d rather not wait."
    ]

    static let toughOne = [
        "This is a tough one.",
        "A real challenge. I’m not giving up.",
        "Longer than usual, I know. Still working.",
        "Still here, still searching.",
        "Worth the wait, I hope."
    ]

    /// Every line, for the catalog and the checks.
    static var all: [String] {
        WaitKind.allCases.flatMap(opening) + WaitStage.allCases.flatMap { staged($0) }
            + stillAtIt + takingLonger + toughOne
    }
}

/// Chooses the next line of one wait. A value with no clock of its own: the same seed and the
/// same calls give the same lines, and no line comes twice until every fitting one has been said.
struct WaitingScript {
    struct Line: Equatable {
        /// The catalog key.
        let key: String
    }

    private var state: UInt64
    private var said: Set<String> = []
    private var last: String?

    init(seed: String) {
        // FNV-1a: stable between launches, unlike `hashValue`.
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in seed.utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
        state = hash
    }

    private mutating func random(_ count: Int) -> Int {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int((z ^ (z >> 31)) % UInt64(count))
    }

    /// 0 at the start, then 1, 2 and 3 as the wait passes 6, 12 and 20 seconds.
    static func tier(_ elapsed: TimeInterval) -> Int {
        WaitingLines.tiers.filter { elapsed >= $0 }.count
    }

    mutating func next(kind: WaitKind, stage: WaitStage?, elapsed: TimeInterval) -> Line {
        let tier = Self.tier(elapsed)
        // What is specific and true right now comes first; the general lines of the tier follow.
        let specific = WaitingLines.staged(stage)
        let pools: [[String]] = switch tier {
        case 0: [WaitingLines.opening(kind)]
        case 1: [specific, WaitingLines.stillAtIt, WaitingLines.opening(kind)]
        case 2: [WaitingLines.takingLonger, specific, WaitingLines.stillAtIt]
        default: [WaitingLines.toughOne, WaitingLines.takingLonger, specific]
        }
        // In the second tier a specific line and a general one alternate, so it never sounds like a list.
        let ordered = tier == 1 && said.count % 2 == 1 ? [pools[1], pools[0], pools[2]] : pools
        for pool in ordered {
            let fresh = pool.filter { !said.contains($0) }
            if !fresh.isEmpty { return say(fresh[random(fresh.count)]) }
        }
        // A very long wait has used everything: the tier's own lines come round again, never twice in a row.
        let again = pools[0].filter { $0 != last }
        return say(again[random(again.count)])
    }

    private mutating func say(_ key: String) -> Line {
        said.insert(key)
        last = key
        return Line(key: key)
    }
}
