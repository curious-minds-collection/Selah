import Foundation
import StoreKit

/// Single switch for all monetization.
/// `false`: every feature is unlocked, no StoreKit calls, no paywall or lock UI.
/// `true`: Supporter gating, purchase and Restore Purchases are active.
enum Monetization {
    static let paymentsEnabled = false
    static let supporterProductID = "app.selah.supporter"
}

@Observable @MainActor
final class EntitlementStore {
    private(set) var product: Product?
    private(set) var isSupporter = false
    private var updatesTask: Task<Void, Never>?

    func start() async {
        guard Monetization.paymentsEnabled else { return }
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let t) = update { await t.finish() }
                await self?.refresh()
            }
        }
        product = try? await Product.products(for: [Monetization.supporterProductID]).first
        await refresh()
    }

    func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Monetization.supporterProductID, t.revocationDate == nil {
                owned = true
            }
        }
        isSupporter = owned
    }

    /// Returns true on a completed purchase. Cancellations and failures are silent by design.
    @discardableResult
    func purchase() async -> Bool {
        guard Monetization.paymentsEnabled, let product,
              let result = try? await product.purchase(), case .success(let v) = result,
              case .verified(let t) = v else { return false }
        await t.finish()
        await refresh()
        return isSupporter
    }

    func restore() async {
        guard Monetization.paymentsEnabled else { return }
        try? await AppStore.sync()
        await refresh()
    }
}
