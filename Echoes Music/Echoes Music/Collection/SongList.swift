import SwiftUI

/// The frame the lists behind the Collection share: plain rows on `ground`, an empty line in the
/// middle when there is nothing, and the player strip at the bottom with room for a notice above it.
struct SongListFrame<Rows: View, Notice: View>: View {
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(PageSignals.self) private var signals
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// Shown in place of the rows.
    let empty: LocalizedStringKey?
    var showsNotice = false
    @ViewBuilder var rows: Rows
    @ViewBuilder var notice: Notice
    @State private var width: CGFloat = 0

    private var showsStrip: Bool { player.hasActivePlayer && !signals.playerBeside }

    var body: some View {
        List { rows }
            .listStyle(.plain)
            // On a wide page the rows keep a readable measure instead of running edge to edge.
            .contentMargins(.horizontal, max(0, (width - 760) / 2), for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .scrollContentBackground(.hidden)
            .background(Color.ground)
            .overlay {
                if let empty {
                    Text(empty)
                        .font(.reading)
                        .foregroundStyle(.ink2)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                        .padding(Space.section)
                }
            }
            .bottomBar {
                VStack(spacing: Space.tight) {
                    notice
                    if showsStrip {
                        PlayerStrip(onExpand: { signals.showsPlayer = true })
                    }
                }
                .frame(maxWidth: 680)
                .padding(.horizontal, Space.page(sizeClass) - Space.hair)
                .padding(.vertical, showsStrip || showsNotice ? Space.tight : 0)
            }
    }
}

extension View {
    /// A song row of a plain list: on the page, no separator, at the page margin.
    func songListRow(_ sizeClass: UserInterfaceSizeClass?) -> some View {
        listRowBackground(Color.ground)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: Space.page(sizeClass), bottom: 6, trailing: Space.page(sizeClass) - Space.row))
    }

    /// A header of a plain list, in the page's own voice.
    func songListHeader() -> some View {
        font(.fact).foregroundStyle(.ink3).textCase(nil)
    }
}

extension EchoesStore {
    /// The way back to the turn a song came from, if that moment still exists.
    func origin(conversationID: String, searchID: String, signals: PageSignals) -> (phrase: String, open: (() -> Void)?)? {
        guard let record = conversations.first(where: { $0.id == conversationID })?.searches.first(where: { $0.id == searchID })
        else { return nil }
        return (PhraseText.shown(record), { [weak self] in
            self?.selectedSection = .moment
            self?.selectConversation(conversationID)
            signals.reveal = searchID
            signals.leaveCollection += 1
        })
    }
}
