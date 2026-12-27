import SwiftUI

/// The accurate account of where words, photos and listening go. Update it whenever the code changes.
struct PrivacyPage: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.section) {
                Text("Your words stay yours.")
                    .display(.phraseL)
                    .foregroundStyle(.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                group("On this device",
                      "Interpreting what you write and reading photos. Photos never leave the device.",
                      "Your Apple Music library is read here too and, unless you turn it off in Memory, what you play and what Apple Music recommends to you. It is reduced to artists, genres, years and play counts.")

                group("What is sent to find music",
                      "To Apple Music: artist names, titles and keywords drawn from your request.",
                      "To LRCLIB, a lyrics archive: titles, artists and keywords, when lyrics need checking.",
                      "When a song’s subject stays uncertain, the theme, any setting and short song summaries may go through Apple Private Cloud Compute.")

                group("In your private iCloud",
                      "Moments, kept songs, plays and what Echoes has learned about your taste, library and listening history included. They sync between your devices and are never sent to analytics.")

                VStack(alignment: .leading, spacing: Space.row) {
                    Text("Only if you choose").font(.headline).foregroundStyle(.ink).accessibilityAddTraits(.isHeader)
                    Toggle("Share usage and crash reports", isOn: Binding(
                        get: { store.metrics.enabled },
                        set: { store.metrics.setEnabled($0) }
                    ))
                    .tint(.glow)
                    .foregroundStyle(.ink)
                    Text("Sends counts by category to Echoes’ server at Supabase: kinds of request, whether Apple Intelligence was used, timing, plays, kept songs and answers. Crash reports with technical identifiers go to Firebase Crashlytics. Never your words, photos, songs or artists. Turning it off stops new uploads and clears the counters on this device.")
                        .font(.fact)
                        .foregroundStyle(.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Space.page(sizeClass))
            .padding(.top, Space.block)
            .padding(.bottom, Space.turnGap)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.ground)
        .navigationTitle("Privacy")
#if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
    }

    private func group(_ title: LocalizedStringKey, _ lines: LocalizedStringKey...) -> some View {
        VStack(alignment: .leading, spacing: Space.tight) {
            Text(title).font(.headline).foregroundStyle(.ink).accessibilityAddTraits(.isHeader)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.reading)
                    .foregroundStyle(.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
