import MusicKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A request that brought nothing, in the place of the songs. Never an alert: the phrase stays
/// above it and the rest of the moment stays usable. Failed requests are not counted.
struct TurnProblem: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(\.openURL) private var openURL

    let failure: SearchFailure
    /// Dismisses the failure and puts the caret in the field, where the words still are.
    let onEdit: () -> Void
    let onRetry: () -> Void
    let onNewMoment: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.row) {
            Text(failure.kind.message)
                .font(.reading)
                .foregroundStyle(.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if failure.kind == .lyricsNeedIntelligence {
                IntelligenceNotice(status: IntelligenceStatus.current)
            }
            FlowLayout(spacing: Space.margin, lineSpacing: 0) {
                switch failure.kind {
                case .noResults, .modelFailed, .lyricsNeedIntelligence:
                    action("Edit", primary: true, onEdit)
                case .nothingNew:
                    action("Edit", primary: true, onEdit)
                    action("New moment", primary: false, onNewMoment)
                case .offline, .catalogUnavailable:
                    action("Try again", primary: true, onRetry)
                    action("Edit", primary: false, onEdit)
                case .musicNotAuthorised:
                    if player.appleAuthorizationStatus == .notDetermined {
                        action("Allow access", primary: true) {
                            Task {
                                await player.authorizeAppleMusic()
                                if player.appleIsAuthorized { onRetry() }
                            }
                        }
                    } else {
                        action("Open Settings", primary: true, openSettings)
                    }
                    action("Edit", primary: false, onEdit)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func action(_ title: LocalizedStringKey, primary: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title)
                .font(.action)
                .foregroundStyle(primary ? .glow : .ink)
                .frame(minHeight: Space.target)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func openSettings() {
#if os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Media") { openURL(url) }
#else
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
#endif
    }
}

/// Why requests are matched by keyword on this device right now, in one line.
struct IntelligenceNotice: View {
    let status: IntelligenceStatus
    @State private var showsPath = false

    var body: some View {
        if let line = status.line {
            VStack(alignment: .leading, spacing: 0) {
                Text(line)
                    .font(.fact)
                    .foregroundStyle(.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                if status == .notEnabled {
                    if showsPath {
                        Text(IntelligenceStatus.path)
                            .font(.fact)
                            .foregroundStyle(.ink)
                            .padding(.top, Space.tight)
                            .transition(.opacity)
                    } else {
                        Button {
                            withAnimation(.echoes) { showsPath = true }
                        } label: {
                            Text("How to turn it on")
                                .font(.action)
                                .foregroundStyle(.ink)
                                .frame(minHeight: Space.target)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
