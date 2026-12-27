import SwiftUI

/// The signature: copies of the last rendered line, drawn downwards from its baseline,
/// flatter and fainter each time. Width never changes.
struct EchoTrail: TextRenderer {
    /// 0 hides the trail, 1 is full. Animatable.
    var strength: Double = 1
    /// Seconds on the pulse clock while a request is working. Nil draws the trail still.
    var clock: Double? = nil
    /// 3 everywhere; 8 on the paywall, where "unlimited" is drawn.
    var copies = 3
    /// Room below the text for the trail. Must exceed its height at the current type size.
    var reach: CGFloat = 120

    var animatableData: Double {
        get { strength }
        set { strength = newValue }
    }

    static let pulsePeriod = 1.8
    static let pulseDelay = 0.16

    /// Height of the trail in line heights, for reserving real space under the phrase.
    static func height(copies: Int) -> CGFloat {
        var total: CGFloat = 0, h: CGFloat = 0.62
        for _ in 0..<copies {
            total += h
            h *= copies > 3 ? 0.86 : 0.61
        }
        return total
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        guard strength > 0.001, let last = layout.last else { return }
        let rect = last.typographicBounds.rect
        let long = copies > 3
        var y = rect.maxY + 2, height = 0.62, opacity = 0.60
        for copy in 0..<copies {
            var layer = context
            layer.opacity = opacity * strength * pulse(copy)
            layer.translateBy(x: 0, y: y)
            layer.scaleBy(x: 1, y: height)
            layer.translateBy(x: 0, y: -rect.minY)
            layer.draw(last)
            y += rect.height * height
            height *= long ? 0.86 : 0.61
            opacity *= long ? 0.82 : 0.56
        }
    }

    /// Each copy peaks 0.16s after the one above, one cycle every 1.8s.
    private func pulse(_ copy: Int) -> Double {
        guard let clock else { return 1 }
        var distance = (clock - Self.pulseDelay * Double(copy)).truncatingRemainder(dividingBy: Self.pulsePeriod)
        if distance < 0 { distance += Self.pulsePeriod }
        distance = min(distance, Self.pulsePeriod - distance)
        return 0.42 + 0.58 * exp(-pow(distance / 0.26, 2))
    }

    var displayPadding: EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: reach, trailing: 0) }
}

/// A phrase in the display face with its echo trail.
struct EchoPhrase: View {
    enum Trail: Equatable {
        /// Older turns: no trail and no reserved space.
        case none
        /// The newest turn at rest.
        case rest
        /// A request is working: the trail pulses.
        case working
        /// Still, at full strength: first run, the last pass on arrival.
        case full
    }

    let text: String
    let role: DisplayRole
    var trail: Trail = .none
    var color: Color = .ink
    var copies = 3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var lineHeight: CGFloat = 0
    @State private var started = Date()

    private var strength: Double {
        switch trail {
        case .none: 0
        // Stronger than half: below this the ember goes pink on the cold ground.
        case .rest: 0.8
        case .working, .full: 1
        }
    }

    private var pulses: Bool { trail == .working && !reduceMotion }

    var body: some View {
        let line = lineHeight > 0 ? lineHeight : DisplayType.pointSize(role, at: typeSize) * 1.2
        let reserved = line * EchoTrail.height(copies: copies) + 2
        Text(text)
            .display(role)
            .foregroundStyle(color)
            .background(alignment: .topLeading) {
                if trail != .none {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !pulses)) { timeline in
                        Text(text)
                            .display(role)
                            .foregroundStyle(.glow)
                            .textRenderer(EchoTrail(strength: strength,
                                                    clock: pulses ? timeline.date.timeIntervalSince(started) : nil,
                                                    copies: copies, reach: reserved + line))
                    }
                    .accessibilityHidden(true)
                    .transition(.opacity.animation(.easeOut(duration: 0.25)))
                }
            }
            .padding(.bottom, trail == .none ? 0 : reserved)
            .background {
                // One line in the same face, to know how tall the trail is at this type size.
                Text(verbatim: "Xg").display(role).lineLimit(1).fixedSize().hidden()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lineHeight = $0 }
                    .accessibilityHidden(true)
            }
            .animation(.easeOut(duration: trail == .rest ? 0.7 : 0.25), value: trail)
            .onChange(of: trail) { _, new in
                if new == .working { started = Date() }
            }
    }
}
