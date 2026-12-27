import Foundation

/// What the liquid of a wait is like, chosen from what is already understood of the request. It is never
/// named or explained anywhere: it is only seen.
struct WaitingAtmosphere: Equatable, Sendable {
    enum Character: String, CaseIterable, Sendable {
        /// Quiet, nocturnal, close: slow veils.
        case smoke
        /// Drive, release, dance, anger: it rises and the warm heart takes it over.
        case ember
        /// Melancholy, rain, windows, longing: cool and falling.
        case rain
        /// Sea, travel, open air: long currents that run sideways.
        case tide
        /// Rhythm, precision, machines, pattern: fine grains standing in the figures of a ringing surface.
        case dust
        /// Wonder, space, the night sky, vastness: a slow spiral of stars.
        case galaxy
    }

    var character: Character
    /// Each from 0 to 1: how much of the warm heart there is, how fast it moves, how much of it there is,
    /// and how restless it is.
    var warmth: Double
    var speed: Double
    var density: Double
    var turbulence: Double

    /// What the engine read in the request, in its own fixed values, with the words it kept for mood and themes.
    struct Reading: Equatable, Sendable {
        /// "low", "medium" or "high"; anything else counts as unknown.
        var energy = ""
        /// 1 (wide, shared) to 5 (close); 0 is unknown.
        var intimacy = 0
        var catharsis = ""
        var tension = ""
        /// Mood and themes, in whatever language the engine wrote them.
        var words: [String] = []
    }

    /// The same request always gets the same one. `cues` are the photo's, when there is one; `hour` is the
    /// hour of the day and only settles what the rest leaves even. Nil when nothing is known yet: the wait
    /// keeps its first, neutral form.
    static func choose(kind: WaitKind, reading: Reading?, cues: [String] = [], hour: Int, seed: UInt64) -> WaitingAtmosphere? {
        if kind == .surprise {
            // Nothing was asked, so nothing can be read: the request itself picks, and it stays even.
            let all = Character.allCases
            return WaitingAtmosphere(character: all[Int(seed % UInt64(all.count))], warmth: 0.5, speed: 0.5, density: 0.5, turbulence: 0.5)
        }
        guard reading != nil || !cues.isEmpty || kind == .exact else { return nil }
        let reading = reading ?? Reading()
        let energy = level(reading.energy), catharsis = level(reading.catharsis), tension = level(reading.tension)
        let tokens = Set((reading.words + cues).flatMap(Self.tokens))
        func said(_ stems: [String]) -> Double { stems.contains { stem in tokens.contains { matches($0, stem) } } ? 1 : 0 }
        func seen(_ names: [String]) -> Double { Double(names.filter { name in cues.contains { $0.lowercased() == name } }.count) }

        var score: [Character: Double] = [.smoke: 1, .ember: 0, .rain: 0, .tide: 0, .dust: 0, .galaxy: 0]
        score[.smoke]! += (reading.intimacy >= 4 ? 1 : 0) + (energy == 0 && tension != 1 ? 0.8 : 0) + 1.6 * said(Self.smoke)
            + 0.8 * min(2, seen(["night", "city", "street", "indoor", "cafe", "dim light"]))
        score[.ember]! += (energy == 1 ? 2 : 0) + (catharsis == 1 ? 1.2 : 0) + (tension == 1 && energy != 0 ? 0.8 : 0) + 2.8 * said(Self.ember)
            + 0.9 * min(2, seen(["concert", "stage", "lights", "crowd", "stadium", "sunset", "warm colours"]))
        score[.rain]! += (energy == 0 && catharsis == 1 ? 1 : 0) + (energy == 0 && tension == 1 ? 0.8 : 0) + 2.8 * said(Self.rain)
            + 1.4 * min(2, seen(["rain", "window", "cloud", "snow"])) + (seen(["cool colours"]) > 0 && seen(["dim light"]) > 0 ? 0.6 : 0)
        score[.tide]! += (energy == 0.5 && (1...2).contains(reading.intimacy) ? 1.2 : 0) + 2.8 * said(Self.tide)
            + 1.2 * min(2, seen(["beach", "sea", "ocean", "lake", "water", "river", "coast", "horizon", "boat", "sky", "road", "waterfall"]))
        // An exact request has no mood to read: the grains suit it, a figure being found. Otherwise they are
        // for what is built on a pulse or a pattern.
        score[.dust]! += (kind == .exact ? 1.4 : 0) + 2.8 * said(Self.dust)
            + 1.2 * min(2, seen(["vinyl", "turntable", "synthesizer", "headphones", "speaker", "club", "neon"]))
        score[.galaxy]! += 3.2 * said(Self.galaxy) + 1.4 * min(2, seen(["stars", "starry sky", "night sky", "moon", "milky way", "aurora", "space"]))
        // The hour only tips a balance: the night leans to smoke, the evening to the ember, the morning to the tide.
        switch ((hour % 24) + 24) % 24 {
        case 22..., ..<5: score[.smoke]! += 0.2
        case 17..<22: score[.ember]! += 0.2
        case 5..<11: score[.tide]! += 0.2
        default: break
        }
        // In the order of the cases, so equal scores always fall the same way.
        let character = Character.allCases.max { score[$0]! < score[$1]! }!
        let lean = Double(seed % 1000) / 1000 - 0.5
        func unit(_ value: Double) -> Double { min(1, max(0, value)) }
        return WaitingAtmosphere(
            character: character,
            warmth: unit(0.25 + 0.4 * (energy ?? 0.5) + 0.25 * (catharsis ?? 0.5) + (seen(["warm colours"]) > 0 ? 0.2 : 0) - (seen(["cool colours"]) > 0 ? 0.2 : 0)),
            speed: unit(0.2 + 0.65 * (energy ?? 0.5) + 0.1 * lean),
            density: unit(reading.intimacy == 0 ? 0.5 : 0.2 + 0.15 * Double(reading.intimacy)),
            turbulence: unit(0.25 + 0.5 * (tension ?? 0.5) + 0.15 * (energy ?? 0.5)))
    }

