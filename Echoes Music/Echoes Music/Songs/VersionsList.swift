import SwiftUI

/// "2 other versions", under the artist. Opens the other recordings of the same work in place.
struct VersionsToggle: View {
    let count: Int
    @Binding var isOpen: Bool

    var body: some View {
        Button {
            withAnimation(.echoes) { isOpen.toggle() }
        } label: {
            HStack(spacing: Space.hair) {
                Text("\(count) other versions")
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
            .font(.action)
            .foregroundStyle(.ink2)
            .frame(minHeight: Space.target)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOpen ? Text("Open") : Text("Closed"))
    }
}

struct VersionsList: View {
    let versions: [Song]
    let isCurrent: (Song) -> Bool
    let onPlay: (Song) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(versions) { version in
                Button {
                    onPlay(version)
                } label: {
                    HStack(spacing: Space.row) {
                        Artwork(version, side: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(version.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(isCurrent(version) ? .glow : .ink)
                            Text(detail(version))
                                .font(.fact)
                                .foregroundStyle(.ink2)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 6)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func detail(_ song: Song) -> String {
        [song.album, song.releaseYear.map { String($0) } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
