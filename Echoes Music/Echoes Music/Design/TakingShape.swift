import SwiftUI

/// What one wait gives the liquid: when it began, what makes it this request's and no other's, and where the engine is.
struct FormState: Equatable {
    /// From the request, so each wait looks a little different.
    let seed: UInt64
    let startedAt: Date
    /// The arrangements its masses have had, oldest first, and when each began.
    private(set) var figures: [Figure]
    /// What it was like, what it is becoming, and since when.
    private(set) var was = LiquidCharacter.neutral
    private(set) var character = LiquidCharacter.neutral
    private(set) var becameAt = Date.distantPast

    struct Figure: Equatable {
        var figure: Int
        var since: Date
    }

    init(_ request: SearchRequestState) {
        seed = request.seed
        startedAt = request.startedAt
        figures = [Figure(figure: Self.figure(request.stage), since: .distantPast)]
        character = LiquidCharacter(request.atmosphere)
        was = character
    }

    /// The engine moved on: a current runs through the liquid and its masses rearrange. Nothing says which step it is.
    mutating func follow(_ stage: DiscoveryStage?, at date: Date) {
        let next = Self.figure(stage)
        guard next != figures.last?.figure else { return }
        figures.append(Figure(figure: next, since: date))
        // Those long settled are no longer needed.
        if figures.count > 4 { figures.removeFirst() }
    }

    /// The request has been understood: the liquid flows into what suits it, from wherever it has got to.
    mutating func become(_ atmosphere: WaitingAtmosphere?, at date: Date) {
        let next = LiquidCharacter(atmosphere)
        guard next != character else { return }
        was = LiquidCharacter.mix(was, character, LiquidForm.smooth(date.timeIntervalSince(becameAt) / LiquidForm.becoming))
        character = next
        becameAt = date
    }

    private static func figure(_ stage: DiscoveryStage?) -> Int {
        switch stage {
        case nil, .interpreting: 0
        case .searchingCatalog: 1
        case .checkingLyrics: 2
        case .selecting: 3
        }
    }
}

enum FormPhase: Equatable {
    /// The wait: the liquid gathers and keeps moving.
    case forming
    /// The songs are here: it pours into the shape of the first cover, and the cover comes up through it.
    case resolving(Date)
    /// Nothing to become: it thins and goes.
    case dissolving(Date)

    static let resolveTime = 0.62
    static let dissolveTime = 0.50
    /// How far into the pour the cover begins to show, and how long it takes.
    static let surfaceAfter = 0.60 * resolveTime
    static let surfaceTime = 0.22
}

/// The liquid that keeps the wait company, placed in the page's own space. It draws from the clock, so it
/// needs no animation of its own; it stops when it is out of sight or the app is not in front.
struct TakingShape: View {
    let state: FormState
    var phase: FormPhase = .forming
    /// Where it lives, and the first cover's frame once it is pouring into it: both in the moment's space.
    let field: CGRect
    var target: CGRect? = nil
    /// Height at the top kept free of it, for the line that is said there.
    var clear: CGFloat = 0

    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var inSight = true
    /// The room it has, followed gently: a line that wraps above it, or the keyboard, never moves it at once.
    @State private var room = Room()

    private struct Room {
        var from = SIMD3<Double>.zero, to = SIMD3<Double>.zero
        var since = Date.distantPast
        func at(_ now: Date) -> SIMD3<Double> {
            from + (to - from) * LiquidForm.smooth(now.timeIntervalSince(since) / 0.9)
        }
        mutating func follow(_ next: SIMD3<Double>, at now: Date) {
            // A new width is a new layout: it goes there at once.
            from = next.x != to.x ? next : at(now)
            to = next
            since = now
        }
    }
    private var wanted: SIMD3<Double> { SIMD3(field.width, field.height, clear) }
    @State private var breathesOut = false

    /// The surface it is drawn on: its own space, and room around the cover when the cover is at its edge.
    private var surface: CGRect {
        guard case .resolving = phase, let target else { return field }
        return field.union(target.insetBy(dx: -target.width * 0.5, dy: -target.height * 0.5))
    }

    private var palette: LiquidPalette {
        func parts(_ color: Color) -> SIMD4<Float> {
            let resolved = color.resolve(in: environment)
            return SIMD4(resolved.red, resolved.green, resolved.blue, 1)
        }
        let contrast = environment.colorSchemeContrast == .increased
        return .standard(ground: parts(.ground), raised: parts(.raised), edge: parts(contrast ? .ink2 : .edge), glow: parts(.glow), ink: parts(.ink),
                         dark: environment.colorScheme == .dark, contrast: contrast)
    }

