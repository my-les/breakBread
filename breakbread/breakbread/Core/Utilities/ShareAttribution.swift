import Foundation

/// Central place for App Store share / payment-request attribution.
/// Appends `pt` (provider token) + `ct` (campaign token) query items per channel.
enum ShareAttribution {
    enum Channel: String {
        case appStoreHome = "app_store_home"
        case splitSummary = "split_summary"
        case paymentRequest = "payment_request"
        case paymentVenmo = "payment_venmo"
        case paymentCashApp = "payment_cashapp"
    }

    /// App Store base URL for breakbread (live listing).
    static let appStoreURLString = "https://apps.apple.com/us/app/breakbread/id6762734515"

    /// Provider token from App Store Connect → App Analytics → Campaigns.
    /// Replace `YOUR_PROVIDER_TOKEN` after creating a campaign; leave blank to omit `pt`.
    static var providerToken: String {
        AppConfig.appStoreProviderToken ?? "YOUR_PROVIDER_TOKEN"
    }

    static func attributedAppStoreURL(channel: Channel) -> URL {
        var components = URLComponents(string: appStoreURLString) ?? URLComponents()
        var items = components.queryItems ?? []
        let pt = providerToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if !pt.isEmpty, pt != "YOUR_PROVIDER_TOKEN" {
            items.append(URLQueryItem(name: "pt", value: pt))
        }
        items.append(URLQueryItem(name: "ct", value: channel.rawValue))
        components.queryItems = items
        return components.url ?? URL(string: appStoreURLString)!
    }

    static func attributedAppStoreLink(channel: Channel) -> String {
        attributedAppStoreURL(channel: channel).absoluteString
    }

    /// Appends a short “via breakbread” line with campaign URL when missing.
    static func decorateShareText(_ text: String, channel: Channel) -> String {
        let link = attributedAppStoreLink(channel: channel)
        if text.contains("apps.apple.com") {
            return text
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
            + "\n\nvia breakbread — \(link)"
    }

    static func homeShareMessage() -> String {
        "Split bills with friends — fast. Check out breakbread. \(attributedAppStoreLink(channel: .appStoreHome))"
    }
}
