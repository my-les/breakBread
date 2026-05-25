import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

actor BackendReceiptService {
    static let shared = BackendReceiptService()

    func isConfigured() -> Bool {
        AppConfig.isBackendConfigured
    }

    func scanReceipt(cgImage: CGImage) async throws -> OCRResult {
        guard let url = AppConfig.backendURL(path: AppConfig.backendReceiptScanPath) else {
            throw BackendReceiptError.notConfigured
        }

        guard let jpegData = Self.jpegData(from: cgImage, maxDimension: 1280, quality: 0.82) else {
            throw BackendReceiptError.imageProcessingFailed
        }

        let payload: [String: Any] = [
            "image_base64": jpegData.base64EncodedString(),
            "mime_type": "image/jpeg",
            "provider": "grok",
            "mode": "receipt_scan"
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 40
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw BackendReceiptError.apiFailed((response as? HTTPURLResponse)?.statusCode ?? 0)
        }

        return try parseResponse(data: data)
    }

    private func parseResponse(data: Data) throws -> OCRResult {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw BackendReceiptError.invalidResponse
        }

        let payload = extractPayload(root: root)

        let itemsArray = payload["items"] as? [[String: Any]] ?? []
        let lineItems: [LineItem] = itemsArray.compactMap { raw in
            let name = (raw["name"] as? String ?? raw["item_name"] as? String ?? raw["title"] as? String ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }

            let quantity = max(Int(numericValue(raw["quantity"]).rounded()), 1)
            let unitPrice = numericValue(raw["unit_price"])
            let explicitPrice = numericValue(raw["price"])
            let totalPrice = numericValue(raw["total_price"])
            let resolvedPrice = explicitPrice > 0 ? explicitPrice : (totalPrice > 0 ? totalPrice : unitPrice * Double(quantity))

            guard resolvedPrice > 0 else { return nil }
            return LineItem(name: name, quantity: quantity, price: resolvedPrice)
        }

        let vendor = (payload["vendor"] as? String
            ?? payload["merchant_name"] as? String
            ?? payload["restaurant"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let subtotalRaw = numericValue(payload["subtotal"])
        let tax = numericValue(payload["tax"])
        let totalRaw = numericValue(payload["total"])
        let subtotal = subtotalRaw > 0 ? subtotalRaw : lineItems.reduce(0) { $0 + $1.price }
        let total = totalRaw > 0 ? totalRaw : subtotal + tax

        return OCRResult(
            lineItems: lineItems,
            subtotal: subtotal,
            tax: tax,
            total: total,
            vendorName: vendor,
            rawLines: []
        )
    }

    private func extractPayload(root: [String: Any]) -> [String: Any] {
        if let receipt = root["receipt"] as? [String: Any] { return receipt }
        if let result = root["result"] as? [String: Any] { return result }
        if let data = root["data"] as? [String: Any], let receipt = data["receipt"] as? [String: Any] { return receipt }
        if let data = root["data"] as? [String: Any] { return data }
        return root
    }

    private func numericValue(_ value: Any?) -> Double {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? String {
            let cleaned = value
                .replacingOccurrences(of: "$", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return Double(cleaned) ?? 0
        }
        return 0
    }

    // MARK: - JPEG Encoding

    private static func jpegData(from cgImage: CGImage, maxDimension: CGFloat, quality: CGFloat) -> Data? {
        let w = CGFloat(cgImage.width)
        let h = CGFloat(cgImage.height)
        let ratio = min(maxDimension / w, maxDimension / h, 1.0)

        let imageToEncode: CGImage
        if ratio >= 1 {
            imageToEncode = cgImage
        } else {
            let newW = max(1, Int((w * ratio).rounded(.down)))
            let newH = max(1, Int((h * ratio).rounded(.down)))
            guard let scaled = scale(cgImage, width: newW, height: newH) else { return nil }
            imageToEncode = scaled
        }

        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let props: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, imageToEncode, props as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    private static func scale(_ image: CGImage, width: Int, height: Int) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}

enum BackendReceiptError: LocalizedError {
    case notConfigured
    case imageProcessingFailed
    case apiFailed(Int)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Backend receipt API is not configured."
        case .imageProcessingFailed:
            return "Could not prepare the receipt image."
        case .apiFailed(let statusCode):
            return "Backend receipt API failed with status \(statusCode)."
        case .invalidResponse:
            return "Backend receipt API returned an invalid response."
        }
    }
}
