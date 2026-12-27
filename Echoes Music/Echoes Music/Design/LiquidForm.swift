import CoreGraphics
import Foundation

/// One mass of the liquid: where its middle is, how far it reaches and how much of it there is.
struct LiquidMass {
    var x, y, radius, weight: Double
}

/// What the liquid is doing.
enum LiquidMoment {
    /// The wait: it gathers and keeps moving.
    case forming
    /// The songs are here: it pours into the first cover. 0 to 1.
    case resolving(Double)
    /// Nothing to become: it thins and goes. 0 to 1.
    case dissolving(Double)
}

/// What the liquid is like, as numbers that can be anywhere between two kinds: going from one to another is
/// every number travelling, so it is never a cut.
struct LiquidCharacter: Equatable {
    /// How the smoke inside it is stretched, across and down: 1 and 1 is even, a small second number makes long falls.
    var grainX = 1.0, grainY = 1.0
    /// Where the smoke is carried, in its own lengths a second: to the right, and down.
    var carryX = 0.021, carryY = -0.027
    /// How fast the currents turn, and how far they push the contour.
    var pace = 1.0, turbulence = 1.0
    /// How much fine thread there is in the smoke, and how much it falls in streaks.
    var strand = 0.32, streak = 0.0
    /// How fast the streaks fall, in lengths of the space a second.
    var fall = 0.0
    /// How much of the body the warm heart takes, and how strong the heart itself is.
    var warm = 0.0, heart = 1.0
    /// How much of it there is.
    var body = 1.0
    /// Which way the stream of masses lies (radians, 0 across), how much that varies, and how far it reaches across and down.
    var heading = Double.pi / 2, sway = 1.5
    var reachX = 1.0, reachY = 1.0
    /// How much of it is fine grains standing in the liquid, and how much it turns as a spiral about its middle.
    var grains = 0.0, spiral = 0.0

    /// Before anything is understood: thin, pale, even.
    static let neutral = LiquidCharacter(strand: 0.22, heart: 0.45, body: 0.9)

    init(grainX: Double = 1, grainY: Double = 1, carryX: Double = 0.021, carryY: Double = -0.027, pace: Double = 1,
         turbulence: Double = 1, strand: Double = 0.32, streak: Double = 0, fall: Double = 0, warm: Double = 0,
         heart: Double = 1, body: Double = 1, heading: Double = .pi / 2, sway: Double = 1.5, reachX: Double = 1, reachY: Double = 1,
         grains: Double = 0, spiral: Double = 0) {
        self.grainX = grainX; self.grainY = grainY; self.carryX = carryX; self.carryY = carryY
        self.pace = pace; self.turbulence = turbulence; self.strand = strand; self.streak = streak; self.fall = fall
        self.warm = warm; self.heart = heart; self.body = body
        self.heading = heading; self.sway = sway; self.reachX = reachX; self.reachY = reachY
        self.grains = grains; self.spiral = spiral
    }

    /// The character of an atmosphere, bent by how warm, fast, dense and restless the request is.
    init(_ atmosphere: WaitingAtmosphere?) {
        guard let atmosphere else { self = .neutral; return }
        let warmth = atmosphere.warmth, speed = 0.7 + 0.6 * atmosphere.speed
        switch atmosphere.character {
        case .smoke:
            self.init(pace: 0.9 * speed, strand: 0.36, heart: 0.75 + 0.6 * warmth)
        case .ember:
            self.init(grainX: 1.5, grainY: 0.5, carryX: 0.02, carryY: -0.42 * speed, pace: 1.7 * speed, turbulence: 1.15,
                      strand: 0.5, warm: 0.45 + 0.3 * warmth, heart: 1.5, heading: .pi / 2, sway: 0.5, reachX: 0.8, reachY: 1.05)
        case .rain:
            self.init(grainX: 2.6, grainY: 0.2, carryX: 0.01, carryY: 0.3 * speed, pace: 0.7 * speed, turbulence: 0.5,
                      strand: 0.12, streak: 1, fall: 0.5 * speed, heart: 0.25 + 0.35 * warmth, heading: .pi / 2, sway: 0.4,
                      reachX: 1.12, reachY: 1.08)
        case .tide:
            self.init(grainX: 0.4, grainY: 1.9, carryX: 0.16 * speed, carryY: 0.01, pace: 1.15 * speed, turbulence: 1.1,
                      strand: 0.62, warm: 0.08 * warmth, heart: 0.5 + 0.5 * warmth, heading: 0, sway: 0.5, reachX: 1.12, reachY: 0.7)
        case .dust:
            // Grains standing along the still lines of a ringing surface, in a thin mist of the liquid.
            self.init(pace: 0.8 * speed, turbulence: 0.8, strand: 0.2, heart: 0.5 + 0.5 * warmth, sway: 1.0,
                      reachX: 1.2, reachY: 1.1, grains: 1)
        case .galaxy:
            // A slow spiral: a warm middle, lanes of dust, fine stars at every depth.
            self.init(carryX: 0.006, carryY: -0.006, pace: 0.55 * speed, turbulence: 0.7, strand: 0.3, heart: 1.0 + 0.5 * warmth,
                      sway: 0.6, grains: 1, spiral: 1)
        }
        body = 0.9 + 0.25 * atmosphere.density
        turbulence *= 0.85 + 0.3 * atmosphere.turbulence
    }

