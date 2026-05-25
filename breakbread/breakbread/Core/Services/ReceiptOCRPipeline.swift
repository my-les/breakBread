import Foundation
import CoreGraphics

enum ReceiptOCRPipeline {
    /// Shared path: backend → AI → Apple Vision (`OCRService`).
    static func processReceiptImage(data: Data) async throws -> OCRResult {
        guard let cgImage = ReceiptImageData.cgImage(from: data) else {
            throw OCRError.invalidImage
        }
        return try await OCRService.shared.processReceipt(cgImage: cgImage)
    }
}
