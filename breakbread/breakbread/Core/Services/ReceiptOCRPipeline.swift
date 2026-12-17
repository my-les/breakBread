import Foundation
import CoreGraphics

enum ReceiptOCRPipeline {
    /// Shared path with optional Vision document pre-read, then OCRService, then arithmetic validation.
    static func processReceiptImage(data: Data) async throws -> OCRResult {
        guard let cgImage = ReceiptImageData.cgImage(from: data) else {
            throw OCRError.invalidImage
        }

        let preRead = await VisionDocumentPreRead.preRead(cgImage: cgImage)
        var result = try await OCRService.shared.processReceipt(
            cgImage: cgImage,
            documentContextLines: preRead.structuredLines
        )
        result.pipelineNotes.append(contentsOf: preRead.notes)
        return finalize(result)
    }

    /// Apply arithmetic validation and uncertain-line tagging.
    static func finalize(_ result: OCRResult) -> OCRResult {
        var updated = result
        let validation = ReceiptArithmeticValidator.validate(updated)
        updated.validation = validation

        var uncertain = Set<UUID>()
        for index in validation.mismatchedLineIndices where index < updated.lineItems.count {
            uncertain.insert(updated.lineItems[index].id)
        }
        for item in updated.lineItems {
            if let confidence = updated.lineConfidences[item.id], confidence < 0.55 {
                uncertain.insert(item.id)
            }
        }
        // If totals disagree but no specific lines flagged, gently mark nothing —
        // the banner on review covers the mismatch.
        updated.uncertainLineIDs = uncertain
        return updated
    }
}
