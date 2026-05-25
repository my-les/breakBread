import Foundation

// MARK: - Line Item

struct LineItem: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var quantity: Int = 1
    /// Extended line total for this row (unit price × quantity).
    var price: Double
    /// How many units each party member had (e.g. 3 tacos for you, 2 for a friend).
    var unitAssignments: [UUID: Int] = [:]

    init(
        id: UUID = UUID(),
        name: String,
        quantity: Int = 1,
        price: Double,
        unitAssignments: [UUID: Int] = [:],
        assignedTo legacyAssignedTo: Set<UUID> = []
    ) {
        self.id = id
        self.name = name
        self.quantity = max(1, quantity)
        self.price = price
        if !unitAssignments.isEmpty {
            self.unitAssignments = unitAssignments
        } else if !legacyAssignedTo.isEmpty {
            self.unitAssignments = Self.distributeUnits(quantity: self.quantity, among: legacyAssignedTo)
        } else {
            self.unitAssignments = [:]
        }
    }

    /// Members with at least one unit assigned.
    var assignedTo: Set<UUID> {
        Set(unitAssignments.filter { $0.value > 0 }.map(\.key))
    }

    var assignedUnitCount: Int {
        unitAssignments.values.reduce(0, +)
    }

    var unassignedUnitCount: Int {
        max(0, quantity - assignedUnitCount)
    }

    var isFullyAssigned: Bool {
        assignedUnitCount >= quantity
    }

    func units(for memberID: UUID) -> Int {
        unitAssignments[memberID] ?? 0
    }

    func amount(for memberID: UUID) -> Double {
        Double(units(for: memberID)) * unitPrice
    }

    /// Per-unit price derived from the line total and quantity.
    var unitPrice: Double {
        guard quantity > 0 else { return price }
        return price / Double(quantity)
    }

    /// Same as `price`; explicit name for call sites that split tax/tip proportionally.
    var lineTotal: Double { price }

    /// Even split across assignees when units aren't tracked (fallback for display).
    var sharePerAssignee: Double {
        let count = assignedTo.count
        guard count > 0 else { return lineTotal }
        return lineTotal / Double(count)
    }

    /// Amount this member owes for this line (unit count × unit price).
    func pricePerPerson(memberID: UUID) -> Double {
        amount(for: memberID)
    }

    /// Legacy alias — prefer `amount(for:)`.
    var pricePerPerson: Double { sharePerAssignee }

    private enum CodingKeys: String, CodingKey {
        case id, name, quantity, price, unitAssignments, assignedTo
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        quantity = max(1, try container.decodeIfPresent(Int.self, forKey: .quantity) ?? 1)
        price = try container.decode(Double.self, forKey: .price)
        unitAssignments = try container.decodeIfPresent([UUID: Int].self, forKey: .unitAssignments) ?? [:]
        if unitAssignments.isEmpty {
            let legacy = try container.decodeIfPresent(Set<UUID>.self, forKey: .assignedTo) ?? []
            if !legacy.isEmpty {
                unitAssignments = Self.distributeUnits(quantity: quantity, among: legacy)
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(quantity, forKey: .quantity)
        try container.encode(price, forKey: .price)
        try container.encode(unitAssignments, forKey: .unitAssignments)
    }

    /// Splits `quantity` across members as evenly as possible (used for legacy `assignedTo` only).
    static func distributeUnits(quantity: Int, among memberIDs: Set<UUID>) -> [UUID: Int] {
        let ids = Array(memberIDs)
        guard !ids.isEmpty, quantity > 0 else { return [:] }
        var result: [UUID: Int] = [:]
        let base = quantity / ids.count
        let remainder = quantity % ids.count
        for (index, id) in ids.enumerated() {
            result[id] = base + (index < remainder ? 1 : 0)
        }
        return result
    }
}

// MARK: - Party Member

struct PartyMember: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var phoneNumber: String?
    /// Normalized Venmo username without `@` (recipient when requesting payment).
    var venmoUsername: String?
    /// Normalized Cash App cashtag without `$`.
    var cashAppUsername: String?
    var initial: String { String(name.prefix(1)).uppercased() }
    var isCurrentUser: Bool = false
}

// MARK: - Restaurant

struct Restaurant: Identifiable, Hashable, Codable {
    var id: String
    var name: String
    var address: String
    var category: String = ""
    var priceLevel: Int = 0
    var rating: Double = 0
    var photoReference: String?
    var latitude: Double = 0
    var longitude: Double = 0

    var priceLevelString: String {
        String(repeating: "$", count: max(priceLevel, 1))
    }
}

// MARK: - Menu Section (from Google Places)

struct MenuSection: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let items: [MenuItem]
}

struct MenuItem: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let description: String?
    let price: Double
}

// MARK: - Split Status

enum SplitStatus: String, Codable {
    case draft
    case scanning
    case reviewing
    case assigning
    case tipping
    case summary
    case settling
    case settled
}

enum PaymentRequestStatus: String, Codable {
    case notSent
    case sent
    case paid
}

// MARK: - Tip Preset

enum TipPreset: Double, CaseIterable, Identifiable {
    case fifteen = 15
    case eighteen = 18
    case twenty = 20
    case twentyFive = 25

    var id: Double { rawValue }
    var label: String { "\(Int(rawValue))%" }
}

// MARK: - Party payment handles (Venmo / Cash App)

enum PartyPaymentHandleNormalization {
    /// Stored without `@`; returns nil if empty after trim.
    static func venmo(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.replacingOccurrences(of: "@", with: "")
    }

    /// Stored without `$`; returns nil if empty after trim.
    static func cashApp(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.replacingOccurrences(of: "$", with: "")
    }
}
