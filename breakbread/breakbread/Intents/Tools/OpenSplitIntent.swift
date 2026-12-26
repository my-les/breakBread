import AppIntents
import Foundation

@available(iOS 27.3, *)
struct OpenSplitIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open Split"
    static let description = IntentDescription(
        "Opens a saved breakbread split. Required for Visual Intelligence and Spotlight deep links.",
        categoryName: "Splits"
    )
    static let openAppWhenRun = true

    @Parameter(title: "Split")
    var target: SplitEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        BreakbreadIntentNavigation.shared.enqueue(.openSavedSplit(target.id))
        return .result()
    }
}

@available(iOS 27.3, *)
struct OpenReceiptSplitIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open Receipt Split"
    static let description = IntentDescription(
        "Opens breakbread to split a receipt found via Visual Intelligence.",
        categoryName: "Splits"
    )
    static let openAppWhenRun = true

    @Parameter(title: "Receipt")
    var target: ReceiptSplitEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        BreakbreadIntentNavigation.shared.enqueue(.startSplit(openReceiptCapture: true))
        NotificationCenter.default.post(
            name: .breakbreadVisualReceiptOpened,
            object: nil,
            userInfo: [
                "vendorName": target.vendorName,
                "totalAmount": target.totalAmount
            ]
        )
        return .result()
    }
}

extension Notification.Name {
    static let breakbreadVisualReceiptOpened = Notification.Name("breakbread.visualReceiptOpened")
}
