import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

actor AIReceiptService {
    static let shared = AIReceiptService()

    private let xAIKey: String
    private let openAIKey: String
    private let anthropicKey: String

    init() {
        let env = ProcessInfo.processInfo.environment
        let plist = { (key: String) -> String? in
            Bundle.main.object(forInfoDictionaryKey: key) as? String
        }

        xAIKey = env["XAI_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? plist("XAI_API_KEY")
            ?? ""

        openAIKey = env["OPENAI_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? plist("OPENAI_API_KEY")
            ?? ""

        anthropicKey = env["ANTHROPIC_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? plist("ANTHROPIC_API_KEY")
            ?? ""
    }

    var isConfigured: Bool {
        !xAIKey.isEmpty || !openAIKey.isEmpty || !anthropicKey.isEmpty
    }

    private let receiptPrompt = """
    Extract all line items from this receipt photo. Return ONLY valid JSON, no markdown, no explanation.
    Use this exact format:
    {"items":[{"name":"Item Name","price":16.00,"qty":2,"unit_price":8.00,"line_total":16.00}],"subtotal":0,"tax":0,"total":0,"vendor":"Restaurant Name"}
    Rules:
    - Include every food/drink line. When multiple people order the same thing, use ONE item with qty > 1.
    - qty is how many of that line (default 1).
    - price MUST be the line total for that row (all qty combined), e.g. 2 beers at $8 each → "price":16,"qty":2.
    - Prefer also setting unit_price (per item) and line_total (same as price) when you can; if unsure, set only price as the line total.
    - subtotal is the pre-tax total
    - tax is the tax amount
    - total is the final amount
    - vendor is the restaurant name
    - Amounts must be JSON numbers, not strings
    - If you can't determine a value, use 0
    """

    private let grokVisionPrompt = """
    Read this receipt image carefully and extract every line item, taxes, fees, tip, subtotal, total, and merchant name.
    Preserve ambiguous text exactly as seen. Return plain text only with no markdown.
    """

    private let grokStructuredSystemPrompt = """
    Convert OCR text into strict JSON that matches the required schema. Use numeric values only for amounts.
    If an amount is unknown, use 0. Never add commentary.
    """

    // MARK: - Public API

    func processReceipt(cgImage: CGImage) async throws -> OCRResult {
        guard let jpegData = Self.jpegData(from: cgImage, maxDimension: 1024, quality: 0.8) else {
            throw AIReceiptError.imageProcessingFailed
        }

        let base64 = jpegData.base64EncodedString()
        var lastError: Error?

        if !xAIKey.isEmpty {
            do {
                return try await callGrok(base64: base64)
            } catch {
                lastError = error
            }
        }

        if !openAIKey.isEmpty {
            do {
                return try await callOpenAI(base64: base64)
            } catch {
                if !anthropicKey.isEmpty {
                    return try await callAnthropic(base64: base64)
                }
                lastError = error
            }
        }

        if !anthropicKey.isEmpty {
            return try await callAnthropic(base64: base64)
        }

        if let lastError {
            throw lastError
        }

        throw AIReceiptError.noAPIKeyConfigured
    }

    // MARK: - Grok (xAI) Two-Pass OCR

    private func callGrok(base64: String) async throws -> OCRResult {
        let visionOutput = try await callGrokVision(base64: base64)

        do {
            return try await callGrokStructured(visionOutput: visionOutput)
        } catch {
            // If structured parsing fails, attempt to parse raw JSON-like output before falling through.
            let fallback = try? parseAIResponse(visionOutput)
            if let fallback, !fallback.lineItems.isEmpty {
                return fallback
            }
            throw error
        }
    }

    private func callGrokVision(base64: String) async throws -> String {
        let url = URL(string: "https://api.x.ai/v1/chat/completions")!
        let body: [String: Any] = [
            "model": "grok-2-vision-latest",
            "temperature": 0,
            "max_tokens": 2000,
            "messages": [
                [
                    "role": "user",
                    "content": [
                        ["type": "text", "text": grokVisionPrompt],
                        ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64)", "detail": "high"]]
                    ]
                ]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(xAIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw AIReceiptError.apiRequestFailed("Grok vision returned status \((response as? HTTPURLResponse)?.statusCode ?? 0)")
        }

        return try extractChatContent(data: data)
    }

    private func callGrokStructured(visionOutput: String) async throws -> OCRResult {
        let url = URL(string: "https://api.x.ai/v1/chat/completions")!
        let schema: [String: Any] = [
            "type": "object",
            "properties": [
                "vendor": ["type": "string"],
                "subtotal": ["type": "number"],
                "tax": ["type": "number"],
                "total": ["type": "number"],
                "items": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "properties": [
                            "name": ["type": "string"],
                            "quantity": ["type": "number"],
                            "unit_price": ["type": "number"],
                            "total_price": ["type": "number"]
                        ],
                        "required": ["name", "quantity", "unit_price", "total_price"],
                        "additionalProperties": false
                    ]
                ]
            ],
            "required": ["vendor", "subtotal", "tax", "total", "items"],
            "additionalProperties": false
        ]

        let body: [String: Any] = [
            "model": "grok-4.1",
            "temperature": 0,
            "max_tokens": 1200,
            "messages": [
                ["role": "system", "content": grokStructuredSystemPrompt],
                ["role": "user", "content": "Normalize this OCR text into receipt JSON:\n\(visionOutput)"]
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "receipt_scan",
                    "strict": true,
                    "schema": schema
                ]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(xAIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw AIReceiptError.apiRequestFailed("Grok structured returned status \((response as? HTTPURLResponse)?.statusCode ?? 0)")
        }

        let content = try extractChatContent(data: data)
        return try parseGrokStructuredResponse(content)
    }

    private func extractChatContent(data: Data) throws -> String {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any] else {
            throw AIReceiptError.invalidResponse
        }

        if let content = message["content"] as? String {
            return content
        }

        if let blocks = message["content"] as? [[String: Any]] {
            let text = blocks.compactMap { block -> String? in
                if let text = block["text"] as? String { return text }
                return nil
            }.joined(separator: "\n")
            if !text.isEmpty { return text }
        }

        throw AIReceiptError.invalidResponse
    }

    private func parseGrokStructuredResponse(_ content: String) throws -> OCRResult {
        let jsonString = isolatedJSONObject(from: content)

        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw AIReceiptError.invalidResponse
        }

        let rawItems = parsed["items"] as? [[String: Any]] ?? []
        var lineItems: [LineItem] = []

        for item in rawItems {
            let name = (item["name"] as? String ?? item["item_name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }

            let quantityRaw = numericValue(item["quantity"])
            let quantity = max(Int(quantityRaw.rounded()), 1)
            let unitPrice = numericValue(item["unit_price"])
            let totalPrice = numericValue(item["total_price"])
            let price = totalPrice > 0 ? totalPrice : (unitPrice > 0 ? unitPrice * Double(quantity) : 0)
            guard price > 0 else { continue }

            lineItems.append(LineItem(name: name, quantity: quantity, price: price))
        }

        let subtotalRaw = numericValue(parsed["subtotal"])
        let tax = numericValue(parsed["tax"])
        let totalRaw = numericValue(parsed["total"])
        let vendor = (parsed["vendor"] as? String ?? parsed["merchant_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        let subtotal = subtotalRaw > 0 ? subtotalRaw : lineItems.reduce(0) { $0 + $1.price }
        let total = totalRaw > 0 ? totalRaw : subtotal + tax

        return OCRResult(
            lineItems: lineItems,
            subtotal: subtotal,
            tax: tax,
            total: total,
            vendorName: vendor,
            rawLines: [content]
        )
    }

    private func isolatedJSONObject(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = trimmed.firstIndex(of: "{"),
           let end = trimmed.lastIndex(of: "}") {
            return String(trimmed[start...end])
        }
        return trimmed
    }

    // MARK: - OpenAI GPT-4o Vision

    private func callOpenAI(base64: String) async throws -> OCRResult {
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!

        let body: [String: Any] = [
            "model": "gpt-4o",
            "max_tokens": 1000,
            "messages": [
                [
                    "role": "user",
                    "content": [
                        ["type": "text", "text": receiptPrompt],
                        ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64)", "detail": "low"]]
                    ]
                ]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(openAIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw AIReceiptError.apiRequestFailed("OpenAI returned status \((response as? HTTPURLResponse)?.statusCode ?? 0)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AIReceiptError.invalidResponse
        }

        return try parseAIResponse(content)
    }

    // MARK: - Anthropic Claude Vision

    private func callAnthropic(base64: String) async throws -> OCRResult {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!

        let body: [String: Any] = [
            "model": "claude-sonnet-4-20250514",
            "max_tokens": 1000,
            "messages": [
                [
                    "role": "user",
                    "content": [
                        [
                            "type": "image",
                            "source": [
                                "type": "base64",
                                "media_type": "image/jpeg",
                                "data": base64
                            ]
                        ],
                        ["type": "text", "text": receiptPrompt]
                    ]
                ]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(anthropicKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw AIReceiptError.apiRequestFailed("Claude returned status \((response as? HTTPURLResponse)?.statusCode ?? 0)")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let contentArray = json["content"] as? [[String: Any]],
              let textBlock = contentArray.first(where: { $0["type"] as? String == "text" }),
              let content = textBlock["text"] as? String else {
            throw AIReceiptError.invalidResponse
        }

        return try parseAIResponse(content)
    }

    // MARK: - Parse AI JSON Response

    private func parseAIResponse(_ content: String) throws -> OCRResult {
        var jsonString = content.trimmingCharacters(in: .whitespacesAndNewlines)

        if let start = jsonString.firstIndex(of: "{"),
           let end = jsonString.lastIndex(of: "}") {
            jsonString = String(jsonString[start...end])
        }

        guard let jsonData = jsonString.data(using: .utf8),
              let parsed = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw AIReceiptError.invalidResponse
        }

        var lineItems: [LineItem] = []

        if let items = parsed["items"] as? [[String: Any]] {
            for item in items {
                let name = item["name"] as? String ?? ""
                guard !name.isEmpty else { continue }

                let qty = max(Int(numericValue(item["qty"]).rounded()), 1)
                let lineTotalField = numericValue(item["line_total"])
                let unitPrice = numericValue(item["unit_price"])
                let rawPrice = numericValue(item["price"])

                let lineTotal: Double
                if lineTotalField > 0 {
                    lineTotal = lineTotalField
                } else if unitPrice > 0, qty > 0 {
                    lineTotal = unitPrice * Double(qty)
                } else if rawPrice > 0 {
                    // Prompt: price is extended line total; if a model sends per-unit in price, prefer unit_price when present above.
                    lineTotal = rawPrice
                } else {
                    continue
                }

                lineItems.append(LineItem(name: name, quantity: qty, price: lineTotal))
            }
        }

        let subtotal = numericValue(parsed["subtotal"])
        let tax = numericValue(parsed["tax"])
        let total = numericValue(parsed["total"])
        let vendor = parsed["vendor"] as? String

        let computedSubtotal = subtotal > 0 ? subtotal : lineItems.reduce(0) { $0 + $1.price }

        return OCRResult(
            lineItems: lineItems,
            subtotal: computedSubtotal,
            tax: tax,
            total: total,
            vendorName: vendor,
            rawLines: [content]
        )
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

    // MARK: - JPEG (Core Graphics — no UIKit; works on macOS + iOS)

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
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let props: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(dest, imageToEncode, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    private static func scale(_ image: CGImage, width: Int, height: Int) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }
}

enum AIReceiptError: LocalizedError {
    case imageProcessingFailed
    case noAPIKeyConfigured
    case apiRequestFailed(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .imageProcessingFailed: return "Could not process the receipt image."
        case .noAPIKeyConfigured: return "No AI API key configured. Using basic scanner."
        case .apiRequestFailed(let detail): return "AI scan failed: \(detail)"
        case .invalidResponse: return "Could not read the AI response."
        }
    }
}
