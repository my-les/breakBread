import Foundation

/// Snapshot of a live split that friends can claim items against via a shared link.
/// Encoded into a URL for the companion claim surface (see Docs/GUEST_CLAIM.md).
struct GuestClaimSession: Codable, Hashable, Identifiable {
    var id: UUID
    var createdAt: Date
    var restaurantName: String?
    var members: [GuestClaimMember]
    var items: [GuestClaimItem]
    var subtotal: Double
    var tax: Double
    var tipPercent: Double

    struct GuestClaimMember: Codable, Hashable, Identifiable {
        var id: UUID
        var name: String
        var isHost: Bool
    }

    struct GuestClaimItem: Codable, Hashable, Identifiable {
        var id: UUID
        var name: String
        var quantity: Int
        var price: Double
        /// Member IDs → units claimed. Guests mutate this on the claim surface.
        var unitAssignments: [UUID: Int]
    }

    init(from vm: SplitFlowViewModel) {
        id = UUID()
        createdAt = .now
        restaurantName = vm.restaurant?.name
        members = vm.members.map {
            GuestClaimMember(id: $0.id, name: $0.name, isHost: $0.isCurrentUser)
        }
        items = vm.lineItems.map {
            GuestClaimItem(
                id: $0.id,
                name: $0.name,
                quantity: $0.quantity,
                price: $0.price,
                unitAssignments: $0.unitAssignments
            )
        }
        subtotal = vm.subtotal
        tax = vm.tax
        tipPercent = vm.tipPercent
    }
}

enum GuestClaimURLBuilder {
    /// Default companion origin — Myles can point this at ysdwysd.com without paid infra.
    static var companionOrigin: String {
        AppConfig.guestClaimCompanionOrigin ?? "https://ysdwysd.com"
    }

    static func claimURL(for session: GuestClaimSession) -> URL? {
        guard let data = try? JSONEncoder().encode(session),
              let encoded = data.base64URLEncodedString() else { return nil }
        var components = URLComponents(string: "\(companionOrigin)/claim")
        components?.fragment = encoded
        return components?.url
    }

    /// Custom URL scheme for opening a claim payload in-app when the guest has breakbread installed.
    static func appSchemeURL(for session: GuestClaimSession) -> URL? {
        guard let data = try? JSONEncoder().encode(session),
              let encoded = data.base64URLEncodedString() else { return nil }
        return URL(string: "breakbread://claim#\(encoded)")
    }

    static func decode(fragmentOrPayload: String) -> GuestClaimSession? {
        guard let data = Data(base64URLEncoded: fragmentOrPayload) else { return nil }
        return try? JSONDecoder().decode(GuestClaimSession.self, from: data)
    }
}

private extension Data {
    func base64URLEncodedString() -> String? {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64URLEncoded string: String) {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64.append(String(repeating: "=", count: 4 - remainder))
        }
        self.init(base64Encoded: base64)
    }
}
