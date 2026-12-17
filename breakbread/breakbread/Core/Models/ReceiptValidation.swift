import Foundation

/// Arithmetic check of a parsed receipt against printed totals.
struct ReceiptValidationResult: Sendable, Equatable {
    var itemsSum: Double
    var reportedSubtotal: Double
    var reportedTax: Double
    var reportedTip: Double
    var reportedFees: Double
    var reportedTotal: Double
    /// Absolute difference |itemsSum − subtotal|.
    var itemsSubtotalDelta: Double
    /// Absolute difference |(subtotal + tax + tip + fees) − total|.
    var componentsTotalDelta: Double
    var itemsMatchSubtotal: Bool
    var componentsMatchTotal: Bool
    /// 0…1 — lower when mismatches are large relative to the bill.
    var confidence: Double
    var mismatchedLineIndices: [Int]

    var hasMismatch: Bool {
        !itemsMatchSubtotal || !componentsMatchTotal
    }

    var summaryLine: String {
        if !hasMismatch {
            return "totals look consistent"
        }
        var parts: [String] = []
        if !itemsMatchSubtotal {
            parts.append("items vs subtotal off by \(CurrencyFormatter.formatShort(itemsSubtotalDelta))")
        }
        if !componentsMatchTotal {
            parts.append("tax/tip/fees vs total off by \(CurrencyFormatter.formatShort(componentsTotalDelta))")
        }
        return parts.joined(separator: " · ")
    }
}

enum ReceiptArithmeticValidator {
    /// Default restaurant-receipt rounding slack (two cents).
    static let defaultTolerance: Double = 0.02

    static func validate(
        _ result: OCRResult,
        tolerance: Double = defaultTolerance
    ) -> ReceiptValidationResult {
        let itemsSum = result.lineItems.reduce(0.0) { $0 + $1.price }
        let subtotal = result.subtotal
        let tax = result.tax
        let tip = result.tip
        let fees = result.fees
        let total = result.total

        let itemsDelta = abs(itemsSum - subtotal)
        let componentsSum = subtotal + tax + tip + fees
        let componentsDelta = total > 0 ? abs(componentsSum - total) : 0

        let itemsOK = subtotal <= 0 || itemsDelta <= tolerance || result.lineItems.isEmpty
        let componentsOK = total <= 0 || componentsDelta <= tolerance

        // Soft confidence: perfect = 1; erodes with relative error.
        let scale = max(total, subtotal, itemsSum, 1)
        let errorRatio = (itemsDelta + componentsDelta) / scale
        let confidence = max(0, min(1, 1 - errorRatio * 4))

        // Flag lines that look like summary rows duplicated as items, or zero/odd prices.
        var mismatchedIndices: [Int] = []
        if !itemsOK {
            for (index, item) in result.lineItems.enumerated() {
                let lower = item.name.lowercased()
                if lower.contains("subtotal") || lower.contains("total") || lower.contains("tax")
                    || lower.contains("tip") || lower.contains("gratuity") {
                    mismatchedIndices.append(index)
                }
            }
        }
        for (index, item) in result.lineItems.enumerated() {
            if item.price <= 0 {
                mismatchedIndices.append(index)
            }
        }

        return ReceiptValidationResult(
            itemsSum: itemsSum,
            reportedSubtotal: subtotal,
            reportedTax: tax,
            reportedTip: tip,
            reportedFees: fees,
            reportedTotal: total,
            itemsSubtotalDelta: itemsDelta,
            componentsTotalDelta: componentsDelta,
            itemsMatchSubtotal: itemsOK,
            componentsMatchTotal: componentsOK,
            confidence: confidence,
            mismatchedLineIndices: Array(Set(mismatchedIndices)).sorted()
        )
    }
}
