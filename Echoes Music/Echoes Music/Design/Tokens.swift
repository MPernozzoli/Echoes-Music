import CoreText
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Colours are the asset-catalogue sets `ground`, `raised`, `sunken`, `ink`, `ink2`, `ink3`, `line`,
// `edge`, `glow`, `onGlow`, `danger` (Any, Dark and Increase Contrast). Xcode generates `Color.ink`
// and `.foregroundStyle(.ink)` from them. `AccentColor` is `glow`.

/// The spacing scale: 4, 8, 12, 16, 20, 28, 44, 72.
enum Space {
    static let hair: CGFloat = 4
    static let tight: CGFloat = 8
    static let row: CGFloat = 12
    static let block: CGFloat = 16
    static let margin: CGFloat = 20
    static let section: CGFloat = 28
    static let turnGap: CGFloat = 44
    static let turn: CGFloat = 72
    /// Page margin: 20 in compact width, 28 in regular.
    static func page(_ sizeClass: UserInterfaceSizeClass?) -> CGFloat { sizeClass == .compact ? margin : section }
    /// The smallest hit area of the platform.
    static var target: CGFloat {
#if os(visionOS)
        60
#elseif os(macOS)
        28
#else
        44
#endif
    }
}

enum Radius {
    static let dock: CGFloat = 26
    /// 14 at 148pt, 9 at 72pt, 7 at 52pt, 6 at 40pt or less.
    static func artwork(_ side: CGFloat) -> CGFloat { side >= 148 ? 14 : side >= 72 ? 9 : side >= 52 ? 7 : 6 }
}

extension Animation {
    /// Standard state change.
    static let echoes = Animation.spring(duration: 0.35, bounce: 0.10)
    /// Dock morph and player expand.
    static let dock = Animation.spring(duration: 0.45, bounce: 0.12)
    static let fold = Animation.easeInOut(duration: 0.30)
    static let stage = Animation.easeOut(duration: 0.20)
}

// MARK: Type

/// Everything that is not the person's words is SF Pro.
extension Font {
    static let songLead = Font.title3.weight(.semibold)
    static let song = Font.body.weight(.medium)
    static let reading = Font.body
    static let meta = Font.subheadline
    static let fact = Font.footnote
    static let action = Font.subheadline.weight(.medium)
}

/// The display voice: the person's words, moment titles and the few headlines written as such.
enum DisplayRole {
    /// First phrase of a moment up to 60 characters; the blank page.
    case phraseXL
    /// 61–140 characters.
    case phraseL
    /// Over 140 characters; every refinement turn.
    case phraseM
    case momentTitle

    /// Chosen once, when the phrase is sent.
    static func phrase(_ text: String, first: Bool) -> DisplayRole {
        guard first else { return .phraseM }
        return text.count <= 60 ? .phraseXL : text.count <= 140 ? .phraseL : .phraseM
    }

    var size: CGFloat {
        switch self {
        case .phraseXL: 40
        case .phraseL: 30
        case .phraseM: 22
        case .momentTitle: 17
        }
    }

    var textStyle: Font.TextStyle {
        switch self {
        case .phraseXL: .largeTitle
        case .phraseL: .title
        case .phraseM: .title2
        case .momentTitle: .headline
        }
    }

    /// Bold at the largest optical size for the two big sizes, SemiBold at the 24pt optical size below.
    var weight: CGFloat { self == .phraseXL || self == .phraseL ? 700 : 600 }
    var opticalSize: CGFloat { self == .phraseXL || self == .phraseL ? 96 : 24 }
    var fallbackWeight: Font.Weight { self == .phraseXL || self == .phraseL ? .bold : .semibold }
    /// The two big sizes stop growing at `.accessibility2`. Body text is never capped.
    var cap: DynamicTypeSize { self == .phraseXL || self == .phraseL ? .accessibility2 : .accessibility5 }
    var leading: CGFloat { self == .phraseXL ? -2 : 0 }
}

/// Bricolage Grotesque (variable: optical size, width, weight), with SF Pro as the fallback.
/// All display text goes through `font(_:at:bold:)`.
enum DisplayType {
    /// The family name read from the bundled file. Nil when the file is missing or cannot be registered.
    static let family: String? = {
        guard let url = Bundle.main.url(forResource: "BricolageGrotesque-Variable", withExtension: "ttf") else { return nil }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        guard let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = descriptors.first,
              let name = CTFontDescriptorCopyAttribute(first, kCTFontFamilyNameAttribute) as? String,
              // Registered, and the system really resolves the family to this file.
              CTFontCopyFamilyName(CTFontCreateWithName(name as CFString, 17, nil)) as String == name else { return nil }
        return name
    }()

    static var isRegistered: Bool { family != nil }