    private func scene(at now: Date) -> LiquidScene {
        // Reduce Motion: it does not pour or scatter, it only fades where it stands.
        let moment: LiquidMoment = switch reduceMotion ? .forming : phase {
        case .forming: .forming
        case .resolving(let since): .resolving(now.timeIntervalSince(since) / FormPhase.resolveTime)
        case .dissolving(let since): .dissolving(now.timeIntervalSince(since) / FormPhase.dissolveTime)
        }
        // Reduce Motion: where it is, at once; nothing travels.
        let room = reduceMotion || room.to.x != wanted.x ? wanted : room.at(now)
        return LiquidForm.scene(seed: state.seed, elapsed: now.timeIntervalSince(state.startedAt),
                                figures: state.figures.map { ($0.figure, now.timeIntervalSince($0.since)) },
                                character: (state.was, state.character, now.timeIntervalSince(state.becameAt)), moment: moment,
                                size: CGSize(width: room.x, height: room.y), clear: room.z, target: target?.offsetBy(dx: -field.minX, dy: -field.minY),
                                radius: target.map { Radius.artwork($0.width) } ?? 0, still: reduceMotion)
    }

    var body: some View {
        let waiting = phase == .forming
        let surface = surface
        let origin = CGPoint(x: surface.minX - field.minX, y: surface.minY - field.minY)
        let palette = palette
        // Soft matter needs no more than two pixels to a point, and no more than about a million of them
        // however large its room is: on an iPad or a Mac it is drawn a little coarser, never slower.
        let scale = min(2, environment.displayScale, max(1, (1_100_000 / max(1, field.width * field.height)).squareRoot()))
        // Every frame the display has; thirty a second in Low Power Mode, except for the pour. With Reduce
        // Motion the wait is one still picture, drawn again now and then so that a new layout never leaves it stale.
        let pace: Double? = !waiting ? nil : reduceMotion ? 0.25 : ProcessInfo.processInfo.isLowPowerModeEnabled ? 1.0 / 30 : nil
        TimelineView(.animation(minimumInterval: pace, paused: !inSight || scenePhase != .active)) { timeline in
            let scene = scene(at: timeline.date)
            if let renderer = LiquidRenderer.shared {
                LiquidSurface(renderer: renderer, uniforms: scene.uniforms(palette: palette, origin: origin, scale: scale), scale: scale)
            } else {
                Canvas { context, _ in
                    LiquidDrawing.draw(&context, scene: scene, palette: palette, origin: origin)
                }
            }
        }
        // Reduce Motion: one composed instant that breathes, slowly. Only its strength breathes, never its place.
        .animation(reduceMotion && waiting ? .easeInOut(duration: 2.8).repeatForever(autoreverses: true) : nil) { still in
            still.opacity(reduceMotion && waiting && breathesOut ? 0.7 : 1)
        }
        // And when the wait is over it is gone before the songs have come up, so nothing of it lies behind them.
        .opacity(reduceMotion && !waiting ? 0 : 1)
        .animation(reduceMotion ? .easeOut(duration: 0.16) : nil, value: waiting)
        .onAppear { breathesOut = true }
        .onChange(of: wanted, initial: true) { _, next in room.follow(next, at: .now) }
        .onScrollVisibilityChange(threshold: 0.01) { inSight = $0 }
        .frame(width: surface.width, height: surface.height)
        .offset(x: surface.minX, y: surface.minY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The liquid drawn without the shader, where the graphics processor cannot be asked: the same masses, each a
/// soft bell of colour falling away to nothing, laid over one another and blurred as one. Nothing is cut at a
/// level, so nothing has an outline. It has no currents and no smoke in it.
enum LiquidDrawing {
    static func draw(_ context: inout GraphicsContext, scene: LiquidScene, palette: LiquidPalette, origin: CGPoint) {
        func color(_ parts: SIMD4<Float>, _ opacity: Double) -> Color {
            Color(.sRGB, red: Double(parts.x), green: Double(parts.y), blue: Double(parts.z), opacity: opacity)
        }
        /// A bell: as much as `exp(-d²)` at each distance, out to where it is nothing.
        func bell(_ parts: SIMD4<Float>, _ strength: Double) -> Gradient {
            Gradient(stops: stride(from: 0.0, through: 1.0, by: 0.1).map { at in
                let d = at * 2.3
                return .init(color: color(parts, strength * (exp(-d * d) - exp(-2.3 * 2.3) * at)), location: at)
            })
        }
        func disc(_ mass: LiquidMass, in layer: inout GraphicsContext, _ parts: SIMD4<Float>, _ strength: Double) {
            guard mass.weight > 0.01, mass.radius > 1 else { return }
            let reach = mass.radius * 2.3, middle = CGPoint(x: mass.x, y: mass.y)
            layer.fill(Path(ellipseIn: CGRect(x: mass.x - reach, y: mass.y - reach, width: reach * 2, height: reach * 2)),
                       with: .radialGradient(bell(parts, min(1, strength * mass.weight)), center: middle, startRadius: 0, endRadius: reach))
        }
        context.translateBy(x: -origin.x, y: -origin.y)
        if scene.release < 1, scene.clear > 0 {
            // Under the words it thins out to nothing.
            context.clipToLayer(opacity: 1) { mask in
                mask.fill(Path(CGRect(origin: .zero, size: scene.size)),
                          with: .linearGradient(Gradient(colors: [.clear, .black]),
                                                startPoint: CGPoint(x: 0, y: scene.clear * 0.55),
                                                endPoint: CGPoint(x: 0, y: scene.clear + 0.18 * scene.unit)))
            }
        }
        let poured = scene.mould.weight
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: scene.unit * 0.03 * (1 - poured) + max(0.5, min(12, scene.mould.reach)) * poured))
            for mass in scene.masses { disc(mass, in: &layer, palette.deep, 0.62 * scene.gain) }
            if poured > 0.01 {
                let half = scene.mould.half
                let shape = Path(roundedRect: CGRect(x: scene.mould.x - half, y: scene.mould.y - half, width: half * 2, height: half * 2),
                                 cornerRadius: min(half, scene.mould.corner), style: .circular)
                layer.fill(shape, with: .color(color(palette.deep, poured)))
            }
            for ember in scene.embers { disc(ember, in: &layer, palette.ember, 0.55 * Double(palette.ember.w) * scene.gain) }
        }
    }
}

