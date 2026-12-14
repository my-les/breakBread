import CoreGraphics
import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// On-device receipt parsing via Apple Intelligence Foundation Models (image → structured fields).
/// Falls back is handled by `OCRService` when this path is unavailable.
@available(iOS 27.0, *)
actor FoundationModelsReceiptService {
    static let shared = FoundationModelsReceiptService()

    var isAvailable: Bool {
        #if canImport(FoundationModels)
        SystemLanguageModel.default.isAvailable
        #else
        false
        #endif
    }

    func processReceipt(
        cgImage: CGImage,
        documentContextLines: [String] = []
    ) async throws -> OCRResult {
        #if canImport(FoundationModels)
        guard isAvailable else {
            throw FoundationModelsReceiptError.modelUnavailable
        }

        let session = LanguageModelSession(
            instructions: """
            You extract structured data from restaurant and retail receipt photos.
            Read ONLY text visibly printed on the receipt. Never invent prices.
            Never calculate missing totals from other fields. If a field is unclear, use null.
            quantity is the count for that line.
            unitPrice is the price of one unit when printed; lineTotal is the extended row total (qty × unit).
            Prefer setting both unitPrice and lineTotal when both are visible.
            fees cover service charges, delivery fees, etc. — not tax or tip.
            confidence is your certainty for that line from 0 to 1.
            """
        )

        let contextBlock: String
        if documentContextLines.isEmpty {
            contextBlock = ""
        } else {
            let joined = documentContextLines.prefix(80).joined(separator: "\n")
            contextBlock = """
            Vision document pre-read (may help; image is still the source of truth):
            \(joined)
            """
        }

        let response = try await session.respond(generating: FoundationReceiptDraft.self) {
            """
            Extract every food/drink line item with quantity, unit price, and line total; plus tax, tip, fees, subtotal, total, and merchant name from this receipt image.
            \(contextBlock)
            """
            Attachment(cgImage)
        }

        return response.content.asOCRResult()
        #else
        throw FoundationModelsReceiptError.frameworkMissing
        #endif
    }
}

#if canImport(FoundationModels)
@available(iOS 27.0, *)
@Generable(description: "Structured fields read from a receipt photo")
struct FoundationReceiptDraft {
    @Guide(description: "Merchant or restaurant name printed at the top")
    var vendor: String?

    @Guide(description: "Pre-tax subtotal if printed")
    var subtotal: Double?

    @Guide(description: "Tax amount if printed")
    var tax: Double?

    @Guide(description: "Tip or gratuity amount if printed on the receipt")
    var tip: Double?

    @Guide(description: "Non-tax fees such as service or delivery charges")
    var fees: Double?

    @Guide(description: "Final total if printed")
    var total: Double?

    @Guide(description: "Line items for food and drink")
    var items: [FoundationReceiptLineDraft]?

    func asOCRResult() -> OCRResult {
        var confidences: [UUID: Double] = [:]
        let lines: [LineItem] = (items ?? []).compactMap { item in
            let name = (item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            let qty = max(Int((item.quantity ?? 1).rounded()), 1)
            let unit = item.unitPrice ?? 0
            let explicitLine = item.lineTotal ?? item.price ?? 0
            let lineTotal: Double
            if explicitLine > 0 {
                lineTotal = explicitLine
            } else if unit > 0 {
                lineTotal = unit * Double(qty)
            } else {
                return nil
            }
            let line = LineItem(name: name, quantity: qty, price: lineTotal)
            if let confidence = item.confidence {
                confidences[line.id] = max(0, min(1, confidence))
            }
            return line
        }

        let computedSubtotal = subtotal ?? lines.reduce(0) { $0 + $1.price }
        let taxValue = tax ?? 0
        let tipValue = tip ?? 0
        let feesValue = fees ?? 0
        let totalValue = total ?? (computedSubtotal + taxValue + tipValue + feesValue)

        return OCRResult(
            lineItems: lines,
            subtotal: computedSubtotal,
            tax: taxValue,
            tip: tipValue,
            fees: feesValue,
            total: totalValue,
            vendorName: vendor,
            rawLines: ["foundation-models"],
            lineConfidences: confidences
        )
    }
}

@available(iOS 27.0, *)
@Generable(description: "One printed receipt line")
struct FoundationReceiptLineDraft {
    @Guide(description: "Item name as printed")
    var name: String?

    @Guide(description: "Quantity for this line, default 1")
    var quantity: Double?

    @Guide(description: "Per-unit price when printed")
    var unitPrice: Double?

    @Guide(description: "Extended line total for all units on this row")
    var lineTotal: Double?

    @Guide(description: "Alias for extended line total if lineTotal is absent")
    var price: Double?

    @Guide(description: "Model confidence for this line from 0 to 1")
    var confidence: Double?
}
#endif

enum FoundationModelsReceiptError: LocalizedError {
    case modelUnavailable
    case frameworkMissing

    var errorDescription: String? {
        switch self {
        case .modelUnavailable:
            return "Apple Intelligence on-device model is not available."
        case .frameworkMissing:
            return "FoundationModels framework is not present in this SDK."
        }
    }
}
