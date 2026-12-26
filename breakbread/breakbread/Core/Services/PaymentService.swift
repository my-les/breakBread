#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif
import UserNotifications

enum RequestMethod: String, CaseIterable, Identifiable {
    case appleCash = "Apple Cash"
    case venmo = "Venmo"
    case cashApp = "Cash App"
    case zelle = "Zelle"
    case other = "Other"

    /// App Intent bridge — keeps branded case names out of intent metadata files.
    static var cashTransfer: RequestMethod { .appleCash }

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .appleCash: return "apple.logo"
        case .venmo: return "v.circle.fill"
        case .cashApp: return "dollarsign.circle.fill"
        case .zelle: return "z.circle.fill"
        case .other: return "ellipsis.circle.fill"
        }
    }

    /// Lowercase phrase for payment request copy, e.g. "via Cash App".
    var viaPhrase: String {
        switch self {
        case .appleCash: return "via Apple Cash"
        case .venmo: return "via Venmo"
        case .cashApp: return "via Cash App"
        case .zelle: return "via Zelle"
        case .other: return "via your preferred app"
        }
    }
}

@Observable
class PaymentService {
    static let shared = PaymentService()

    func canOpen(_ url: URL) -> Bool {
        PlatformLink.canOpen(url)
    }

    func open(_ url: URL) {
        PlatformLink.open(url)
    }

    func openVenmo(username: String, amount: Double, note: String) {
        let encodedNote = note.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let txn = "charge"
        let urlString = "venmo://paycharge?txn=\(txn)&recipients=\(username)&amount=\(String(format: "%.2f", amount))&note=\(encodedNote)"

        if let url = URL(string: urlString), PlatformLink.canOpen(url) {
            PlatformLink.open(url)
        } else if let appStore = URL(string: "https://apps.apple.com/app/venmo/id351727428") {
            PlatformLink.open(appStore)
        }
    }

    func venmoRequestURL(to recipient: String, amount: Double, note: String) -> URL? {
        let encodedRecipient = recipient.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedNote = note.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "venmo://paycharge?txn=charge&recipients=\(encodedRecipient)&amount=\(String(format: "%.2f", amount))&note=\(encodedNote)"
        return URL(string: urlString)
    }

    func openCashApp(username: String, amount: Double) {
        let urlString = "cashapp://cash.app/\(username)?amount=\(String(format: "%.2f", amount))"

        if let url = URL(string: urlString), PlatformLink.canOpen(url) {
            PlatformLink.open(url)
        } else if let appStore = URL(string: "https://apps.apple.com/app/cash-app/id711923939") {
            PlatformLink.open(appStore)
        }
    }

    func cashAppRequestURL(cashtag: String, amount: Double, note: String) -> URL? {
        let cleanTag = cashtag.replacingOccurrences(of: "$", with: "")
        let encodedNote = note.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlString = "cashapp://pay?cashtag=\(cleanTag)&amount=\(String(format: "%.2f", amount))&note=\(encodedNote)"
        return URL(string: urlString)
    }

    func openIMessage(amount: Double, note: String, recipientPhone: String? = nil) {
        let body = "\(note) — \(CurrencyFormatter.formatShort(amount))"
        let phone = recipientPhone?.filter(\.isNumber)
        if let url = smsURL(body: body, recipientPhone: phone), canOpen(url) {
            PlatformLink.open(url)
        } else {
            shareRequestText(body)
        }
    }

    func openAppleCash(amount: Double, requestLine: String, recipientPhone: String? = nil) {
        let body = "\(requestLine)\nApple Cash request: \(CurrencyFormatter.formatShort(amount))"
        if let url = smsURL(body: body, recipientPhone: recipientPhone?.filter(\.isNumber)), canOpen(url) {
            PlatformLink.open(url)
        } else {
            shareRequestText(body)
        }
    }

    func shareRequest(amount: Double, note: String) {
        let text = "\(note)\nAmount: \(CurrencyFormatter.formatShort(amount))\n\nSent via breakbread."
        presentShareSheet(text: text)
    }

    func shareRequestText(_ text: String) {
        presentShareSheet(text: text)
    }

    /// Builds a share/SMS body for a payment request using the selected method.
    func paymentRequestMessage(
        recipientName: String,
        amount: Double,
        payerName: String,
        method: RequestMethod,
        restaurantName: String?,
        payerVenmo: String? = nil,
        payerCashApp: String? = nil
    ) -> String {
        let amountText = CurrencyFormatter.formatShort(amount)
        let recipient = recipientName.trimmingCharacters(in: .whitespacesAndNewlines)
        let payer = payerName.trimmingCharacters(in: .whitespacesAndNewlines)
        var lines = ["\(recipient), please send \(amountText) to \(payer) \(method.viaPhrase)."]

        if method == .venmo, let handle = payerVenmo?.nonEmptyHandle(prefix: "@") {
            lines.append("Venmo: \(handle)")
        } else if method == .cashApp, let tag = payerCashApp?.nonEmptyHandle(prefix: "$") {
            lines.append("Cash App: \(tag)")
        }

        let venue = restaurantName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        lines.append("breakbread split — \(venue.isEmpty ? "dinner" : venue)")
        return lines.joined(separator: "\n")
    }