#if canImport(UIKit)
/// The layer the shader draws into.
private final class LiquidLayerView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var renderer: LiquidRenderer?
    var uniforms: [SIMD4<Float>] = []
    var scale: CGFloat = 2

    func prepare(_ renderer: LiquidRenderer) {
        self.renderer = renderer
        guard let metal = layer as? CAMetalLayer else { return }
        metal.device = renderer.device
        metal.pixelFormat = LiquidRenderer.format
        metal.isOpaque = false
        metal.presentsWithTransaction = true
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    func draw() {
        guard let metal = layer as? CAMetalLayer, let renderer, !uniforms.isEmpty else { return }
        metal.contentsScale = scale
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metal.drawableSize != size { metal.drawableSize = size }
        renderer.draw(uniforms, in: metal)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        draw()
    }
}

private struct LiquidSurface: UIViewRepresentable {
    let renderer: LiquidRenderer
    let uniforms: [SIMD4<Float>]
    let scale: CGFloat

    func makeUIView(context: Context) -> LiquidLayerView {
        let view = LiquidLayerView()
        view.prepare(renderer)
        return view
    }

    func updateUIView(_ view: LiquidLayerView, context: Context) {
        view.uniforms = uniforms
        view.scale = scale
        view.draw()
    }
}
#else
/// The layer the shader draws into.
private final class LiquidLayerView: NSView {
    var renderer: LiquidRenderer?
    var uniforms: [SIMD4<Float>] = []
    var scale: CGFloat = 2

    override func makeBackingLayer() -> CALayer { CAMetalLayer() }

    func prepare(_ renderer: LiquidRenderer) {
        self.renderer = renderer
        wantsLayer = true
        guard let metal = layer as? CAMetalLayer else { return }
        metal.device = renderer.device
        metal.pixelFormat = LiquidRenderer.format
        metal.isOpaque = false
        metal.presentsWithTransaction = true
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
    }

    func draw() {
        guard let metal = layer as? CAMetalLayer, let renderer, !uniforms.isEmpty else { return }
        metal.contentsScale = scale
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metal.drawableSize != size { metal.drawableSize = size }
        renderer.draw(uniforms, in: metal)
    }

