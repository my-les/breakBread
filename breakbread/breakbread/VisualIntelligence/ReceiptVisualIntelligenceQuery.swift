import AppIntents
import CoreImage
import Foundation
import Vision

#if canImport(VisualIntelligence)
import VisualIntelligence

/// Surfaces breakbread in Visual Intelligence when the camera / screenshot looks like a receipt.
@available(iOS 26.0, *)
struct ReceiptVisualIntelligenceQuery: IntentValueQuery {
    func values(for input: SemanticContentDescriptor) async throws -> [ReceiptSplitEntity] {
        let labels = input.labels.map { $0.lowercased() }
        let looksLikeReceipt = labels.contains { label in
            ["receipt", "paper", "document", "menu", "invoice", "check", "bill"].contains { label.contains($0) }
        }

        var parsed: OCRResult?
        if let pixelBuffer = input.pixelBuffer,
           let cgImage = Self.cgImage(from: pixelBuffer) {
            parsed = try? await Self.quickParse(cgImage: cgImage)
        }

        if let parsed, !parsed.lineItems.isEmpty || parsed.total > 0 {
            return [
                ReceiptSplitEntity(
                    vendorName: parsed.vendorName ?? "Receipt",
                    totalAmount: parsed.total > 0 ? parsed.total : parsed.subtotal,
                    itemCount: parsed.lineItems.count,
                    isActionTemplate: true
                )
            ]
        }

        if looksLikeReceipt {
            return [
                ReceiptSplitEntity(
                    vendorName: "Split this receipt",
                    totalAmount: 0,
                    itemCount: 0,
                    isActionTemplate: true
                )
            ]
        }

        // Soft match for unlabeled paper captures so breakbread can still appear.
        if input.pixelBuffer != nil && labels.isEmpty {
            return [
                ReceiptSplitEntity(
                    vendorName: "Split with breakbread",
                    totalAmount: 0,
                    itemCount: 0,
                    isActionTemplate: true
                )
            ]
        }

        return []
    }

    private static func cgImage(from pixelBuffer: CVReadOnlyPixelBuffer) -> CGImage? {
        // Keep the underlying CVPixelBuffer alive while Core Image renders it.
        pixelBuffer.withUnsafeBuffer { cvPixelBuffer in
            let ciImage = CIImage(cvPixelBuffer: cvPixelBuffer)
            return CIContext(options: nil).createCGImage(ciImage, from: ciImage.extent)
        }
    }

    private static func quickParse(cgImage: CGImage) async throws -> OCRResult {
        // Keep Visual Intelligence fast: on-device only (Foundation Models → Vision).
        if #available(iOS 27.0, *) {
            if let fm = try? await FoundationModelsReceiptService.shared.processReceipt(cgImage: cgImage),
               !fm.lineItems.isEmpty || fm.total > 0 {
                return fm
            }
        }
        return try await OCRService.shared.processReceiptVisionOnly(cgImage: cgImage)
    }
}
#endif
