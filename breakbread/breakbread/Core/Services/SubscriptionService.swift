import SwiftUI

@Observable
class SubscriptionService {
    static let shared = SubscriptionService()

    /// Subscriptions are disabled for this build.
    var isSubscribed: Bool { false }

    func loadProducts() async { }
    func restorePurchases() async { }
    func listenForTransactions() async { }
}