    static func mix(_ a: LiquidCharacter, _ b: LiquidCharacter, _ k: Double) -> LiquidCharacter {
        func m(_ path: KeyPath<LiquidCharacter, Double>) -> Double { a[keyPath: path] + (b[keyPath: path] - a[keyPath: path]) * k }
        return LiquidCharacter(grainX: m(\.grainX), grainY: m(\.grainY), carryX: m(\.carryX), carryY: m(\.carryY), pace: m(\.pace),
                               turbulence: m(\.turbulence), strand: m(\.strand), streak: m(\.streak), fall: m(\.fall), warm: m(\.warm),
                               heart: m(\.heart), body: m(\.body), heading: m(\.heading), sway: m(\.sway), reachX: m(\.reachX), reachY: m(\.reachY),
                               grains: m(\.grains), spiral: m(\.spiral))
    }
}

/// The liquid at one instant, in the points of the space it lives in. It is only numbers: the shader
/// and the drawing that stands in for it read the same ones.
struct LiquidScene {
    /// The most masses a scene holds.
    static let most = 12

    var size: CGSize
    /// Height at the top kept free for the words that stand there.
    var clear: Double
    /// The size of the space as one length; everything scales with it, so a large space is not sparse.
    var unit: Double
    var masses: [LiquidMass]
    /// The warm heart: one or two smaller masses inside the body.
    var embers: [LiquidMass]
    /// Half the width of the edge, in level. It is wide: the liquid feathers into the page over a long way, and
    /// only tightens as it fills the cover.
    var softness: Double
    /// How much of it shows.
    var gain: Double
    /// How far the currents carry the contour, in points, and how much of the smoke inside it shows.
    var warp: Double
    var detail: Double
    /// What it is like at this instant, and how far its motions have come: the currents' own time, where the
    /// smoke has been carried, and how far the streaks have fallen. They are sums over the wait, so a change of
    /// character changes how fast they grow and never where they are.
    var character = LiquidCharacter.neutral
    var phase = 0.0
    var carried: (x: Double, y: Double) = (0, 0)
    var fallen = 0.0
    /// 0 keeps clear of the bounds and of the words; 1 lets the liquid go where the cover is.
    var release: Double
    /// A current that runs through it when the engine moves on: a ring from a point, widening.
    var pulse: (x: Double, y: Double, radius: Double, strength: Double)
    /// The cover's shape as it fills: middle, half side, corner, how much of it is there, and how far its edge reaches.
    var mould: (x: Double, y: Double, half: Double, corner: Double, weight: Double, reach: Double)
    /// Where in the currents this request lives.
    var drift: (x: Double, y: Double)
    /// The grains: how many, the surface they stand on (middle and half extents), the spiral they turn in
    /// (its tilt and reach), the two figures they are between, and what moves them: how far towards the
    /// second figure, how shaken, how far into the pour, and the clock. `wake` is the same a moment before,
    /// so a grain that moves fast can leave a short trail.
    var motes = 0
    var plate: (x: Double, y: Double, halfWidth: Double, halfHeight: Double) = (0, 0, 1, 1)
    var tilt = 0.0, reach = 1.0
    var figure: (n1: Double, m1: Double, n2: Double, m2: Double) = (1, 2, 1, 2)
    var stir: (blend: Double, shake: Double, pour: Double, time: Double) = (1, 0, 0, 0)
    var wake: (blend: Double, shake: Double, pour: Double, time: Double) = (1, 0, 0, 0)
    var letGo = 0.0
}

