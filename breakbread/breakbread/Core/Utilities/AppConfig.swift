import Foundation

enum AppConfig {
    static var backendBaseURL: String? {
        value(for: "BREAKBREAD_API_BASE_URL")
    }

    static var googlePlacesAPIKey: String? {
        value(for: "GOOGLE_PLACES_API_KEY")
    }

    static var xAIAPIKey: String? {
        value(for: "XAI_API_KEY")
    }

    static var openAIAPIKey: String? {
        value(for: "OPENAI_API_KEY")
    }

    static var anthropicAPIKey: String? {
        value(for: "ANTHROPIC_API_KEY")
    }

    /// Optional TelemetryDeck (or similar) app ID — when set, Analytics uses debug logging until an SDK sink is plugged in.
    static var telemetryAppID: String? {
        value(for: "TELEMETRYDECK_APP_ID")
    }

    /// App Store Connect campaign provider token (`pt`). Placeholder until Myles fills it in.
    static var appStoreProviderToken: String? {
        value(for: "APP_STORE_PROVIDER_TOKEN")
    }

    static var backendReceiptScanPath: String {
        value(for: "BREAKBREAD_RECEIPT_SCAN_PATH") ?? "/v1/receipts/scan"
    }

    static var isBackendConfigured: Bool {
        guard let backendBaseURL else { return false }
        return !backendBaseURL.isEmpty && backendBaseURL != "YOUR_BACKEND_API_BASE_URL"
    }

    static var isGooglePlacesConfigured: Bool {
        guard let key = googlePlacesAPIKey else { return false }
        return !key.isEmpty && key != "YOUR_GOOGLE_PLACES_API_KEY"
    }

    static var isReceiptAIConfigured: Bool {
        isBackendConfigured || xAIAPIKey != nil || openAIAPIKey != nil || anthropicAPIKey != nil
    }

    /// Guest item-claim links. Off until companion hosting is wired (see Docs/GUEST_CLAIM.md).
    /// Flip via Info.plist / env `BREAKBREAD_GUEST_CLAIM_ENABLED=1` for local experiments.
    static var isGuestClaimEnabled: Bool {
        guard let raw = value(for: "BREAKBREAD_GUEST_CLAIM_ENABLED") else { return false }
        switch raw.lowercased() {
        case "1", "true", "yes", "on": return true
        default: return false
        }
    }

    /// Optional override for the static companion claim page origin (default https://ysdwysd.com).
    static var guestClaimCompanionOrigin: String? {
        value(for: "BREAKBREAD_GUEST_CLAIM_ORIGIN")
    }

    static func backendURL(path: String) -> URL? {
        guard let backendBaseURL, !backendBaseURL.isEmpty else { return nil }
        let base = backendBaseURL.hasSuffix("/") ? String(backendBaseURL.dropLast()) : backendBaseURL
        let normalizedPath = path.hasPrefix("/") ? path : "/\(path)"
        return URL(string: "\(base)\(normalizedPath)")
    }

    private static func value(for key: String) -> String? {
        let env = ProcessInfo.processInfo.environment[key]?.trimmingCharacters(in: .whitespacesAndNewlines)
        let plist = (Bundle.main.object(forInfoDictionaryKey: key) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = env?.isEmpty == false ? env : plist
        guard let resolved, !resolved.isEmpty else { return nil }
        return resolved
    }
}
