import Foundation
import SwiftData

/// Lightweight SwiftData access for App Intents running outside the main UI.
actor SplitIntentStore {
    static let shared = SplitIntentStore()

    private var container: ModelContainer?

    private func modelContainer() throws -> ModelContainer {
        if let container {
            return container
        }
        let built = try ModelContainer(
            for: SavedSplit.self,
            SavedParty.self,
            CrowdsourcedMenuItem.self,
            FavoriteRestaurant.self,
            WishlistRestaurant.self
        )
        container = built
        return built
    }

    private func context() throws -> ModelContext {
        ModelContext(try modelContainer())
    }

    func recentSplits(limit: Int) -> [SplitEntity] {
        do {
            let context = try context()
            var descriptor = FetchDescriptor<SavedSplit>(
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
            descriptor.fetchLimit = limit
            let splits = try context.fetch(descriptor)
            return splits.map(SplitEntity.from(saved:))
        } catch {
            return []
        }
    }

    func splits(matching ids: [UUID]) -> [SplitEntity] {
        guard !ids.isEmpty else { return [] }
        do {
            let context = try context()
            let idSet = Set(ids)
            let all = try context.fetch(FetchDescriptor<SavedSplit>())
            return all.filter { idSet.contains($0.id) }.map(SplitEntity.from(saved:))
        } catch {
            return []
        }
    }

    func searchSplits(query: String, limit: Int) -> [SplitEntity] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return recentSplits(limit: limit) }
        do {
            let context = try context()
            var descriptor = FetchDescriptor<SavedSplit>(
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
            descriptor.fetchLimit = 40
            let splits = try context.fetch(descriptor)
            return splits
                .filter { ($0.restaurantName ?? "").lowercased().contains(needle) }
                .prefix(limit)
                .map(SplitEntity.from(saved:))
        } catch {
            return []
        }
    }

    func suggestedMembers(limit: Int) -> [PartyMemberEntity] {
        do {
            let context = try context()
            var descriptor = FetchDescriptor<SavedParty>(
                sortBy: [SortDescriptor(\.lastUsed, order: .reverse)]
            )
            descriptor.fetchLimit = 8
            let parties = try context.fetch(descriptor)
            var seen = Set<UUID>()
            var result: [PartyMemberEntity] = []
            for party in parties {
                for member in party.getMembers() {
                    guard seen.insert(member.id).inserted else { continue }
                    result.append(PartyMemberEntity(from: member))
                    if result.count >= limit { return result }
                }
            }
            return result
        } catch {
            return []
        }
    }

    func members(matching ids: [UUID]) -> [PartyMemberEntity] {
        let suggested = suggestedMembers(limit: 40)
        let idSet = Set(ids)
        return suggested.filter { idSet.contains($0.id) }
    }

    func searchMembers(query: String, limit: Int) -> [PartyMemberEntity] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = suggestedMembers(limit: 40)
        guard !needle.isEmpty else { return Array(all.prefix(limit)) }
        return all
            .filter { $0.name.lowercased().contains(needle) }
            .prefix(limit)
            .map { $0 }
    }

    func pendingSettlements(limit: Int) -> [SplitEntity] {
        recentSplits(limit: 30)
            .filter { $0.pendingCount > 0 }
            .prefix(limit)
            .map { $0 }
    }

    func markMemberPaid(splitID: UUID, memberName: String) -> Bool {
        do {
            let context = try context()
            let all = try context.fetch(FetchDescriptor<SavedSplit>())
            guard let split = all.first(where: { $0.id == splitID }) else { return false }
            let needle = memberName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            var statuses = split.getRequestStatuses()
            let members = split.getMembers()
            guard let member = members.first(where: { $0.name.lowercased() == needle || $0.name.lowercased().contains(needle) }) else {
                return false
            }
            statuses[member.id] = .paid
            split.setRequestStatuses(statuses)
            try context.save()
            return true
        } catch {
            return false
        }
    }

    func updateTipTax(splitID: UUID, tipPercent: Double?, tax: Double?) -> SplitEntity? {
        do {
            let context = try context()
            let all = try context.fetch(FetchDescriptor<SavedSplit>())
            guard let split = all.first(where: { $0.id == splitID }) else { return nil }
            if let tipPercent {
                split.tipPercent = tipPercent
                let tipAmount = split.subtotal * tipPercent / 100
                split.total = split.subtotal + split.tax + split.fees + tipAmount
            }
            if let tax {
                split.tax = tax
                let tipAmount = split.subtotal * split.tipPercent / 100
                split.total = split.subtotal + tax + split.fees + tipAmount
            }
            try context.save()
            return SplitEntity.from(saved: split)
        } catch {
            return nil
        }
    }
}
