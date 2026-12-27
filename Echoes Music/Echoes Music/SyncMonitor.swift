import CloudKit
import CoreData
import Foundation
import Observation

/// What iCloud sync is really doing. Filled only by CloudKit's account status and by the events
/// of the mirroring store; nothing is assumed.
struct SyncStatus: Hashable {
    enum Account: String, Codable { case checking, available, noAccount, restricted, temporarilyUnavailable, unknown }
    enum Problem: String { case storageFull, network, other }
    enum Phase: Hashable { case setup, importing, exporting }

    /// One line for Settings, in order of importance.
    enum Summary: Hashable {
        case updating
        /// A sync really finished at this time.
        case upToDate(Date)
        /// iCloud is on, nothing has finished yet.
        case waitingForFirstUpdate
        case noAccount
        case restricted
        case storageFull
        /// Offline, or the last sync failed. Changes are safe on the device.
        case waitingForConnection
        /// This build keeps everything on the device (simulator, or a build signed without iCloud).
        case deviceOnly
    }

    var mirrors = true
    var account = Account.checking
    var lastSync: Date?
    private(set) var running: Set<Phase> = []
    private(set) var problems: [Phase: Problem] = [:]

    var isSyncing: Bool { !running.isEmpty }
    /// The most serious problem still open. A later success of the same kind closes it.
    var problem: Problem? {
        let open = Set(problems.values)
        return open.contains(.storageFull) ? .storageFull : open.contains(.network) ? .network : open.first
    }

    var summary: Summary {
        guard mirrors else { return .deviceOnly }
        switch account {
        case .noAccount: return .noAccount
        case .restricted: return .restricted
        case .checking, .available, .temporarilyUnavailable, .unknown: break
        }
        if isSyncing { return .updating }
        if problem == .storageFull { return .storageFull }
        if problem != nil || account == .temporarilyUnavailable { return .waitingForConnection }
        return lastSync.map(Summary.upToDate) ?? .waitingForFirstUpdate
    }

    mutating func began(_ phase: Phase) { running.insert(phase) }

    mutating func ended(_ phase: Phase, at date: Date, problem: Problem?) {
        running.remove(phase)
        problems[phase] = problem
        guard problem == nil else { return }
        problems[.setup] = nil
        // Setup only prepares the store: it moves no data.
        if phase != .setup { lastSync = max(lastSync ?? .distantPast, date) }
    }

    mutating func accountChanged(to account: Account) {
        if self.account != .checking, self.account != account { running = []; problems = [:] }
        self.account = account
        if account == .noAccount { lastSync = nil }
    }

    /// Looks inside partial and wrapped errors for the cause the user can act on.
    static func problem(_ error: Error) -> Problem {
        var queue = [error as NSError], found = Set<Problem>(), visited = 0
        while let next = queue.popLast(), visited < 200 {
            visited += 1
            if next.domain == CKErrorDomain {
                switch CKError.Code(rawValue: next.code) {
                case .quotaExceeded: found.insert(.storageFull)
                case .networkFailure, .networkUnavailable, .serviceUnavailable, .requestRateLimited, .zoneBusy: found.insert(.network)
                default: break
                }
            }
            if next.domain == NSURLErrorDomain { found.insert(.network) }
            queue += next.underlyingErrors.map { $0 as NSError }
            if let parts = next.userInfo[CKPartialErrorsByItemIDKey] as? [AnyHashable: Error] { queue += parts.values.map { $0 as NSError } }
        }
        return found.contains(.storageFull) ? .storageFull : found.contains(.network) ? .network : .other
    }
}

@MainActor @Observable
final class SyncMonitor {
    private static let lastSyncKey = "echoes.last-sync"
    private(set) var status: SyncStatus
    /// Called when an import has finished and when the store changed underneath the app.
    @ObservationIgnored var onRemoteChange: (() -> Void)?
    /// Called when the iCloud account is no longer the one the data on screen came from.
    @ObservationIgnored var onAccountChange: (() -> Void)?
    private static let accountKey = "echoes.sync-account"
    @ObservationIgnored private let container: CKContainer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var pending: Task<Void, Never>?

    /// `mirrors` false: the container must not even be created, CloudKit traps without the entitlement.
    init(mirrors: Bool, containerID: String) {
        container = mirrors ? CKContainer(identifier: containerID) : nil
        status = SyncStatus(mirrors: mirrors, lastSync: mirrors ? UserDefaults.standard.object(forKey: Self.lastSyncKey) as? Date : nil)
        let center = NotificationCenter.default
        // SwiftData turns this notification on for its stores; it covers every write, CloudKit imports included.
        observers.append(center.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.storeChanged() }
        })
        guard mirrors else { return }
        observers.append(center.addObserver(forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { return }
            MainActor.assumeIsolated { self?.apply(event) }
        })
        observers.append(center.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.accountNotified() }
        })
        observers.append(center.addObserver(forName: .NSUbiquityIdentityDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.accountNotified() }
        })
        // At launch the state is read from the store, so a change made while the app was closed needs nothing more.
        _ = accountSwitched()
        refreshAccount()
    }

    private func accountNotified() {
        if accountSwitched() { onAccountChange?() }
        refreshAccount()
    }

    /// True, once, when the iCloud account differs from the one seen last: another account, signed
    /// out, or signed in. Read from the system's identity token, which needs no network.
    func accountSwitched() -> Bool {
        guard status.mirrors else { return false }
        let token = FileManager.default.ubiquityIdentityToken
            .flatMap { try? NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: false) } ?? Data()
        let known = UserDefaults.standard.data(forKey: Self.accountKey)
        if known != token { UserDefaults.standard.set(token, forKey: Self.accountKey) }
        return known != nil && known != token
    }

#if DEBUG
    /// Sample data (`--ui-sync`): shows a state without iCloud.
    func loadSample(_ status: SyncStatus) { self.status = status }
#endif

    func refreshAccount() {
        guard let container else { return }
        Task {
            let account: SyncStatus.Account
            switch try? await container.accountStatus() {
            case .available: account = .available
            case .noAccount: account = .noAccount
            case .restricted: account = .restricted
            case .temporarilyUnavailable: account = .temporarilyUnavailable
            default: account = .unknown
            }
            status.accountChanged(to: account)
            remember()
        }
    }

    private func apply(_ event: NSPersistentCloudKitContainer.Event) {
        let phase: SyncStatus.Phase
        switch event.type {
        case .setup: phase = .setup
        case .import: phase = .importing
        case .export: phase = .exporting
        @unknown default: return
        }
        guard let end = event.endDate else { status.began(phase); return }
        let problem: SyncStatus.Problem? = event.succeeded ? nil : event.error.map(SyncStatus.problem) ?? .other
        status.ended(phase, at: end, problem: problem)
        remember()
        if phase == .importing, event.succeeded { storeChanged() }
    }

    private func remember() {
        if let date = status.lastSync { UserDefaults.standard.set(date, forKey: Self.lastSyncKey) }
        else { UserDefaults.standard.removeObject(forKey: Self.lastSyncKey) }
    }

    /// Imports arrive in bursts: one refresh after they settle.
    private func storeChanged() {
        guard pending == nil else { return }
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self else { return }
            self.pending = nil
            self.onRemoteChange?()
        }
    }
}
