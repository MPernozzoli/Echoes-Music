import SwiftUI

/// Version, acknowledgements and the links out.
struct AboutPage: View {
    @EnvironmentObject private var store: EchoesStore

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? short : "\(short) (\(build))"
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Version", value: version)
                NavigationLink(value: SettingsPage.acknowledgements) { Text("Acknowledgements") }
            }
            Section {
                Link(destination: EchoesLinks.support) { Text("Support") }
                Link(destination: EchoesLinks.privacy) { Text("Privacy policy") }
                Link(destination: EchoesLinks.terms) { Text("Terms") }
            }
            if store.metrics.enabled {
                Section {
                    NavigationLink(value: SettingsPage.report) { Text("Improvement report") }
                } footer: {
                    Text("The counts this device has shared since usage reports were turned on.")
                }
            }
        }
        .settingsForm()
        .foregroundStyle(.ink)
        .navigationTitle("About")
#if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
    }
}

enum EchoesLinks {
    static let support = URL(string: "https://echoesmusic.it/support")!
    static let privacy = URL(string: "https://echoesmusic.it/privacy")!
    static let terms = URL(string: "https://echoesmusic.it/terms")!
    static let lrclib = URL(string: "https://lrclib.net")!
}

struct AcknowledgementsPage: View {
    @Environment(\.horizontalSizeClass) private var sizeClass

    private static let licence: String = {
        guard let url = Bundle.main.url(forResource: "BricolageGrotesque-OFL", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        // The file is wrapped at 80 columns; paragraphs are rejoined so they follow the page's width.
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: "\n\n")
            .map { paragraph in
                paragraph.split(separator: "\n")
                    .map { $0.hasPrefix("---") ? "" : $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
            }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.section) {
                VStack(alignment: .leading, spacing: Space.tight) {
                    Text(verbatim: "LRCLIB").font(.headline).foregroundStyle(.ink).accessibilityAddTraits(.isHeader)
                    Text("Lyrics are checked against LRCLIB, a free and open lyrics archive.")
                        .font(.reading).foregroundStyle(.ink2)
                    Link(destination: EchoesLinks.lrclib) {
                        Text(verbatim: "lrclib.net").font(.action).frame(minHeight: Space.target)
                    }
                    .tint(.ink)
                }
                VStack(alignment: .leading, spacing: Space.tight) {
                    Text(verbatim: "Bricolage Grotesque").font(.headline).foregroundStyle(.ink).accessibilityAddTraits(.isHeader)
                    Text("The typeface of your words, used under the SIL Open Font License 1.1.")
                        .font(.reading).foregroundStyle(.ink2)
                    // The licence is a legal text in English; it is shown as published.
                    Text(verbatim: Self.licence)
                        .font(.fact)
                        .foregroundStyle(.ink2)
                        .textSelection(.enabled)
                        .environment(\.locale, Locale(identifier: "en"))
                        .padding(.top, Space.tight)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Space.page(sizeClass))
            .padding(.top, Space.block)
            .padding(.bottom, Space.turnGap)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.ground)
        .navigationTitle("Acknowledgements")
#if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
    }
}

struct ImprovementReportPage: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let report = store.metrics.report
        ScrollView {
            Group {
                if report.isEmpty {
                    Text("No activity yet.").font(.reading)
                } else {
                    Text(verbatim: report).font(.fact).monospacedDigit().textSelection(.enabled)
                }
            }
            .foregroundStyle(.ink2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Space.page(sizeClass))
            .padding(.vertical, Space.block)
        }
        .background(Color.ground)
        .navigationTitle("Improvement report")
        .toolbar {
            ShareLink(item: report).disabled(report.isEmpty)
        }
    }
}
