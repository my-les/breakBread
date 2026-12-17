import Foundation
import SwiftData

@Model
class SavedSplit {
    @Attribute(.unique) var id: UUID
    var restaurantName: String?
    var restaurantPlaceId: String?
    var total: Double
    var tipPercent: Double
    var memberCount: Int
    var userShare: Double
    var createdAt: Date
    var lineItemsJSON: Data?
    var membersJSON: Data?
    var payerMemberID: UUID?
    var subtotal: Double = 0
    var tax: Double = 0
    var fees: Double = 0
    var requestStatusesJSON: Data?
    var memberTotalsJSON: Data?
    var preferredRequestMethod: String?
    /// Links this dinner to a saved party. Optional for safe migration of older splits.
    var partyID: UUID?

    init(
        id: UUID = UUID(),
        restaurantName: String? = nil,
        restaurantPlaceId: String? = nil,
        total: Double = 0,
        tipPercent: Double = 20,
        memberCount: Int = 1,
        userShare: Double = 0,
        createdAt: Date = .now,
        payerMemberID: UUID? = nil,
        subtotal: Double = 0,
        tax: Double = 0,
        fees: Double = 0,
        preferredRequestMethod: String? = nil,
        partyID: UUID? = nil
    ) {
        self.id = id
        self.restaurantName = restaurantName
        self.restaurantPlaceId = restaurantPlaceId
        self.total = total
        self.tipPercent = tipPercent
        self.memberCount = memberCount
        self.userShare = userShare
        self.createdAt = createdAt
        self.payerMemberID = payerMemberID
        self.subtotal = subtotal
        self.tax = tax
        self.fees = fees
        self.preferredRequestMethod = preferredRequestMethod
        self.partyID = partyID
    }

    /// Unpaid amount still owed to the payer on this dinner.
    func openBalanceAmount() -> Double {
        let totals = getMemberTotals()
        let statuses = getRequestStatuses()
        return totals.reduce(0.0) { partial, entry in
            statuses[entry.key] == .paid ? partial : partial + entry.value
        }
    }

    func setLineItems(_ items: [LineItem]) {
        lineItemsJSON = try? JSONEncoder().encode(items)
    }

    func getLineItems() -> [LineItem] {
        guard let data = lineItemsJSON else { return [] }
        return (try? JSONDecoder().decode([LineItem].self, from: data)) ?? []
    }

    func setMembers(_ members: [PartyMember]) {
        membersJSON = try? JSONEncoder().encode(members)
    }

    func getMembers() -> [PartyMember] {
        guard let data = membersJSON else { return [] }
        return (try? JSONDecoder().decode([PartyMember].self, from: data)) ?? []
    }

    func setRequestStatuses(_ statuses: [UUID: PaymentRequestStatus]) {
        let raw = Dictionary(uniqueKeysWithValues: statuses.map { ($0.key.uuidString, $0.value.rawValue) })
        requestStatusesJSON = try? JSONEncoder().encode(raw)
    }

    func getRequestStatuses() -> [UUID: PaymentRequestStatus] {
        guard let data = requestStatusesJSON,
              let raw = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        var result: [UUID: PaymentRequestStatus] = [:]
        for (key, value) in raw {
            guard let id = UUID(uuidString: key),
                  let status = PaymentRequestStatus(rawValue: value) else { continue }
            result[id] = status
        }
        return result
    }

    func setMemberTotals(_ totals: [UUID: Double]) {
        let raw = Dictionary(uniqueKeysWithValues: totals.map { ($0.key.uuidString, $0.value) })
        memberTotalsJSON = try? JSONEncoder().encode(raw)
    }

    func getMemberTotals() -> [UUID: Double] {
        guard let data = memberTotalsJSON,
              let raw = try? JSONDecoder().decode([String: Double].self, from: data) else { return [:] }
        var result: [UUID: Double] = [:]
        for (key, value) in raw {
            if let id = UUID(uuidString: key) {
                result[id] = value
            }
        }
        return result
    }

    func hasPendingSettlements() -> Bool {
        let totals = getMemberTotals()
        guard !totals.isEmpty else { return false }
        let statuses = getRequestStatuses()
        return totals.keys.contains { statuses[$0] != .paid }
    }

    func settledRecipientCount() -> (settled: Int, total: Int) {
        let totals = getMemberTotals()
        guard !totals.isEmpty else { return (0, 0) }
        let statuses = getRequestStatuses()
        let settled = totals.keys.filter { statuses[$0] == .paid }.count
        return (settled, totals.count)
    }
}

@Model
class SavedParty {
    @Attribute(.unique) var id: UUID
    var name: String
    var membersJSON: Data?
    var createdAt: Date
    var lastUsed: Date

    init(id: UUID = UUID(), name: String = "", createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.lastUsed = createdAt
    }

    func setMembers(_ members: [PartyMember]) {
        membersJSON = try? JSONEncoder().encode(members)
    }

    func getMembers() -> [PartyMember] {
        guard let data = membersJSON else { return [] }
        return (try? JSONDecoder().decode([PartyMember].self, from: data)) ?? []
    }
}

@Model
class CrowdsourcedMenuItem {
    var placeId: String
    var restaurantName: String
    var itemName: String
    var price: Double
    var timesOrdered: Int
    var lastSeen: Date

    init(placeId: String, restaurantName: String, itemName: String, price: Double) {
        self.placeId = placeId
        self.restaurantName = restaurantName
        self.itemName = itemName
        self.price = price
        self.timesOrdered = 1
        self.lastSeen = .now
    }
}

@Model
class FavoriteRestaurant {
    @Attribute(.unique) var placeId: String
    var name: String
    var address: String
    var category: String
    var priceLevel: Int
    var rating: Double
    var addedAt: Date

    init(restaurant: Restaurant) {
        self.placeId = restaurant.id
        self.name = restaurant.name
        self.address = restaurant.address
        self.category = restaurant.category
        self.priceLevel = restaurant.priceLevel
        self.rating = restaurant.rating
        self.addedAt = .now
    }

    func toRestaurant() -> Restaurant {
        Restaurant(
            id: placeId,
            name: name,
            address: address,
            category: category,
            priceLevel: priceLevel,
            rating: rating
        )
    }
}

@Model
class WishlistRestaurant {
    @Attribute(.unique) var placeId: String
    var name: String
    var address: String
    var category: String
    var city: String
    var addedAt: Date

    init(restaurant: Restaurant, city: String = "") {
        self.placeId = restaurant.id
        self.name = restaurant.name
        self.address = restaurant.address
        self.category = restaurant.category
        self.city = city
        self.addedAt = .now
    }
}
