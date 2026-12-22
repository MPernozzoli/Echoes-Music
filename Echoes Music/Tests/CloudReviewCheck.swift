import Foundation
import FoundationModels

@main struct CloudReviewCheck {
    @MainActor static func main() async throws {
        let local = [2, 1]
        let reviewer = CloudReview()
        for state in [CloudReview.Access.unavailable, .nearLimit, .exhausted] {
            let result = try await reviewer.choose(local: local, confident: false, count: 3, access: { state }) {
                fatalError("Unexpected remote request")
            }
            precondition(result == local)
        }
        for (confident, count) in [(true, 3), (false, 0)] {
            let result = try await reviewer.choose(local: local, confident: confident, count: count,
                access: { fatalError("Unexpected quota lookup") }) { fatalError() }
            precondition(result == local)
        }
        for rows in [[], [0], [4], [1, 1], [3, 1]] {
            let result = try await reviewer.choose(local: local, confident: false, count: 3, access: { .available }) { rows }
            precondition(result == (rows == [3, 1] ? rows : local))
        }
        for rows in [[Int](), [1]] {
            let trace = ModelTrace()
            precondition(trace.category == "Catalog")
            trace.local = true
            precondition(trace.category == "Local")
            _ = try await ModelTrace.$current.withValue(trace) {
                try await reviewer.choose(local: local, confident: false, count: 3, access: { .available }) {
                    ModelTrace.current?.cloud = true
                    return rows
                }
            }
            precondition(trace.category == (rows.isEmpty ? "Cloud fallback" : "Local + Cloud"))
            precondition(ModelTrace.current == nil)
        }
        var failures: [Error] = [URLError(.notConnectedToInternet)]
        if #available(macOS 27, *) {
            failures.append(PrivateCloudComputeLanguageModel.Error.quotaLimitReached(.init(resetDate: nil, debugDescription: "test")))
            failures.append(LanguageModelError.rateLimited(.init(resetDate: Date().addingTimeInterval(90), debugDescription: "test")))
        }
        for failure in failures {
            let service = CloudReview()
            let result = try await service.choose(local: local, confident: false, count: 3, access: { .available }) { throw failure }
            precondition(result == local)
            let retry = try await service.choose(local: local, confident: false, count: 3, access: { .available }) {
                fatalError("Cooldown ignored")
            }
            precondition(retry == local)
        }
        let result = try await reviewer.choose(local: local, confident: false, count: 3, access: { .available }, operation: {
            try await Task.sleep(for: .seconds(1))
            return [3]
        }, timeout: .milliseconds(5))
        precondition(result == local)
        let task = Task {
            try await CloudReview().choose(local: local, confident: false, count: 3, access: { .available }) { [3] }
        }
        task.cancel()
        do {
            _ = try await task.value
            fatalError("Cancellation ignored")
        } catch is CancellationError {}
        print("Cloud review routing and fallback passed")
    }
}
