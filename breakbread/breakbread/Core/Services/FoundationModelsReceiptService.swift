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

    func processReceipt(cgImage: CGImage) async throws -> OCRResult {
        #if canImport(FoundationModels)
        guard isAvailable else {
            throw FoundationModelsReceiptError.modelUnavailable
        }

        let session = LanguageModelSession(
            instructions: """
            You extract structured data from restaurant and retail receipt photos.
            Read ONLY text visibly printed on the receipt. Never invent prices.
            Never calculate missing totals from other fields. If a field is unclear, use null / 0.
            qty is the count for that line; price is the extended line total (all units combined).
            """
        )

        let response = try await session.respond(generating: FoundationReceiptDraft.self) {
            """
            Extract every food/drink line item, tax, tip if printed, subtotal, total, and merchant name from this receipt image.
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

    @Guide(description: "Final total if printed")
    var total: Double?

    @Guide(description: "Line items for food and drink")
    var items: [FoundationReceiptLineDraft]?

    func asOCRResult() -> OCRResult {
        let lines: [LineItem] = (items ?? []).compactMap { item in
            let name = (item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            let qty = max(Int((item.quantity ?? 1).rounded()), 1)
            let lineTotal = item.lineTotal ?? item.price ?? 0
            guard lineTotal > 0 else { return nil }
            return LineItem(name: name, quantity: qty, price: lineTotal)
        }

        let computedSubtotal = subtotal ?? lines.reduce(0) { $0 + $1.price }
        let taxValue = tax ?? 0
        let totalValue = total ?? (computedSubtotal + taxValue + (tip ?? 0))

        return OCRResult(
            lineItems: lines,
            subtotal: computedSubtotal,
            tax: taxValue,
            total: totalValue,
            vendorName: vendor,
            rawLines: ["foundation-models"]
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

    @Guide(description: "Extended line total for all units on this row")
    var lineTotal: Double?

    @Guide(description: "Alias for extended line total if lineTotal is absent")
    var price: Double?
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
