import StoreKit
import SwiftUI

/// The one purchase. "Unlimited" is drawn by the trail, not explained: no checklist, no countdown,
/// and the free way out is on the same screen as the price.
struct PaywallSheet: View {
    @EnvironmentObject private var store: EchoesStore
    @Environment(\.purchase) private var purchase
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var redeemsCode = false
    let request: PaywallRequest

    private var purchases: PurchaseStore { store.purchases }
    private var margin: CGFloat { Space.page(sizeClass) }

    var body: some View {
        let done = purchases.isUnlimited
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.ink)
                        .frame(width: Space.target, height: Space.target)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .disabled(purchases.isBusy)
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, margin - Space.row)
            .padding(.top, Space.tight)

            // At accessibility sizes the actions scroll with the text, so neither covers the other.
            let scrolls = typeSize.isAccessibilitySize
            ScrollView {
                VStack(alignment: .leading, spacing: Space.section) {
                    if done { thanks } else { offer }
                    if scrolls {
                        if done { proceed } else { actions }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, margin)
                .padding(.top, Space.tight)
                .padding(.bottom, Space.section)
                .transition(.opacity)
            }
            .scrollBounceBehavior(.basedOnSize)

            if !scrolls {
                Group {
                    if done { proceed } else { actions }
                }
                .padding(.horizontal, margin)
                .padding(.bottom, Space.block)
                .transition(.opacity)
            }
        }
        .background(Color.ground)
        .animation(.echoes, value: done)
        .animation(.stage, value: purchases.activity)
        .sensoryFeedback(.success, trigger: done) { _, new in new }
        .interactiveDismissDisabled(purchases.isBusy)
        .redeemsCodes(isPresented: $redeemsCode, purchases: purchases)
        .presentationDetents([.large])
        .presentationBackground(Color.ground)
#if os(macOS)
        .frame(width: 480, height: 640)
#else
        .presentationSizing(.form)