    private static func tag(_ axis: String) -> NSNumber {
        NSNumber(value: axis.utf8.reduce(UInt32(0)) { $0 << 8 | UInt32($1) })
    }

    static func pointSize(_ role: DisplayRole, at typeSize: DynamicTypeSize) -> CGFloat {
        let size = min(typeSize, role.cap)
#if canImport(UIKit)
        let style: UIFont.TextStyle = switch role {
        case .phraseXL: .largeTitle
        case .phraseL: .title1
        case .phraseM: .title2
        case .momentTitle: .headline
        }
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        return UIFontMetrics(forTextStyle: style).scaledValue(for: role.size, compatibleWith: traits)
#else
        return role.size
#endif
    }

    static func font(_ role: DisplayRole, at typeSize: DynamicTypeSize, bold: Bool = false) -> Font {
        let size = pointSize(role, at: typeSize)
        guard let family else {
            return .system(size: size, weight: bold ? .heavy : role.fallbackWeight)
        }
        let variation: [NSNumber: NSNumber] = [
            tag("wght"): NSNumber(value: Double(bold ? 800 : role.weight)),
            tag("opsz"): NSNumber(value: Double(role.opticalSize)),
            tag("wdth"): 100
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes([
            kCTFontFamilyNameAttribute: family,
            kCTFontVariationAttribute: variation
        ] as CFDictionary)
        return Font(CTFontCreateWithFontDescriptor(descriptor, size, nil))
    }
}

private struct DisplayFont: ViewModifier {
    let role: DisplayRole
    /// Editable text keeps the face's own leading: a text field clips descenders when lines are pulled together.
    var tight = true
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var legibility

    func body(content: Content) -> some View {
        content
            .font(DisplayType.font(role, at: typeSize, bold: legibility == .bold))
            .tracking(DisplayType.isRegistered ? 0 : -0.4)
            .lineHeight(role.leading == 0 || !tight ? nil : .leading(increase: role.leading))
    }
}

extension View {
    /// Sets the display face for one of its roles, scaled with Dynamic Type.
    func display(_ role: DisplayRole) -> some View { modifier(DisplayFont(role: role)) }

    /// The display face on a text field.
    func displayField(_ role: DisplayRole) -> some View { modifier(DisplayFont(role: role, tight: false)) }
}

// MARK: Glass

extension View {
    /// The dock's material. Glass floats over scrolling content only: system bars and the dock.
    @ViewBuilder func dockGlass(cornerRadius: CGFloat = Radius.dock) -> some View {
#if os(visionOS)
        glassBackgroundEffect(in: .rect(cornerRadius: cornerRadius, style: .continuous))
#else
        glassEffect(.regular.tint(Color.raised.opacity(0.72)), in: .rect(cornerRadius: cornerRadius, style: .continuous))
#endif
    }
}

/// The parts of the dock share one glass container, 8pt apart.
struct DockGlassContainer<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
#if os(visionOS)
        content
#else
        GlassEffectContainer(spacing: Space.tight) { content }
#endif
    }
}

// MARK: Pointer

private struct HoverRow: ViewModifier {
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .background {
                if hovered {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.sunken).padding(-Space.hair)
                }
            }
            .onHover { hovered = $0 }
    }
}

extension View {
    /// Under the pointer a row sits on `sunken`, radius 9. Nothing changes on touch.
    func hoverRow() -> some View { modifier(HoverRow()) }
}

// MARK: Layout

/// Left-aligned wrapping rows, for the "Read as" words and the refinements.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: rows.width, height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        for (index, origin) in rows.origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), anchor: .topLeading,
                                  proposal: ProposedViewSize(width: min(rows.sizes[index].width, bounds.width), height: nil))
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (origins: [CGPoint], sizes: [CGSize], width: CGFloat, height: CGFloat) {
        var origins: [CGPoint] = [], sizes: [CGSize] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            var size = subview.sizeThatFits(.unspecified)
            if size.width > width { size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            sizes.append(size)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return (origins, sizes, widest, y + rowHeight)
    }
}

// MARK: Haptics

private struct EchoArrival: ViewModifier {
    let trigger: Int
    @State private var beats = [0, 0, 0]

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: beats[0])
            .sensoryFeedback(.impact(weight: .light, intensity: 0.4), trigger: beats[1])
            .sensoryFeedback(.impact(weight: .light, intensity: 0.2), trigger: beats[2])
            .task(id: trigger) {
                guard trigger > 0 else { return }
                for beat in 0..<3 {
                    beats[beat] += 1
                    guard (try? await Task.sleep(for: .milliseconds(90))) != nil else { return }
                }
            }
    }
}

extension View {
    /// The echo: three light impacts fading out, 90ms apart. Plays each time `trigger` grows.
    func echoArrivalHaptic(trigger: Int) -> some View { modifier(EchoArrival(trigger: trigger)) }
}
