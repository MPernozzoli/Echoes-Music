import Foundation

// Deterministic checks of the lines shown while a request runs.
@main struct WaitingChecks {
    static func main() {
        let all = WaitingLines.all
        precondition(Set(all).count == all.count, "a line appears in two sets")
        for line in all {
            precondition(!line.contains("!"), "no exclamation marks: \(line)")
            precondition(line.unicodeScalars.allSatisfy { !$0.properties.isEmojiPresentation }, "no emoji: \(line)")
            precondition(!line.lowercased().contains("listen"), "the app never claims to listen: \(line)")
            // A friend at work: nothing is quoted back and no step, index or filter is named.
            precondition(!line.contains("%"), "nothing that was understood is quoted back: \(line)")
            for word in ["keyword", "catalog", "interpret", "candidate", "index", "filter", "metadata", "stage", "model", "Apple Intelligence"] {
                precondition(!line.lowercased().contains(word.lowercased()), "machinery in a waiting line: \(line)")
            }
        }
        // Only the lyrics stage speaks of reading lyrics.
        let lyricLines = Set(WaitingLines.staged(.checkingLyrics))
        for line in all where !lyricLines.contains(line) {
            precondition(!line.lowercased().contains("reading the lyrics") && !line.contains("actually say"), line)
        }
        for kind in WaitKind.allCases { precondition(WaitingLines.opening(kind).count >= 4) }

        precondition(WaitingScript.tier(0) == 0 && WaitingScript.tier(5.9) == 0 && WaitingScript.tier(6) == 1)
        precondition(WaitingScript.tier(12) == 2 && WaitingScript.tier(19.9) == 2 && WaitingScript.tier(20) == 3)

        func run(_ seed: String, kind: WaitKind, stage: WaitStage?, seconds: Int) -> [WaitingScript.Line] {
            var script = WaitingScript(seed: seed)
            return stride(from: 0, to: seconds, by: Int(WaitingLines.rotation)).map {
                script.next(kind: kind, stage: stage, elapsed: Double($0))
            }
        }

        for kind in WaitKind.allCases {
            let lines = run("a", kind: kind, stage: .searchingCatalog, seconds: 45)
            // The same seed tells the same story; another seed opens differently somewhere.
            precondition(lines == run("a", kind: kind, stage: .searchingCatalog, seconds: 45))
            // 45 seconds never repeat a line.
            precondition(Set(lines.map(\.key)).count == lines.count, "repeat for \(kind)")
            // The first two come from the kind's own set.
            precondition(lines.prefix(2).allSatisfy { WaitingLines.opening(kind).contains($0.key) })
            // From 20 seconds on, the tough-one set leads.
            precondition(WaitingLines.toughOne.contains(lines[7].key))
            precondition(WaitingLines.takingLonger.contains(lines[4].key))
        }
        let openings = Set((0..<40).map { run("seed-\($0)", kind: .mood, stage: nil, seconds: 3)[0].key })
        precondition(openings.count == 4, "every opening line is reachable")

        // Stage lines appear only when that stage is real.
        let plain = run("b", kind: .mood, stage: nil, seconds: 120)
        precondition(plain.allSatisfy { line in WaitStage.allCases.allSatisfy { !WaitingLines.staged($0).contains(line.key) } })
        let catalogue = run("b", kind: .lyrics, stage: .searchingCatalog, seconds: 120)
        precondition(catalogue.allSatisfy { !lyricLines.contains($0.key) })
        let lyrics = run("b", kind: .lyrics, stage: .checkingLyrics, seconds: 30)
        precondition(lyrics.contains { lyricLines.contains($0.key) })

        // A very long wait keeps talking and never says the same line twice in a row.
        let long = run("d", kind: .exact, stage: .selecting, seconds: 600)
        precondition(zip(long, long.dropFirst()).allSatisfy { $0.key != $1.key })
        print("PASS — waiting lines: sets, tiers, no repeats, stable seed, only true stages, nothing quoted back, no machinery words")

        // What the liquid of the wait is like: chosen from what is already known, the same every time.
        typealias Reading = WaitingAtmosphere.Reading
        func air(_ kind: WaitKind = .mood, _ reading: Reading?, cues: [String] = [], hour: Int = 14, seed: UInt64 = 7) -> WaitingAtmosphere? {
            WaitingAtmosphere.choose(kind: kind, reading: reading, cues: cues, hour: hour, seed: seed)
        }
        // Nothing known yet: the wait keeps its first form. An exact lookup has no mood to read: it gets the grains at once.
        precondition(air(.mood, nil) == nil && air(.keyword, nil) == nil)
        precondition(air(.exact, nil)?.character == .dust && air(.exact, Reading())?.character == .dust)
        precondition(air(.exact, Reading(energy: "low", words: ["rain"]))?.character == .rain, "what was read still counts for more")
        // A surprise has nothing to read: the request picks, always the same way, and every character is reachable.
        precondition(air(.surprise, nil, seed: 3) == air(.surprise, nil, seed: 3))
        precondition(Set((0..<12).compactMap { air(.surprise, nil, seed: UInt64($0))?.character }).count == WaitingAtmosphere.Character.allCases.count)
        // The engine's own values decide when the words say nothing.
        precondition(air(.mood, Reading(energy: "high", intimacy: 2, catharsis: "high", tension: "medium"))?.character == .ember)
        precondition(air(.mood, Reading(energy: "low", intimacy: 5, catharsis: "low", tension: "low"))?.character == .smoke)
        precondition(air(.mood, Reading(energy: "low", intimacy: 3, catharsis: "high", tension: "high"))?.character == .rain)
        precondition(air(.mood, Reading(energy: "medium", intimacy: 2, catharsis: "low", tension: "low"))?.character == .tide)
        precondition(air(.mood, Reading())?.character == .smoke, "an empty reading is the quiet one")
        // What it is about, in each of the six languages.
        for word in ["rainy afternoon", "pioggia sui vetri", "lluvia", "sous la pluie", "Regen am Fenster", "chuva", "malinconia", "saudade"] {
            precondition(air(.mood, Reading(energy: "low", intimacy: 3, words: [word]))?.character == .rain, word)
        }
        for word in ["by the sea", "in riva al mare", "olas del mar", "au bord de la mer", "Reise ans Meer", "viagem de verão", "open road"] {
            precondition(air(.mood, Reading(energy: "medium", intimacy: 3, words: [word]))?.character == .tide, word)
        }
        for word in ["dancing all night", "ballare", "fiesta", "colère", "Wut", "raiva", "fuoco"] {
            precondition(air(.mood, Reading(energy: "medium", intimacy: 3, words: [word]))?.character == .ember, word)
        }
        for word in ["quiet night", "notte fonda", "noche tranquila", "nuit calme", "allein in der Nacht", "sozinho à noite"] {
            precondition(air(.mood, Reading(energy: "medium", intimacy: 3, words: [word]))?.character == .smoke, word)
        }
        for word in ["hypnotic techno", "ritmo elettronico", "ritmo preciso", "rythme électronique", "elektronischer Rhythmus", "batida eletrônica",
                     "deep focus", "geometria", "resonance"] {
            precondition(air(.mood, Reading(energy: "medium", intimacy: 3, words: [word]))?.character == .dust, word)
        }
        for word in ["under the stars", "cielo stellato", "estrellas", "les étoiles", "Sternenhimmel", "estrelas", "outer space", "galassia",
                     "sense of wonder", "infinito", "moonlight"] {
            precondition(air(.mood, Reading(energy: "medium", intimacy: 3, words: [word]))?.character == .galaxy, word)
        }
        // A stem is the start of a word, never the middle: "march" is not the sea, "glad" is not sad, a start is not a star.
        precondition(air(.mood, Reading(energy: "low", intimacy: 4, words: ["march", "amare", "gladness", "starting over", "restart"]))?.character == .smoke)
        precondition(air(.photo, nil, cues: ["night sky", "stars", "dim light"])?.character == .galaxy)
        precondition(air(.photo, nil, cues: ["turntable", "vinyl", "indoor"])?.character == .dust)
        // A photo says it before any word is read, and the reading can still change it.
        precondition(air(.photo, nil, cues: ["sea", "horizon", "bright light", "cool colours"])?.character == .tide)
        precondition(air(.photo, nil, cues: ["rain", "window", "dim light", "cool colours"])?.character == .rain)
        precondition(air(.photo, nil, cues: ["concert", "stage", "lights", "warm colours"])?.character == .ember)
        precondition(air(.photo, nil, cues: ["night", "city", "dim light", "neutral colours"])?.character == .smoke)
        precondition(air(.photo, Reading(energy: "high", catharsis: "high", words: ["party"]), cues: ["night", "city"])?.character == .ember)
        // The hour only settles what is even: it never overturns what was read.
        let even = Reading(energy: "medium", intimacy: 3)
        precondition(air(.mood, even, hour: 23)?.character == .smoke)
        precondition(air(.mood, Reading(energy: "high", catharsis: "high"), hour: 3)?.character == .ember)
        precondition(air(.mood, Reading(energy: "low", words: ["rain"]), hour: 19)?.character == .rain)
        // The same request, the same answer; every number stays in its range and follows the reading.
        let calm = air(.mood, Reading(energy: "low", intimacy: 5, catharsis: "low", tension: "low"))!
        let wild = air(.mood, Reading(energy: "high", intimacy: 1, catharsis: "high", tension: "high"))!
        precondition(calm == air(.mood, Reading(energy: "low", intimacy: 5, catharsis: "low", tension: "low")))
        precondition(calm.speed < wild.speed && calm.warmth < wild.warmth && calm.turbulence < wild.turbulence && calm.density > wild.density)
        for one in [calm, wild] {
            for value in [one.warmth, one.speed, one.density, one.turbulence] { precondition((0...1).contains(value)) }
        }
        print("PASS — waiting atmosphere: nothing known keeps the first form, fixed values and words in six languages choose among six, exact lookups, photo cues, the hour only tips, stable, in range")
    }
}
