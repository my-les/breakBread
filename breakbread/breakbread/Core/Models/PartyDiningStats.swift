import Foundation

/// Aggregates dinners, open balances, and favorite spots for a saved party.
struct PartyDiningStats: Sendable {
    var dinnerCount: Int
    var totalSpent: Double
    var openBalance: Double
    var unpaidRecipientCount: Int
    var favoriteSpot: String?
    var lastDinner: SavedSplitSnapshot?

    var isSettled: Bool { unpaidRecipientCount == 0 && openBalance <= 0.009 }

    var openTabLabel: String {
        if isSettled || dinnerCount == 0 {
            return "settled"
        }
        return "\(CurrencyFormatter.formatShort(openBalance)) open"
    }

    var dinnersLabel: String {
        dinnerCount == 1 ? "1 dinner" : "\(dinnerCount) dinners"
    }
}

/// Lightweight snapshot so UI helpers don’t retain SwiftData models across threads.
struct SavedSplitSnapshot: Sendable, Identifiable {
    var id: UUID
    var restaurantName: String?
    var total: Double
    var createdAt: Date
    var unpaidCount: Int
    var partyID: UUID?

    init(from split: SavedSplit) {
        id = split.id
        restaurantName = split.restaurantName
        total = split.total
        createdAt = split.createdAt
        unpaidCount = {
            let totals = split.getMemberTotals()
            guard !totals.isEmpty else { return 0 }
            let statuses = split.getRequestStatuses()
            return totals.keys.filter { statuses[$0] != .paid }.count
        }()
        partyID = split.partyID
    }
}

enum PartyDiningAnalytics {
    /// Splits linked to this party, or legacy splits whose member set matches the party (name-insensitive).
    static func dinners(for party: SavedParty, among splits: [SavedSplit]) -> [SavedSplit] {
        let partyID = party.id
        let linked = splits.filter { $0.partyID == partyID }
        if !linked.isEmpty {
            return linked.sorted { $0.createdAt > $1.createdAt }
        }
        // Legacy migration path: match by overlapping non-current-user names.
        let partyNames = Set(
            party.getMembers()
                .filter { !$0.isCurrentUser }
                .map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
        )
        guard partyNames.count >= 1 else { return [] }
        return splits.filter { split in
            if let linkedID = split.partyID { return linkedID == partyID }
            let splitNames = Set(
                split.getMembers()
                    .filter { !$0.isCurrentUser }
                    .map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            )
            return !partyNames.isDisjoint(with: splitNames)
        }
        .sorted { $0.createdAt > $1.createdAt }
    }

    static func stats(for party: SavedParty, among splits: [SavedSplit]) -> PartyDiningStats {
        let dinners = dinners(for: party, among: splits)
        let totalSpent = dinners.reduce(0.0) { $0 + $1.total }
        var openBalance = 0.0
        var unpaid = 0
        var spotCounts: [String: Int] = [:]

        for split in dinners {
            let totals = split.getMemberTotals()
            let statuses = split.getRequestStatuses()
            for (memberID, amount) in totals {
                if statuses[memberID] != .paid {
                    openBalance += amount
                    unpaid += 1
                }
            }
            if let name = split.restaurantName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                spotCounts[name, default: 0] += 1
            }
        }

        let favorite = spotCounts.max(by: { $0.value < $1.value })?.key
        let last = dinners.first.map { SavedSplitSnapshot(from: $0) }

        return PartyDiningStats(
            dinnerCount: dinners.count,
            totalSpent: totalSpent,
            openBalance: openBalance,
            unpaidRecipientCount: unpaid,
            favoriteSpot: favorite,
            lastDinner: last
        )
    }

    /// Tonight heuristic: most recently used party; fall back to most dinners; then first party.
    static func tonightParty(from parties: [SavedParty], splits: [SavedSplit]) -> SavedParty? {
        guard !parties.isEmpty else { return nil }
        if let recent = parties.max(by: { $0.lastUsed < $1.lastUsed }) {
            return recent
        }
        return parties
            .map { ($0, stats(for: $0, among: splits).dinnerCount) }
            .max(by: { $0.1 < $1.1 })?
            .0
    }

    /// Backfill `partyID` on legacy splits that match a party by member names.
    @discardableResult
    static func migrateUnlinkedSplits(parties: [SavedParty], splits: [SavedSplit]) -> Int {
        var linked = 0
        for party in parties {
            let partyNames = Set(
                party.getMembers()
                    .filter { !$0.isCurrentUser }
                    .map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { !$0.isEmpty }
            )
            guard partyNames.count >= 1 else { continue }
            for split in splits where split.partyID == nil {
                let splitNames = Set(
                    split.getMembers()
                        .filter { !$0.isCurrentUser }
                        .map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                )
                if !partyNames.isDisjoint(with: splitNames) {
                    split.partyID = party.id
                    linked += 1
                }
            }
        }
        return linked
    }
}
