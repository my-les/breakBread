import AppIntents
import Foundation
import SwiftUI

/// Visual Intelligence / Siri entity representing a receipt that can start a breakbread split.
struct ReceiptSplitEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Receipt",
        numericFormat: "\(placeholder: .int) receipts"
    )

    static var defaultQuery = ReceiptSplitEntityQuery()

    var id: String
    var vendorName: String
    var totalAmount: Double
    var itemCount: Int
    var totalFormatted: String
    var detailLine: String
    /// When true, tapping opens a new split flow rather than a saved split.
    var isActionTemplate: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(vendorName)",
            subtitle: "\(detailLine)",
            image: .init(systemName: "doc.text.viewfinder")
        )
    }

    init(
        id: String = UUID().uuidString,
        vendorName: String,
        totalAmount: Double,
        itemCount: Int,
        isActionTemplate: Bool = false
    ) {
        self.id = id
        self.vendorName = vendorName.isEmpty ? "Receipt" : vendorName
        self.totalAmount = totalAmount
        self.itemCount = itemCount
        self.totalFormatted = CurrencyFormatter.formatShort(totalAmount)
        self.isActionTemplate = isActionTemplate
        if itemCount > 0 {
            self.detailLine = "\(itemCount) items · \(CurrencyFormatter.formatShort(totalAmount)) · Split in breakbread"
        } else {
            self.detailLine = "Split this receipt in breakbread"
        }
    }
}

struct ReceiptSplitEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ReceiptSplitEntity] {
        identifiers.map {
            ReceiptSplitEntity(
                id: $0,
                vendorName: "Receipt",
                totalAmount: 0,
                itemCount: 0,
                isActionTemplate: true
            )
        }
    }

    func suggestedEntities() async throws -> [ReceiptSplitEntity] {
        [
            ReceiptSplitEntity(
                vendorName: "Scan a receipt",
                totalAmount: 0,
                itemCount: 0,
                isActionTemplate: true
            )
        ]
    }
}
