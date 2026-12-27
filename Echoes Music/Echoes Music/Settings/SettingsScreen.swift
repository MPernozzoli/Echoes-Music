import MusicKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The pages behind Settings.
enum SettingsPage: String, Hashable {
    case memory, privacy, about, acknowledgements, report
}

/// Settings with their own navigation: a sheet on iPhone and iPad, the Settings window on the Mac.
struct SettingsRoot<Trailing: View>: View {
#if DEBUG
    @State private var path: [SettingsPage] = SampleScene.settingsPath
#else
    @State private var path: [SettingsPage] = []
#endif
    @ViewBuilder var trailing: Trailing

    var body: some View {
        NavigationStack(path: $path) {
            SettingsScreen()
                .toolbar { ToolbarItem(placement: .confirmationAction) { trailing } }
                .navigationDestination(for: SettingsPage.self) { page in
                    switch page {
                    case .memory: MemoryPage()
                    case .privacy: PrivacyPage()
                    case .about: AboutPage()
                    case .acknowledgements: AcknowledgementsPage()
                    case .report: ImprovementReportPage()
                    }
                }
        }
    }
}

/// A stock grouped form on `ground`, rows on `raised`.
struct SettingsScreen: View {
    @EnvironmentObject private var store: EchoesStore
    @EnvironmentObject private var player: PreviewPlayerStore
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsPaywall = false
    @State private var redeemsCode = false

    var body: some View {
        Form {
            requests
            cloud
            appleMusic
            Section {
                NavigationLink(value: SettingsPage.memory) { Text("What Echoes has learned") }
            } header: {
                Text("Memory")
            } footer: {
                Text("Your taste, as your moments, answers and listening show it. You can read it and clear it.")
            }
            Section("Appearance and language") {
                Picker("Theme", selection: Binding(
                    get: { store.userSettings.themePreference },
                    set: { value in Task { await store.updateTheme(value) } }
                )) {
                    ForEach(EchoesTheme.allCases) { Text($0.name).tag($0) }
                }
                Picker("Reply language", selection: Binding(
                    get: { store.userSettings.descriptionPreference },
                    set: { value in Task { await store.updateDescriptionLanguage(value) } }
                )) {
                    ForEach(DescriptionLanguage.allCases) { $0.name.tag($0) }
                }
            }
            Section {
                NavigationLink(value: SettingsPage.privacy) { Text("Privacy") }
                NavigationLink(value: SettingsPage.about) { Text("About") }
            }
        }
        .settingsForm()
        .navigationTitle("Settings")
#if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .sheet(isPresented: $showsPaywall) { PaywallSheet(request: PaywallRequest()) }
        .redeemsCodes(isPresented: $redeemsCode, purchases: store.purchases)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
#if DEBUG
            if SampleScene.isActive { return }
#endif
            await player.refreshAppleMusicStatus()
            store.refreshLibraryAnalysis()
        }
        .task { await store.purchases.loadProduct() }
    }

    // MARK: Requests

    @ViewBuilder private var requests: some View {
        let allowance = store.allowance
        let purchases = store.purchases
        if allowance.isUnlimited {
            Section("Requests") {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unlimited requests")
                    if let date = purchases.purchaseDate {
                        Text("Purchased \(date.formatted(date: .long, time: .omitted))")
                            .font(.fact).foregroundStyle(.ink2)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        } else {
            Section {
                Text("Today: \(allowance.remaining) of \(allowance.limit) left").monospacedDigit()
                Button {
                    showsPaywall = true
                } label: {
                    if let price = purchases.displayPrice {
                        Text("Unlimited requests, \(price)")
                    } else {
                        Text("Unlimited requests")
                    }
                }
                Button("Restore purchases") { Task { await purchases.restore() } }
                    .disabled(purchases.isBusy)
                Button("I have a code") { redeemsCode = purchases.beginRedeeming() }
                    .disabled(purchases.isBusy)
            } header: {
                Text("Requests")
            } footer: {
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text("They renew at midnight.")
                    // The count is of requests read by Apple Intelligence: without it buying changes nothing here.
                    if IntelligenceStatus.current == .unsupported {
                        Text("Apple Intelligence isn’t available on this device, so the purchase wouldn’t change results here.")
                    }
                    switch purchases.activity {
                    case .nothingToRestore: Text("No purchase to restore with this Apple Account.")
                    case .failed: Text("The purchase didn’t go through. Try again.")
                    case .codeFailed: Text("The code didn’t go through. Try again.")
                    case .awaitingApproval: Text("Waiting for approval. It will unlock by itself.")
                    case .idle, .purchasing, .restoring, .redeeming: EmptyView()
                    }
                }
            }
        }
    }

    // MARK: iCloud

    private var cloud: some View {
        let summary = store.sync.status.summary
        return Section {
            HStack(spacing: Space.row) {
                Text(Self.line(summary))
                if summary == .updating {
                    Spacer(minLength: 0)
                    ProgressView().accessibilityHidden(true)
                }
            }
        } header: {
            Text(verbatim: "iCloud")
        } footer: {
            // Only where it is true: a build that keeps everything on the device promises no sync.
            if summary != .deviceOnly {
                Text("Moments, kept songs and plays sync in your private iCloud. No sign-up needed.")
            }
        }
    }

    /// A state is named only when a real event produced it.
    static func line(_ summary: SyncStatus.Summary) -> LocalizedStringResource {
        switch summary {
        case .updating: "Updating…"
        case .upToDate(let date): "Up to date at \(date.formatted(date: .omitted, time: .shortened))"
        case .waitingForFirstUpdate: "Waiting for the first update"
        case .noAccount: "iCloud is off. Moments stay on this device."
        case .restricted: "iCloud is restricted on this device."
        case .storageFull: "iCloud storage is full. New changes stay on this device."
        case .waitingForConnection: "Waiting for a connection. Nothing is lost."
        case .deviceOnly: "Moments stay on this device."
        }
    }

    // MARK: Apple Music

    private var appleMusic: some View {
        Section {
            switch player.appleAuthorizationStatus {
            case .authorized:
                LabeledContent {
                    Text("Connected")
                } label: {
                    Text(verbatim: "Apple Music")
                }
            case .notDetermined:
                Button("Allow access") { Task { await player.authorizeAppleMusic() } }
            case .restricted:
                Text("Apple Music access is restricted on this device.")
            case .denied:
                Button("Open Settings", action: openSystemSettings)
            @unknown default:
                Button("Open Settings", action: openSystemSettings)
            }
#if !os(macOS)
            // On the Mac, Apple Music lets no app write to the library: the switch would do nothing there.
            Toggle("Copy kept songs to an “Echoes” playlist", isOn: Binding(
                get: { store.userSettings.syncFavoritesEchoesPlaylist },
                set: { value in Task { await store.updateSyncFavoritesEchoesPlaylist(value) } }
            ))
#endif
        } header: {
            Text(verbatim: "Apple Music")
        } footer: {
            if player.appleAuthorizationStatus == .denied {
                Text("Echoes finds and plays songs on Apple Music. It needs your permission to do so.")
            }
        }
    }

    private func openSystemSettings() {
#if os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Media") { openURL(url) }
#else
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
#endif
    }
}

extension View {
    /// The look every Settings page shares.
    func settingsForm() -> some View {
        formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(Color.ground)
            .tint(.glow)
    }
}

extension EchoesTheme {
    var name: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

extension DescriptionLanguage {
    /// Languages are named in themselves; only "Automatic" follows the app's language.
    var name: Text {
        self == .auto ? Text("Automatic") : Text(verbatim: title)
    }
}
