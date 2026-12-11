import Foundation
import Combine

@MainActor
final class TrialService: ObservableObject {
    @Published var isSubscribed: Bool = false

    private var storeKitCancellable: AnyCancellable?

    private static let subscriptionKey = "subscription_status"

    init() {
        isSubscribed = UserDefaults.standard.bool(forKey: Self.subscriptionKey)
    }

    // Called after StoreKit purchase confirms entitlement.
    func grantSubscription() {
        isSubscribed = true
        UserDefaults.standard.set(true, forKey: Self.subscriptionKey)
    }

    // Sync subscription status from StoreKit entitlements.
    @MainActor
    func syncSubscriptionStatus(from storeKit: StoreKitManager) {
        // Keep the cached status until StoreKit has actually answered.
        guard storeKit.hasResolvedEntitlements else { return }
        let hasEntitlement = !storeKit.purchasedProductIDs.isEmpty
        isSubscribed = hasEntitlement
        UserDefaults.standard.set(hasEntitlement, forKey: Self.subscriptionKey)
    }

    /// Keeps subscription status current as StoreKit's entitlement fetch
    /// resolves (it starts empty and updates asynchronously after launch).
    func observeSubscriptionStatus(from storeKit: StoreKitManager) {
        storeKitCancellable = Publishers.CombineLatest(storeKit.$purchasedProductIDs, storeKit.$hasResolvedEntitlements)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncSubscriptionStatus(from: storeKit)
            }
    }

}