/// Liquid that gathers while the songs are looked for: a wisp at first, then merging masses that keep
/// travelling, a warm heart inside them, and at the end one pour into the shape of the first cover.
enum LiquidForm {
    static func hash(_ index: Int, _ seed: UInt64, _ salt: UInt64) -> Double {
        var x = UInt64(truncatingIfNeeded: index) &* 0x9E3779B97F4A7C15 ^ seed ^ (salt &* 0xBF58476D1CE4E5B9)
        x ^= x >> 30; x = x &* 0xBF58476D1CE4E5B9
        x ^= x >> 27; x = x &* 0x94D049BB133111EB
        x ^= x >> 31
        return Double(x >> 11) / Double(1 << 53)
    }

    static func smooth(_ x: Double) -> Double {
        let c = min(1, max(0, x))
        return c * c * (3 - 2 * c)
    }

    /// How long a change of character takes, in seconds.
    static let becoming = 1.8

    private static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

    /// The numbers of the figure the grains settle in at each arrangement: finer as the work goes on.
    private static func numbers(_ figure: Int) -> (n: Double, m: Double) {
        switch figure {
        case 0: (2, 3)
        case 1: (3, 4)
        case 2: (3, 5)
        default: (4, 5)
        }
    }
    /// How far back the trail of a moving grain looks, in seconds.
    static let trail = 0.03

    /// Where mass `index` rests in arrangement `figure`, in a square of side two: the masses lie along a
    /// meandering stream that crosses the space, not in a heap, so what they make is long and has bays.
    private static func home(_ index: Int, of count: Int, figure: Int, seed: UInt64, time: Double,
                             heading: Double, sway: Double) -> (x: Double, y: Double) {
        let salt = UInt64(figure) &* 31
        let along = (Double(index) + 0.5) / Double(count) * 2 - 1
        let p1 = hash(figure, seed, 41) * 2 * .pi, p2 = hash(figure, seed, 44) * 2 * .pi
        // The stream sways as a whole, slowly.
        let across = 0.50 * sin(along * 2.3 + p1 + time * 0.045) + 0.22 * sin(along * 4.9 + p2 - time * 0.031)
            + (hash(index, seed, 42 &+ salt) - 0.5) * 0.5
        let x = along * 0.98 + (hash(index, seed, 43 &+ salt) - 0.5) * 0.16
        let turn = (hash(figure, seed, 45) - 0.5) * sway + heading
        return (x * cos(turn) - across * sin(turn), x * sin(turn) + across * cos(turn))
    }

