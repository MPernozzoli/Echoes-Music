import Foundation
import Observation

/// Interpreted requests per local day. Pure: storage and iCloud are in `RequestAllowance`.
struct AllowanceLedger: Codable, Hashable {
    /// Free requests interpreted by Apple Intelligence, per day.
    static let limit = 10
    private static let daysKept = 7

    /// Local calendar day ("2026-12-26") to requests counted on it.
    private(set) var days: [String: Int] = [:]

    init(days: [String: Int] = [:]) { self.days = days.filter { $0.value > 0 } }

    /// Only a request the model read and that brought songs. Exact lookups and keyword
    /// matches are free; failed, empty and stopped requests never get here.
    static func counts(_ ordering: ResultOrdering?, songs: Int) -> Bool {
        guard songs > 0 else { return false }
        // `.metadata`: interpreted, with the order taken from catalog data.
        return ordering == .intelligence || ordering == .metadata
    }

    private static func gregorian(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    static func day(_ date: Date, zone: TimeZone = .current) -> String {
        let parts = gregorian(zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The next local midnight.
    static func reset(after date: Date, zone: TimeZone = .current) -> Date {
        let calendar = gregorian(zone)
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)).map(calendar.startOfDay) ?? date
    }

    func used(on date: Date, zone: TimeZone = .current) -> Int { days[Self.day(date, zone: zone)] ?? 0 }
    func remaining(on date: Date, zone: TimeZone = .current) -> Int { max(0, Self.limit - used(on: date, zone: zone)) }

    mutating func record(on date: Date, zone: TimeZone = .current) {
        days[Self.day(date, zone: zone), default: 0] += 1
        trim()
    }

    /// Per day, the higher count of two devices.
    func merged(with other: AllowanceLedger) -> AllowanceLedger {
        var merged = AllowanceLedger(days: days.merging(other.days) { max($0, $1) })
        merged.trim()
        return merged
    }

    private mutating func trim() {
        for day in days.keys.sorted().dropLast(Self.daysKept) { days[day] = nil }
    }
}

struct AllowanceStatus: Hashable {
    let limit: Int
    let used: Int
    let isUnlimited: Bool
    /// The next local midnight, when the free requests renew.
    let resetsAt: Date

    /// Free requests left today. Meaningless, and not to be shown, when unlimited.
    var remaining: Int { max(0, limit - used) }
    var canInterpret: Bool { isUnlimited || remaining > 0 }
}

/// Today's count, stored on the device and merged across the user's devices through iCloud key-value storage.
@MainActor @Observable
final class RequestAllowance {
    private static let key = "echoes.allowance"
    private(set) var ledger: AllowanceLedger
    /// Moves at midnight and on return to the app, so views showing the count refresh.
    private var today: String
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cloud: NSUbiquitousKeyValueStore?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(defaults: UserDefaults = .standard, cloud: NSUbiquitousKeyValueStore? = .default) {
        self.defaults = defaults
        self.cloud = cloud
        ledger = AllowanceLedger(days: defaults.dictionary(forKey: Self.key) as? [String: Int] ?? [:])
        today = AllowanceLedger.day(Date())
        let center = NotificationCenter.default
        if let cloud {
            observers.append(center.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                                object: cloud, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.merge() }
            })
            cloud.synchronize()
            merge()
        }
        observers.append(center.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        })
    }

    func status(isUnlimited: Bool, now: Date = Date()) -> AllowanceStatus {
        _ = today
        return AllowanceStatus(limit: AllowanceLedger.limit, used: ledger.used(on: now), isUnlimited: isUnlimited,
                               resetsAt: AllowanceLedger.reset(after: now))
    }

    func record(now: Date = Date()) {
        ledger.record(on: now)
        save()
    }

    func refresh() {
        let day = AllowanceLedger.day(Date())
        if day != today { today = day }
        cloud?.synchronize()
        merge()
    }

    private func merge() {
        guard let cloud else { return }
        let remote = AllowanceLedger(days: cloud.dictionary(forKey: Self.key) as? [String: Int] ?? [:])
        let merged = ledger.merged(with: remote)
        if merged != ledger { ledger = merged }
        if merged != remote || defaults.dictionary(forKey: Self.key) as? [String: Int] != merged.days { save() }
    }

    private func save() {
        defaults.set(ledger.days, forKey: Self.key)
        // Another device may have written since the last notification: never lower its count.
        let remote = AllowanceLedger(days: cloud?.dictionary(forKey: Self.key) as? [String: Int] ?? [:])
        let merged = ledger.merged(with: remote)
        if merged != remote { cloud?.set(merged.days, forKey: Self.key) }
    }
}
