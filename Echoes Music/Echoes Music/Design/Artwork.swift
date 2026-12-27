import SwiftUI

/// The one artwork view: a square with the radius that belongs to its size.
struct Artwork: View {
    let source: String
    let side: CGFloat
    /// The cover takes the width it is given, up to `side`.
    private var fills = false
    private var round = false

    init(_ song: Song, side: CGFloat) {
        source = song.artwork
        self.side = side
    }

    /// An artist's or an album's picture in the catalogue. Artists are round, as everywhere on the platform.
    init(source: String, side: CGFloat, round: Bool = false) {
        self.source = source
        self.side = side
        self.round = round
    }

    /// A cover as wide as its place allows, up to `limit`: the expanded player.
    init(_ song: Song, fills limit: CGFloat) {
        source = song.artwork
        side = limit
        fills = true
    }

    var body: some View {
        Group {
#if DEBUG
            if let cover = SampleCover(source) {
                LateCover(cover: cover) { placeholder }
            } else {
                remote
            }
#else
            remote
#endif
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(width: fills ? nil : side, height: fills ? nil : side)
        .frame(maxWidth: side, maxHeight: side)
        .clipShape(.rect(cornerRadius: round ? side / 2 : Radius.artwork(side), style: .continuous))
        .accessibilityHidden(true)
    }

    private var remote: some View {
        // The picture dissolves in over its placeholder when it lands: no pop.
        AsyncImage(url: URL(string: source), transaction: Transaction(animation: Self.landing)) { phase in
            if let image = phase.image {
                Color.clear.overlay { image.resizable().scaledToFill() }
            } else {
                placeholder
            }
        }
    }

    fileprivate static let landing = Animation.easeOut(duration: 0.25)

    private var placeholder: some View {
        ZStack {
            Color.sunken
            Image(systemName: "music.note")
                .font(.system(size: min(side, 148) * 0.3, weight: .medium))
                .foregroundStyle(.edge)
        }
    }
}

#if DEBUG
/// `--ui-art-late <seconds>`: the sample covers land late, as pictures from the network do.
private struct LateCover<Placeholder: View>: View {
    let cover: SampleCover
    @ViewBuilder let placeholder: Placeholder
    @State private var landed = SampleScene.argument("--ui-art-late") == nil

    var body: some View {
        ZStack {
            if landed { cover } else { placeholder }
        }
        .task {
            guard !landed, let delay = SampleScene.argument("--ui-art-late").flatMap(Double.init) else { return }
            try? await Task.sleep(for: .seconds(delay))
            withAnimation(Artwork.landing) { landed = true }
        }
    }
}

/// Flat covers for the sample data (`--ui-results`), so screenshots need no network: `sample:RRGGBB:RRGGBB:n`.
private struct SampleCover: View {
    let back: Color, front: Color
    let shape: Int

    init?(_ source: String) {
        let parts = source.split(separator: ":")
        guard parts.count == 4, parts[0] == "sample", let a = UInt32(parts[1], radix: 16), let b = UInt32(parts[2], radix: 16) else { return nil }
        func color(_ v: UInt32) -> Color {
            Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
        }
        back = color(a)
        front = color(b)
        shape = Int(parts[3]) ?? 0
    }

    var body: some View {
        GeometryReader { proxy in
            let s = proxy.size.width
            ZStack {
                back
                switch shape % 4 {
                case 0: Circle().fill(front).frame(width: s * 0.56).offset(x: s * 0.12, y: s * 0.1)
                case 1: Rectangle().fill(front).frame(width: s, height: s * 0.34).offset(y: s * 0.2)
                case 2: Circle().stroke(front, lineWidth: s * 0.09).frame(width: s * 0.62)
                default: Rectangle().fill(front).frame(width: s * 0.3, height: s).offset(x: -s * 0.18)
                }
            }
        }
    }
}
#endif