    override func layout() {
        super.layout()
        draw()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private struct LiquidSurface: NSViewRepresentable {
    let renderer: LiquidRenderer
    let uniforms: [SIMD4<Float>]
    let scale: CGFloat

    func makeNSView(context: Context) -> LiquidLayerView {
        let view = LiquidLayerView()
        view.prepare(renderer)
        return view
    }

    func updateNSView(_ view: LiquidLayerView, context: Context) {
        view.uniforms = uniforms
        view.scale = scale
        view.draw()
    }
}
#endif

/// Where the liquid stands and what becomes of it, shared by the wait, the turn that takes its place and the page.
@MainActor @Observable
final class ShapeHandoff {
    /// The scrolling content of the moment page: the liquid and the cover are placed in it.
    static let space = "moment"

    /// The wait as it is now: what the liquid is made of, where it lives and how much of its top is kept clear.
    struct Waiting: Equatable {
        let state: FormState
        let field: CGRect
        let clear: CGFloat
    }

    /// The wait is over and the liquid is leaving: into the first cover of a turn, or into nothing.
    struct Ending: Equatable {
        let waiting: Waiting
        let since: Date
        /// The turn whose first cover takes the liquid in. Nil when it only lets go.
        let turnID: String?
    }

    /// Written by the pending turn while it is on the page.
    var waiting: Waiting?
    private(set) var ending: Ending?
    /// The first cover's frame, told by the cover itself once it is on the page.
    var target: CGRect?

    /// The wait is over. With a turn whose first row shows a cover the liquid pours into it; otherwise it goes.
    func finish(into turnID: String?) {
        guard let waiting else { return }
        self.waiting = nil
        target = nil
        let ending = Ending(waiting: waiting, since: Date(), turnID: turnID)
        self.ending = ending
        Task {
            try? await Task.sleep(for: .seconds((turnID == nil ? FormPhase.dissolveTime : FormPhase.resolveTime) + 0.05))
            if self.ending == ending { self.ending = nil }
        }
    }

    /// Another moment is on the page: nothing of the liquid stays.
    func clear() {
        waiting = nil
        ending = nil
        target = nil
    }
}

/// The liquid on the page, behind everything else in it: the same one from the first wisp to the cover, so
/// nothing changes hands when the songs arrive, and the rows that come in are never under it.
struct LiquidOnPage: View {
    let shape: ShapeHandoff

    var body: some View {
        if let ending = shape.ending {
            TakingShape(state: ending.waiting.state,
                        phase: ending.turnID == nil ? .dissolving(ending.since) : .resolving(ending.since),
                        field: ending.waiting.field, target: shape.target, clear: ending.waiting.clear)
        } else if let waiting = shape.waiting {
            TakingShape(state: waiting.state, field: waiting.field, clear: waiting.clear)
        }
    }
}

extension EnvironmentValues {
    /// Set on the first row of a turn that has just arrived, while the liquid pours into its cover.
    @Entry var coverArrival: ShapeHandoff.Ending?
}

/// On the first cover of a turn: it tells the liquid where it stands, and stays out of sight until the
/// liquid has filled its shape. Then it comes up through it, in its own place, and the liquid under it is gone.
struct ResolvingCover: ViewModifier {
    /// Only the first row of a turn can be the one; every other cover is left exactly as it is.
    let first: Bool
    @Environment(\.coverArrival) private var arrival
    @Environment(ShapeHandoff.self) private var shape: ShapeHandoff?
    @State private var frame = CGRect.zero
    @State private var surfaced = false

    @ViewBuilder func body(content: Content) -> some View {
        if first {
            content
                .opacity(arrival != nil && !surfaced ? 0 : 1)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(ShapeHandoff.space)) } action: { new in
                    frame = new
                    if arrival != nil { shape?.target = new }
                }
                .onChange(of: arrival?.since, initial: true) { _, since in
                    guard let since else { return }
                    if frame != .zero { shape?.target = frame }
                    surfaced = false
                    let wait = max(0, since.timeIntervalSinceNow + FormPhase.surfaceAfter)
                    withAnimation(.easeOut(duration: FormPhase.surfaceTime).delay(wait)) { surfaced = true }
                }
        } else {
            content
        }
    }
}

/// Words that come in beside or above a cover the liquid is still pouring into: after it has begun, not before.
struct ArrivesWithCover: ViewModifier {
    let active: Bool
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(active && !shown ? 0 : 1)
            .onChange(of: active, initial: true) { _, active in
                guard active else { return }
                withAnimation(.easeOut(duration: 0.36).delay(0.30)) { shown = true }
            }
    }
}
