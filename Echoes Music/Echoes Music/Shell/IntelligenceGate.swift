import FoundationModels
import SwiftUI

/// Echoes needs Apple Intelligence. Without it the app is not shown: a full page says why,
/// and leaves by itself as soon as the model is there.
struct IntelligenceGate<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.scenePhase) private var scenePhase
    @State private var status = IntelligenceStatus.current

    var body: some View {
        Group {
            if status == .available {
                content
            } else {
                IntelligenceRequiredPage(status: status)
            }
        }
        // Back from Settings.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { status = IntelligenceStatus.current }
        }
        // The model can finish downloading, or be turned on beside the window, while the page is up.
        .task(id: status) {
            while status != .available {
                guard (try? await Task.sleep(for: .seconds(2))) != nil else { return }
                status = IntelligenceStatus.current
            }
        }
    }
}

struct IntelligenceRequiredPage: View {
    let status: IntelligenceStatus
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                Text(title)
                    .display(.phraseL)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(.reading)
                    .foregroundStyle(.ink2)
                if status == .notEnabled {
                    Text(IntelligenceStatus.path)
                        .font(.reading.weight(.semibold))
                        .foregroundStyle(.ink)
                    Button("Open Settings", action: openSettings)
                        .buttonStyle(.borderedProminent)
                        .tint(.glow)
                        .foregroundStyle(.onGlow)
                        .controlSize(.large)
                        .padding(.top, Space.tight)
                }
                if status == .preparing {
                    ProgressView()
                        .padding(.top, Space.tight)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 480, alignment: .leading)
            .padding(Space.page(sizeClass))
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center) { length, _ in length }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.ground.ignoresSafeArea())
    }

    private var title: LocalizedStringResource {
        switch status {
        case .notEnabled: "Turn on Apple Intelligence"
        case .preparing: "Apple Intelligence is getting ready"
        case .available, .unsupported: "Echoes can’t run on this device"
        }
    }

    private var message: LocalizedStringResource {
        switch status {
        case .notEnabled: "I need it to understand your moment. Turn it on, then come back: I’ll be here."
        case .preparing: "Your device is still downloading what it needs. I’ll open by myself as soon as it’s done."
        case .available, .unsupported: "Echoes needs Apple Intelligence, and this device doesn’t support it. You can use it on a compatible iPhone, iPad, Mac or Apple Vision Pro."
        }
    }

    /// iOS has no public link to the Apple Intelligence page: this opens Settings, the line above says where to go.
    private func openSettings() {
#if os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension") { openURL(url) }
#else
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
#endif
    }
}