    private static func level(_ value: String) -> Double? {
        switch value.lowercased() {
        case "low": 0
        case "medium": 0.5
        case "high": 1
        default: nil
        }
    }

    /// Lower case, without accents, split at anything that is not a letter.
    private static func tokens(_ text: String) -> [String] {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
            .components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }

    /// A stem matches the start of a word; one ending in `$` must be the whole word.
    private static func matches(_ token: String, _ stem: String) -> Bool {
        stem.hasSuffix("$") ? token == stem.dropLast() : token.hasPrefix(stem)
    }

    // Words of the six languages the app speaks (English, Italian, Spanish, French, German, Portuguese),
    // without accents. They only matter where the engine has no fixed value: what a request is about.
    private static let smoke = ["night", "nott", "noche", "nuit", "nacht", "noite", "quiet", "calm", "tranquil", "still$", "ruhig", "smok", "fumo$",
                                "humo$", "fumee", "rauch", "fog", "nebbia", "niebla", "brume", "nebel", "nevoa", "dream", "sogn", "suen", "reve$",
                                "traum", "sonh", "alone", "solo$", "sola$", "seul", "allein", "sozinh", "intim"]
    private static let ember = ["fire", "fuoco", "fuego", "feu$", "feuer", "fogo", "flam", "fiamm", "llama", "chama$", "danc", "ballar", "bailar",
                                "dans", "tanz", "party", "festa", "fiesta", "fete$", "feier", "anger", "angry", "rabbia", "rabia", "colere", "wut$",
                                "raiva", "rage", "furi", "run$", "running", "corsa", "correr", "workout", "allen", "energ", "adrenal", "power", "euphor", "eufor"]
    private static let rain = ["rain", "piogg", "piov", "lluvi", "llov", "pluie", "pleut", "regen", "chuva", "chov", "tear", "lacrim", "lagrim",
                               "larme", "tranen", "melanchol", "malincon", "melancol", "nostalg", "sad$", "sadness", "trist", "traurig", "window",
                               "finestr", "ventana", "fenetre", "fenster", "janela", "longing", "mancanza", "sehnsucht", "saudade", "heartbr",
                               "grief", "lutto", "duelo", "deuil", "trauer", "luto$"]
    private static let dust = ["rhythm", "ritm", "rythm", "rhythmus", "beat$", "beats$", "groove", "electro", "elettron", "eletron", "elektro", "techno",
                               "synth", "sintet", "puls", "minimal", "precis", "prazis", "geometr", "pattern", "hypno", "ipno", "hipno",
                               "repetit", "ripetit", "machine", "macchin", "maquin", "maschin", "robot", "math", "matem", "code$", "coding",
                               "focus", "concentr", "konzentr", "study", "studi", "estudi", "etud", "lern", "resonan", "risonan"]
    private static let galaxy = ["star$", "stars$", "starry", "starlight", "stardust", "stella$", "stelle$", "stellar", "stellat", "estrell", "etoil", "stern", "estrel", "galax", "galass", "cosm", "kosm", "space", "spazi",
                                 "espaci", "espac", "weltraum", "weltall", "universe", "univers", "planet", "pianet", "moon", "luna$", "lune$",
                                 "mond$", "lua$", "wonder", "meravigl", "maravill", "merveill", "staun", "infinit", "unendlich", "vast",
                                 "immens", "orbit", "astro", "nebul", "firmament", "ethereal", "etere", "celest", "himmlisch"]
    private static let tide = ["sea$", "seaside", "mare$", "mar$", "mer$", "meer", "ocean", "wave", "onda$", "onde$", "ola$", "olas$", "vague", "welle",
                               "wind", "vento", "viento", "vent$", "travel", "viagg", "viaj", "voyage", "reise", "viagem", "road", "strada",
                               "carretera", "route", "strasse", "estrada", "summer", "estate$", "verano", "ete$", "sommer", "verao", "beach",
                               "spiaggia", "playa", "plage", "strand", "praia", "freedom", "libert", "freiheit", "liberdade", "sky$", "cielo",
                               "ciel$", "himmel", "ceu$", "horizon", "orizzont"]
}