    /// How the UI should present a payment request (Messages compose, share sheet, or already opened).
    enum DeliveryAction {
        case composeMessage(recipients: [String], body: String)
        case shareText(String)
        case openedMessagesApp
    }

    /// Opens Messages (or share fallback) with the request text — same flow for every payment method.
    @discardableResult
    func deliverPaymentRequest(
        message: String,
        recipientPhone: String?
    ) -> DeliveryAction {
        let phone = recipientPhone?.filter(\.isNumber) ?? ""
        let recipients = phone.isEmpty ? [] : [phone]

        #if canImport(MessageUI)
        if MessageComposeSupport.canSendText {
            return .composeMessage(recipients: recipients, body: message)
        }
        #endif

        if let url = smsURL(body: message, recipientPhone: phone.isEmpty ? nil : phone) {
            open(url)
            return .openedMessagesApp
        }
        return .shareText(message)
    }

    private func presentShareSheet(text: String) {
        #if canImport(UIKit)
        let activityVC = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        activityVC.popoverPresentationController?.sourceRect = CGRect(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY, width: 0, height: 0)
        activityVC.popoverPresentationController?.sourceView = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first

        guard let presenter = Self.topViewController() else { return }
        presenter.present(activityVC, animated: true)
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }

    private func smsURL(body: String, recipientPhone: String?) -> URL? {
        var components = URLComponents()
        components.scheme = "sms"
        if let recipientPhone, !recipientPhone.isEmpty {
            components.path = recipientPhone
        }
        components.queryItems = [URLQueryItem(name: "body", value: body)]
        return components.url
    }

    #if canImport(UIKit)
    private static func topViewController(base: UIViewController? = nil) -> UIViewController? {
        let baseVC: UIViewController? = {
            if let base { return base }
            let scene = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive }
            return scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        }()

        if let nav = baseVC as? UINavigationController {
            return topViewController(base: nav.visibleViewController)
        }
        if let tab = baseVC as? UITabBarController, let selected = tab.selectedViewController {
            return topViewController(base: selected)
        }
        if let presented = baseVC?.presentedViewController {
            return topViewController(base: presented)
        }
        return baseVC
    }
    #endif
}

private extension String {
    func nonEmptyHandle(prefix: String) -> String? {
        var trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        trimmed = trimmed.replacingOccurrences(of: "@", with: "").replacingOccurrences(of: "$", with: "")
        guard !trimmed.isEmpty else { return nil }
        return "\(prefix)\(trimmed)"
    }
}

// MARK: - Open URLs (iOS: UIKit / macOS: AppKit)

private enum PlatformLink {
    static func open(_ url: URL) {
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #elseif canImport(AppKit)
        NSWorkspace.shared.open(url)
        #endif
    }

    static func canOpen(_ url: URL) -> Bool {
        #if canImport(UIKit)
        UIApplication.shared.canOpenURL(url)
        #elseif canImport(AppKit)
        NSWorkspace.shared.urlForApplication(toOpen: url) != nil
        #else
        false
        #endif
    }
}

// MARK: - Push Notification Reminders

@Observable
class ReminderService {
    static let shared = ReminderService()

    var isAuthorized = false

    func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await MainActor.run { isAuthorized = granted }
            return granted
        } catch {
            return false
        }
    }

    func scheduleReminder(
        for memberName: String,
        amount: Double,
        restaurantName: String?,
        delayMinutes: Int = 60
    ) {
        let content = UNMutableNotificationContent()
        content.title = "breakbread. reminder"
        content.body = "\(memberName) still owes \(CurrencyFormatter.formatShort(amount))"
        if let name = restaurantName {
            content.body += " for \(name)"
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(delayMinutes * 60),
            repeats: false
        )

        let request = UNNotificationRequest(
            identifier: "reminder-\(memberName)-\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request)
    }

    func scheduleDailyReminder(
        for memberName: String,
        amount: Double,
        restaurantName: String?
    ) {
        let content = UNMutableNotificationContent()
        content.title = "breakbread. reminder"
        content.body = "\(memberName) still owes \(CurrencyFormatter.formatShort(amount))"
        if let name = restaurantName {
            content.body += " for \(name)"
        }
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = 10
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: dateComponents,
            repeats: true
        )

        let id = "daily-reminder-\(memberName)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])

        let request = UNNotificationRequest(
            identifier: id,
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request)
    }

    func cancelReminder(for memberName: String) {
        let id = "daily-reminder-\(memberName)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    func cancelAllReminders() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    /// Schedules a short reminder for every unpaid recipient on a saved split.
    @discardableResult
    func remindAllUnpaid(
        on split: SavedSplit,
        delayMinutes: Int = 60
    ) async -> Int {
        let granted = await requestPermission()
        guard granted else { return 0 }

        let members = split.getMembers()
        let totals = split.getMemberTotals()
        let statuses = split.getRequestStatuses()
        let payerID = split.payerMemberID
        var count = 0

        for member in members {
            if let payerID, member.id == payerID { continue }
            if statuses[member.id] == .paid { continue }
            let amount = totals[member.id] ?? 0
            guard amount > 0 else { continue }
            scheduleReminder(
                for: member.name,
                amount: amount,
                restaurantName: split.restaurantName,
                delayMinutes: delayMinutes
            )
            count += 1
        }
        return count
    }
}