    /// The liquid `elapsed` seconds into the wait. `figures` are the arrangements it has had, oldest first, each
    /// with how long ago it began moving to it: it is always on its way from where it was, so a change that
    /// comes before the last one has settled moves nothing at once. `target` is the cover's frame in the same
    /// space and `radius` its corner. `character` is what it was like, what it is becoming, and for how long it
    /// has been becoming it. `still` is one composed instant with nothing moving (Reduce Motion).
    static func scene(seed: UInt64, elapsed: Double, figures: [(figure: Int, since: Double)],
                      character: (from: LiquidCharacter, to: LiquidCharacter, since: Double) = (.neutral, .neutral, 100),
                      moment: LiquidMoment, size: CGSize, clear: Double, target: CGRect?, radius: Double,
                      still: Bool) -> LiquidScene {
        let width = Double(size.width), height = Double(size.height)
        let room = max(1, height - clear)
        let unit = max(120, (width * room).squareRoot())
        let t = still ? 14 : max(0, elapsed)
        let figures = still || figures.isEmpty ? [(figure: 1, since: 100.0)] : figures
        // The current that runs through it belongs to the last change that came after a quiet while.
        var pulsed = figures[figures.count - 1]
        for index in figures.indices.dropFirst() where figures[index - 1].since - figures[index].since >= 2 { pulsed = figures[index] }
        let since = still || figures.count == 1 ? 100 : max(0, pulsed.since)
        var resolve = 0.0, dissolve = 0.0
        switch moment {
        case .forming: break
        case .resolving(let p): resolve = target == nil ? 0 : min(1, max(0, p))
        case .dissolving(let p): dissolve = min(1, max(0, p))
        }

        // What it is like now. The change takes this long, and the motions are summed through it.
        let turning = still ? 100 : max(0, character.since)
        let now = LiquidCharacter.mix(character.from, character.to, smooth(turning / becoming))
        func summed(_ path: KeyPath<LiquidCharacter, Double>) -> Double {
            let x = min(1, turning / becoming)
            let gone = turning <= becoming ? becoming * (x * x * x - x * x * x * x / 2) : turning - becoming / 2
            return character.from[keyPath: path] * t + (character.to[keyPath: path] - character.from[keyPath: path]) * min(gone, t)
        }

        // The middle of the space left under the words, and how far the liquid may reach from it.
        let cx = width / 2, cy = clear + room * 0.52
        let ex = width * 0.31 * min(1.3, now.reachX), ey = room * 0.35 * min(1.1, now.reachY)
        // How many there are depends on the width alone, so a line that wraps above it changes nothing.
        let count = min(LiquidScene.most, max(8, Int(6 + width / 100)))
        let let_go = smooth(dissolve)

        let tilt = (hash(0, seed, 71) - 0.5) * 1.4, reach = min(width * 0.44, room * 0.44)
        var masses: [LiquidMass] = []
        for index in 0..<count {
            var (hx, hy) = home(index, of: count, figure: figures[0].figure, seed: seed, time: t, heading: now.heading, sway: now.sway)
            for next in figures.dropFirst() {
                let to = home(index, of: count, figure: next.figure, seed: seed, time: t, heading: now.heading, sway: now.sway)
                let settle = smooth(next.since / 2.4)
                hx = mix(hx, to.x, settle)
                hy = mix(hy, to.y, settle)
            }
            // Each one wanders on its own periods, none a multiple of another: nothing comes round again.
            let p1 = hash(index, seed, 1) * 2 * .pi, p2 = hash(index, seed, 2) * 2 * .pi
            let w1 = 2 * .pi / (17 + 24 * hash(index, seed, 3)), w2 = 2 * .pi / (19 + 22 * hash(index, seed, 4))
            let w3 = 2 * .pi / (7.3 + 6 * hash(index, seed, 5))
            hx += 0.17 * sin(w1 * t + p1) + 0.07 * sin(w3 * t + p2)
            hy += 0.17 * cos(w2 * t + p2) + 0.07 * cos(w3 * 0.83 * t + p1)
            // No middle strays far enough for the body to meet the bounds.
            let stray = max(1, hypot(hx, hy) / 1.05)
            hx /= stray
            hy /= stray
            // The first second there is one small wisp in the middle of the stream; the rest of it comes over ten.
            let order = abs(Double(index) - Double(count - 1) / 2) / (Double(count) / 2)
            let born = 9.5 * pow(order, 1.25) - 0.9
            let here = still ? 1 : smooth((t - born) / (born < 0 ? 2.6 : 4))
            let grown = still ? 1 : 0.45 + 0.55 * smooth((t - born) / 7)
            let breath = 1 + 0.06 * sin(2 * .pi * t / (9 + 8 * hash(index, seed, 6)) + p1)
            // As a spiral they lie in a tilted disc about the middle, and the disc turns slowly.
            let turn = Double(index) * 2.39996 + tilt + t * 0.02, far = 0.80 * ((Double(index) + 0.5) / Double(count)).squareRoot()
            let sx = far * cos(turn), sy = 0.62 * far * sin(turn)
            let px = mix(cx + hx * ex, cx + (sx * cos(tilt) - sy * sin(tilt)) * reach, now.spiral)
            let py = mix(cy + hy * ey, cy + (sx * sin(tilt) + sy * cos(tilt)) * reach, now.spiral)
            var mass = LiquidMass(x: px, y: py,
                                  radius: unit * (0.085 + 0.065 * hash(index, seed, 7)) * (10 / Double(count)).squareRoot() * grown * breath,
                                  weight: (0.85 + 0.5 * hash(index, seed, 8)) * here * now.body)
            // Letting go: outwards a little, and thinner.
            mass.x += (mass.x - cx) * 0.10 * let_go
            mass.y += (mass.y - cy) * 0.10 * let_go
            mass.weight *= 1 - 0.55 * let_go
            masses.append(mass)
        }

        // The warm heart stays near the middle masses and comes a little after them.
        var embers: [LiquidMass] = []
        for index in 0..<2 {
            let near = masses[index == 0 ? count / 2 - 2 : count / 2 + 1]
            let p = hash(index, seed, 21) * 2 * .pi
            let w = 2 * .pi / (23 + 9 * hash(index, seed, 22))
            let kindled = still ? 1 : smooth((t - 1.2 - 3.5 * Double(index)) / 6)
            // The heart of a spiral is its middle.
            embers.append(LiquidMass(x: mix(near.x, cx, now.spiral) + unit * 0.05 * (1 - 0.8 * now.spiral) * sin(w * t + p),
                                     y: mix(near.y, cy, now.spiral) + unit * 0.05 * (1 - 0.8 * now.spiral) * cos(w * 1.3 * t + p),
                                     radius: unit * (0.125 - 0.03 * Double(index)) * (1 - 0.5 * now.spiral),
                                     weight: (0.95 - 0.25 * Double(index)) * kindled * (1 - 0.5 * let_go) * now.heart))
        }

        let body = still ? 1 : 1 - exp(-t / 5.5)
        var scene = LiquidScene(size: size, clear: clear, unit: unit, masses: masses, embers: embers,
                                softness: mix(0.50, 0.44, body),
                                gain: (still ? 1 : 0.6 + 0.4 * smooth(t / 5)) * (1 - let_go),
                                warp: unit * 0.115 * (1 + 0.5 * let_go) * now.turbulence, detail: 1,
                                character: now, phase: summed(\.pace), carried: (summed(\.carryX), summed(\.carryY)), fallen: summed(\.fall),
                                release: 0,
                                pulse: (cx + (hash(pulsed.figure, seed, 31) - 0.5) * ex, cy + (hash(pulsed.figure, seed, 32) - 0.5) * ey,
                                        unit * 1.0 * since / 1.4,
                                        still ? 0 : smooth(since / 0.25) * exp(-since / 0.8)),
                                mould: (0, 0, 0, 0, 0, 1),
                                drift: (hash(0, seed, 51) * 40, hash(1, seed, 52) * 40))
        // The grains: as many as the room asks for, so a large one is as full as a small one.
        scene.motes = now.grains > 0.004 ? min(14_000, max(1_200, Int(width * room / 48))) : 0
        scene.plate = (cx, cy, width * 0.47, room * 0.47)
        scene.tilt = tilt
        scene.reach = reach
        let last = figures[figures.count - 1], earlier = figures.count > 1 ? figures[figures.count - 2] : last
        let from = numbers(earlier.figure), to = numbers(last.figure)
        scene.figure = (from.n, from.m, to.n, to.m)
        func stirred(_ back: Double) -> (blend: Double, shake: Double, pour: Double, time: Double) {
            let moved = max(0, last.since - back), shaken = max(0, since - back)
            return (figures.count == 1 || still ? 1 : smooth(moved / 2.6),
                    still ? 0 : smooth(shaken / 0.25) * exp(-shaken / 0.9),
                    max(0, resolve - back / 0.62), (still ? 14 : max(0, elapsed - back)).truncatingRemainder(dividingBy: 3600))
        }
        scene.stir = stirred(0)
        scene.wake = still ? scene.stir : stirred(trail)
        scene.letGo = let_go

        guard resolve > 0, let target else { return scene }
        // The pour. Every mass travels to the cover, the far ones leaving last, narrows as it goes and is
        // taken in. The cover's shape rises where they land: round first, its corners last.
        let mx = Double(target.midX), my = Double(target.midY), half = Double(target.width) / 2
        let far = max(1, masses.map { hypot($0.x - mx, $0.y - my) }.max() ?? 1)
        for index in masses.indices {
            let mass = masses[index]
            let k = smooth((resolve - 0.20 * hypot(mass.x - mx, mass.y - my) / far) / 0.60)
            // They do not all land on the middle: they fill the shape.
            let ox = (hash(index, seed, 61) - 0.5) * half * 0.9, oy = (hash(index, seed, 62) - 0.5) * half * 0.9
            scene.masses[index] = LiquidMass(x: mix(mass.x, mx + ox, k), y: mix(mass.y, my + oy, k),
                                             radius: mix(mass.radius, max(6, half * 0.62), k),
                                             weight: mass.weight * (1 - smooth((k - 0.72) / 0.28)))
        }
        for index in embers.indices {
            let ember = embers[index]
            let k = smooth(resolve / 0.62)
            scene.embers[index] = LiquidMass(x: mix(ember.x, mx, k), y: mix(ember.y, my, k),
                                             radius: mix(ember.radius, half * 0.7, k), weight: ember.weight * (1 - 0.45 * k))
        }
        let rise = smooth((resolve - 0.05) / 0.55)
        let side = mix(half * 0.30, half - 0.5, rise)
        scene.mould = (mx, my, side,
                       // A circle until it is nearly full size; the corner is never tighter than the cover's.
                       max(radius, mix(side, radius, smooth((resolve - 0.48) / 0.40))),
                       smooth((resolve - 0.20) / 0.30),
                       mix(half * 0.42, 0.9, smooth((resolve - 0.30) / 0.55)))
        scene.warp *= 1 - smooth((resolve - 0.25) / 0.60)
        scene.detail = 1 - smooth((resolve - 0.30) / 0.55)
        scene.softness = mix(scene.softness, 0.12, smooth((resolve - 0.15) / 0.65))
        scene.gain = mix(scene.gain, 1, smooth(resolve / 0.4))
        scene.release = smooth(resolve / 0.22)
        scene.pulse.strength = 0
        return scene
    }
}