#endif
        .task {
            purchases.clearMessage()
            await purchases.loadProduct()
        }
    }

    private func close() {
        store.paywall = nil
        dismiss()
    }

    // MARK: The offer

    private var offer: some View {
        VStack(alignment: .leading, spacing: 0) {
            EchoPhrase(text: String(localized: "Stop counting."), role: sizeClass == .compact ? .phraseL : .phraseXL,
                       trail: .full, copies: 8)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: Space.tight) {
                if store.allowance.remaining == 0 {
                    Text("Today’s \(store.allowance.limit) requests are used up. You’ll have \(store.allowance.limit) more tomorrow.")
                        .foregroundStyle(.ink)
                }
                Text("Echoes includes \(store.allowance.limit) requests a day. One purchase removes the limit.")
            }
            .font(.reading)
            .foregroundStyle(.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, Space.block)

            VStack(alignment: .leading, spacing: Space.hair) {
                switch purchases.productState {
                case .ready:
                    if let price = purchases.displayPrice {
                        Text("\(price), once").font(.title3.weight(.semibold)).foregroundStyle(.ink)
                    }
                case .loading:
                    // The price comes from the App Store. Until it does, no figure is shown.
                    EmptyView()
                case .unavailable:
                    Text("The price isn’t available right now.").font(.reading).foregroundStyle(.ink)
                    Button {
                        Task { await purchases.loadProduct() }
                    } label: {
                        Text("Try again").font(.action).foregroundStyle(.glow).frame(minHeight: Space.target).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                Text("No subscription. Works on iPhone, iPad and Mac with the same Apple Account.")
                    .font(.subheadline)
                    .foregroundStyle(.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, Space.section)

            if IntelligenceStatus.current == .unsupported {
                Text("Apple Intelligence isn’t available on this device, so the purchase wouldn’t change results here.")
                    .font(.subheadline)
                    .foregroundStyle(.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.block)
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 0) {
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, Space.row)
                    .transition(.opacity)
            }
            Button {
                Task { await purchases.buy { try await purchase($0) } }
            } label: {
                ZStack {
                    if purchases.activity == .purchasing {
                        ProgressView().tint(.onGlow)
                    } else if let price = purchases.displayPrice {
                        Text("Unlock for \(price)")
                    } else {
                        Text("Unlock")
                    }
                }
                .primaryLabel(enabled: purchases.productState == .ready)
            }
            .buttonStyle(.plain)
            .disabled(purchases.productState != .ready || purchases.isBusy || purchases.activity == .awaitingApproval)
            .accessibilityValue(purchases.activity == .purchasing ? Text("Purchasing") : Text(verbatim: ""))

            Button(action: close) {
                Text("Not now").font(.action).foregroundStyle(.ink)
                    .frame(maxWidth: .infinity, minHeight: max(Space.target, 44)).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(purchases.isBusy)
            .padding(.top, Space.hair)

            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: Space.tight))
            // The two ways in without paying, then the two pages: the four together don't fit an iPhone's width.
            layout {
                Button {
                    Task { await purchases.restore() }
                } label: {
                    link(purchases.activity == .restoring ? "Restoring…" : "Restore purchases")
                }
                .buttonStyle(.plain)
                .disabled(purchases.isBusy)
                if !typeSize.isAccessibilitySize { dot }
                Button {
                    redeemsCode = purchases.beginRedeeming()
                } label: {
                    link("I have a code")
                }
                .buttonStyle(.plain)
                .disabled(purchases.isBusy)
            }
            layout {
                Link(destination: EchoesLinks.terms) { link("Terms") }
                if !typeSize.isAccessibilitySize { dot }
                Link(destination: EchoesLinks.privacy) { link("Privacy") }
            }
        }
    }

    private var dot: some View {
        Text(verbatim: "·").font(.fact).foregroundStyle(.ink3).accessibilityHidden(true)
    }

    private func link(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.fact).foregroundStyle(.ink2).frame(minHeight: Space.target).contentShape(.rect)
    }

    private var message: LocalizedStringKey? {
        switch purchases.activity {
        case .awaitingApproval: "Waiting for approval. It will unlock by itself."
        case .failed: "The purchase didn’t go through. Try again."
        case .codeFailed: "The code didn’t go through. Try again."
        case .nothingToRestore: "No purchase to restore with this Apple Account."
        case .idle, .purchasing, .restoring, .redeeming: nil
        }
    }

    // MARK: After the purchase

    private var thanks: some View {
        EchoPhrase(text: String(localized: "Done. No limit."), role: .phraseL, trail: .rest)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var proceed: some View {
        Button {
            let waiting = request.pending != nil
            dismiss()
            Task {
                if waiting { await store.continueAfterPurchase() } else { store.paywall = nil }
            }
        } label: {
            Text(request.pending == nil ? "Continue" : "Send the request").primaryLabel(enabled: true)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.defaultAction)
    }
}

private extension View {
    /// The one primary action of a screen: a `glow` capsule.
    func primaryLabel(enabled: Bool) -> some View {
        font(.body.weight(.semibold))
            .foregroundStyle(enabled ? Color.onGlow : Color.ink3)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                if enabled {
                    Capsule().fill(Color.glow)
                } else {
                    Capsule().strokeBorder(Color.edge, lineWidth: 1)
                }
            }
            .contentShape(.capsule)
    }
}

extension View {
    /// Apple's sheet for offer codes. Attach it to a view that stays on screen when the purchase unlocks,
    /// and set `isPresented` to `purchases.beginRedeeming()`.
    func redeemsCodes(isPresented: Binding<Bool>, purchases: PurchaseStore) -> some View {
        modifier(CodeRedemption(isPresented: isPresented, purchases: purchases))
    }
}

private struct CodeRedemption: ViewModifier {
    @Binding var isPresented: Bool
    let purchases: PurchaseStore

    func body(content: Content) -> some View {
        sheet(content)
            .onChange(of: isPresented) { _, shown in if !shown { purchases.endRedeeming() } }
            .onDisappear { if isPresented { purchases.endRedeeming() } }
    }

    @ViewBuilder private func sheet(_ content: Content) -> some View {
        if #available(iOS 27, macOS 27, visionOS 27, *) {
            content.offerCodeRedemption(options: [], isPresented: $isPresented) { result in
                Task { await purchases.redeemed(result) }
            }
        } else {
            content.offerCodeRedemption(isPresented: $isPresented) { result in
                Task { await purchases.redemptionSheetClosed(result) }
            }
        }
    }
}
