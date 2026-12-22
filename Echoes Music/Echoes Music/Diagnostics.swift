import Foundation
import FirebaseCore
import FirebaseCrashlytics

@MainActor
final class Diagnostics {
    static let shared = Diagnostics()
    private var session: URLSession?

    func configure(_ enabled: Bool, startup: Bool = false) {
        session?.invalidateAndCancel()
        session = nil
        guard enabled else {
            if FirebaseApp.app() != nil { Crashlytics.crashlytics().deleteUnsentReports() }
            return
        }
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.timeoutIntervalForResource = 10
        config.httpAdditionalHeaders = ["User-Agent": "Echoes"]
        session = URLSession(configuration: config)
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        // Automatic reporting stays disabled even across launches.
        if startup { Crashlytics.crashlytics().sendUnsentReports() }
        else { Crashlytics.crashlytics().deleteUnsentReports() }
    }

    func send(_ fields: [String: Any]) {
        guard let session else { return }
        var body = fields
        #if os(macOS)
        body["os"] = "macOS"
        #elseif os(visionOS)
        body["os"] = "visionOS"
        #else
        body["os"] = "iOS"
        #endif
        body["version"] = 1
        var request = URLRequest(url: URL(string: "https://tagymkqywjlrqwduxvcw.supabase.co/functions/v1/echoes-ingest")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        session.dataTask(with: request) { _, _, _ in }.resume()
    }
}
