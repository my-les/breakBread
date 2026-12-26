import AppIntents
import Foundation
import SwiftUI

/// A saved or in-progress bill split surfaced to App Intents, Shortcuts, and snippets.
struct SplitEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Split",
        numericFormat: "\(placeholder: .int) splits"
    )

    static var defaultQuery = SplitEntityQuery()

    var id: UUID
    var restaurantName: String
    var totalAmount: Double
    var memberCount: Int
    var tipPercent: Double
    var createdAt: Date
    var settledCount: Int
    var pendingCount: Int
    /// Preformatted for snippet cards (must be ready when the view is archived).
    var totalFormatted: String
    var summaryLine: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(restaurantName)",
            subtitle: "\(summaryLine)",
            image: .init(systemName: "receipt")
        )
    }

    init(
        id: UUID,
        restaurantName: String,
        totalAmount: Double,
        memberCount: Int,
        tipPercent: Double,
        createdAt: Date,
        settledCount: Int,
        pendingCount: Int
    ) {
        self.id = id
        self.restaurantName = restaurantName.isEmpty ? "Untitled split" : restaurantName
        self.totalAmount = totalAmount
        self.memberCount = memberCount
        self.tipPercent = tipPercent
        self.createdAt = createdAt
        self.settledCount = settledCount
        self.pendingCount = pendingCount
        self.totalFormatted = CurrencyFormatter.formatShort(totalAmount)
        if pendingCount > 0 {
            self.summaryLine = "\(memberCount) people · \(CurrencyFormatter.formatShort(totalAmount)) · \(pendingCount) unpaid"
        } else {
            self.summaryLine = "\(memberCount) people · \(CurrencyFormatter.formatShort(totalAmount))"
        }
    }

    static func from(saved split: SavedSplit) -> SplitEntity {
        let counts = split.settledRecipientCount()
        let pending = max(0, counts.total - counts.settled)
        return SplitEntity(
            id: split.id,
            restaurantName: split.restaurantName ?? "Untitled split",
            totalAmount: split.total,
            memberCount: split.memberCount,
            tipPercent: split.tipPercent,
            createdAt: split.createdAt,
            settledCount: counts.settled,
            pendingCount: pending
        )
    }
}

struct SplitEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [SplitEntity] {
        let store = await SplitIntentStore.shared
        return await store.splits(matching: identifiers)
    }

    func suggestedEntities() async throws -> [SplitEntity] {
        let store = await SplitIntentStore.shared
        return await store.recentSplits(limit: 8)
    }
}

extension SplitEntityQuery: EntityStringQuery {
    func entities(matching string: String) async throws -> [SplitEntity] {
        let store = await SplitIntentStore.shared
        return await store.searchSplits(query: string, limit: 12)
    }
}
