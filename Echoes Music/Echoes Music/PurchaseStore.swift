import Foundation
import Observation
import StoreKit

/// The one-time purchase that removes the daily allowance.
@MainActor @Observable
final class PurchaseStore {
    static let productID = "it.pernozzoli.Echoes-Music.unlimited"

    enum ProductState: Equatable { case loading, ready, unavailable }

    /// What the paywall shows below the button.
    enum Activity: Equatable {
        case idle
        case purchasing
        case restoring
        /// Apple's sheet for offer codes is open.
        case redeeming
        /// Ask to Buy, or a bank confirmation. It unlocks by itself.
        case awaitingApproval
        case failed
        case codeFailed
        case nothingToRestore
    }

    private(set) var productState = ProductState.loading
    private(set) var activity = Activity.idle
    /// When unlimited requests were bought. Nil without a purchase, or after a refund.
    private(set) var purchaseDate: Date?
    private var product: Product?
    @ObservationIgnored private var updates: Task<Void, Never>?

    var isUnlimited: Bool {
#if DEBUG
        if !isSample, !Self.keepsLimit { return true }
#endif
        return purchaseDate != nil
    }
    /// Localised price from the App Store. Nil until loaded: never show another figure.
    var displayPrice: String? {
#if DEBUG
        if let samplePrice { return samplePrice }
#endif
        return product?.displayPrice
    }
    var isBusy: Bool { activity == .purchasing || activity == .restoring || activity == .redeeming }

    /// Starts listening for purchases made elsewhere, approvals and refunds.
    func start() {
        guard updates == nil else { return }
        // Listening comes first: a purchase approved or refunded while the entitlement and the
        // product are still loading must not be missed.
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await self?.accept(transaction)
                } else {
                    await self?.refreshEntitlement()
                }
            }
        }
        Task { [weak self] in
            await self?.refreshEntitlement()
            await self?.loadProduct()
        }
    }

#if DEBUG
    /// A build made from Xcode has no daily limit. `--with-limit` brings back the limit and the paywall,
    /// to test the purchase. None of this is compiled in Release.
    private static let keepsLimit = CommandLine.arguments.contains("--with-limit")
    private var samplePrice: String?
    private var isSample = false

    /// Sample data (`--ui-store loading|unavailable|purchasing|restoring|pending|failed|badcode|nothing|purchased`): a state without the App Store.
    func loadSample(_ name: String?) {
        isSample = true
        productState = name == "loading" ? .loading : name == "unavailable" ? .unavailable : .ready
        samplePrice = productState == .ready ? (Locale.current.language.languageCode?.identifier == "it" ? "4,99 €" : "€4.99") : nil
        switch name {
        case "purchasing": activity = .purchasing
        case "restoring": activity = .restoring
        case "pending": activity = .awaitingApproval
        case "failed": activity = .failed
        case "badcode": activity = .codeFailed
        case "nothing": activity = .nothingToRestore
        case "purchased": purchaseDate = Date()
        default: break
        }
    }
#endif

    func loadProduct() async {
#if DEBUG
        if isSample { return }
#endif
        guard product == nil else { return }
        productState = .loading
        product = try? await Product.products(for: [Self.productID]).first
        productState = product == nil ? .unavailable : .ready
    }

    /// Reads the purchase from StoreKit, which also answers offline.
    func refreshEntitlement() async {
        var date: Date?
        for await entitlement in Transaction.currentEntitlements(for: Self.productID) {
            if case .verified(let transaction) = entitlement, transaction.revocationDate == nil {
                date = min(date ?? .distantFuture, transaction.originalPurchaseDate)
            }
        }
        purchaseDate = date
        if date != nil { activity = .idle }
    }

    /// Finishes a verified transaction and unlocks, however it was made: here, with a code, or elsewhere.
    private func accept(_ transaction: Transaction) async {
        await transaction.finish()
        await refreshEntitlement()
        // The entitlement list can lag behind the transaction just verified.
        if purchaseDate == nil, transaction.productID == Self.productID, transaction.revocationDate == nil {
            purchaseDate = transaction.originalPurchaseDate
            activity = .idle
        }
    }

    /// Pass SwiftUI's `@Environment(\.purchase)` action: it is the one form available on every platform.
    ///
    ///     await store.purchases.buy { try await purchase($0) }
    func buy(_ purchase: (Product) async throws -> Product.PurchaseResult) async {
#if DEBUG
        if isSample {
            // The sample shows the purchase going through, so the screen after it can be seen.
            activity = .purchasing
            try? await Task.sleep(for: .seconds(1))
            activity = .idle
            purchaseDate = Date()
            return
        }
#endif
        guard let product, !isBusy, !isUnlimited else { return }
        activity = .purchasing
        do {
            switch try await purchase(product) {
            case .success(.verified(let transaction)):
                await accept(transaction)
                activity = .idle
            case .success(.unverified): activity = .failed
            case .pending: activity = .awaitingApproval
            case .userCancelled: activity = .idle
            @unknown default: activity = .failed
            }
        } catch StoreKitError.userCancelled {
            activity = .idle
        } catch {
            activity = .failed
        }
    }

    func restore() async {
#if DEBUG
        if isSample { activity = .nothingToRestore; return }
#endif
        guard !isBusy else { return }
        activity = .restoring
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            activity = isUnlimited ? .idle : .nothingToRestore
        } catch StoreKitError.userCancelled {
            activity = .idle
        } catch {
            activity = .failed
        }
    }

    // MARK: Offer codes

    /// Whether Apple's sheet may open now. One at a time: on the Mac the paywall and Settings are two windows.
    func beginRedeeming() -> Bool {
#if DEBUG
        if isSample { purchaseDate = Date(); return false }
#endif
        guard !isBusy, !isUnlimited else { return false }
        activity = .redeeming
        return true
    }

    /// The sheet is gone. Its result, if there is one, comes separately.
    func endRedeeming() {
        if activity == .redeeming { activity = .idle }
    }

    /// The result of a redemption, with its transaction.
    func redeemed(_ result: Result<VerificationResult<Transaction>, any Error>) async {
        switch result {
        case .success(.verified(let transaction)):
            await accept(transaction)
            endRedeeming()
        case .success(.unverified): redeemingFailed(nil)
        case .failure(let error): redeemingFailed(error)
        }
    }

    /// Before the 27 systems the result is only about the sheet: success doesn't mean that a code was redeemed.
    /// The transaction comes through `Transaction.updates`; reading the latest one here only makes it sooner.
    func redemptionSheetClosed(_ result: Result<Void, any Error>) async {
        switch result {
        case .success:
            if case .verified(let transaction) = await Transaction.latest(for: Self.productID) { await accept(transaction) }
            endRedeeming()
        case .failure(let error): redeemingFailed(error)
        }
    }

    private func redeemingFailed(_ error: (any Error)?) {
        if case StoreKitError.userCancelled? = error { return endRedeeming() }
        if error is CancellationError { return endRedeeming() }
        // The transaction may have arrived by the other way in the meantime.
        activity = isUnlimited ? .idle : .codeFailed
    }

    /// Clears a finished message when the paywall opens again. A pending approval stays.
    func clearMessage() {
#if DEBUG
        if isSample { return }
#endif
        if activity == .failed || activity == .codeFailed || activity == .nothingToRestore { activity = .idle }
    }
}
