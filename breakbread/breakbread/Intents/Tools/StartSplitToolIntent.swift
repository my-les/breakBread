import AppIntents
import Foundation

/// Starts a new breakbread split, optionally jumping straight to receipt capture.
@available(iOS 27.3, *)
@AppIntent(.tool)
struct StartSplitFromReceiptIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Split from Receipt"
    static let description = IntentDescription(
        "Opens breakbread to start splitting a bill from a receipt photo. Use when someone wants to scan a receipt or begin a new split.",
        categoryName: "Splits"
    )
    static let openAppWhenRun = true

    @Parameter(
        title: "Open Camera",
        description: "Whether to open the receipt camera immediately. Defaults to true for receipt-driven requests."
    )
    var openCamera: Bool?

    static var parameterSummary: some ParameterSummary {
        Summary("Start a breakbread split") {
            \.$openCamera
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<ReceiptSplitEntity> & ProvidesDialog {
        let shouldOpenCamera = openCamera ?? true
        await MainActor.run {
            BreakbreadIntentNavigation.shared.enqueue(.startSplit(openReceiptCapture: shouldOpenCamera))
        }

        let entity = ReceiptSplitEntity(
            vendorName: shouldOpenCamera ? "Scan receipt" : "New split",
            totalAmount: 0,
            itemCount: 0,
            isActionTemplate: true
        )
        let dialog = shouldOpenCamera
            ? "Opening breakbread to scan your receipt."
            : "Opening breakbread to start a new split."
        return .result(
            value: entity,
            dialog: IntentDialog(stringLiteral: dialog)
        )
    }
}

/// Quick even-split shortcut / tool (covers the home “even split” action).
@available(iOS 27.3, *)
@AppIntent(.tool)
struct StartEvenSplitIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Even Split"
    static let description = IntentDescription(
        "Opens breakbread to split a bill evenly among friends without assigning individual items.",
        categoryName: "Splits"
    )
    static let openAppWhenRun = true

    @Parameter(
        title: "People",
        description: "How many people are splitting the bill. Must be at least 2.",
        default: 2
    )
    var peopleCount: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Even-split among \(\.$peopleCount) people") {
            \.$peopleCount
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let count = max(2, peopleCount)
        await MainActor.run {
            BreakbreadIntentNavigation.shared.enqueue(.startSplit(openReceiptCapture: false))
            NotificationCenter.default.post(
                name: .breakbreadEvenSplitRequested,
                object: nil,
                userInfo: ["peopleCount": count]
            )
        }
        return .result(
            dialog: IntentDialog(stringLiteral: "Opening breakbread for an even split between \(count) people.")
        )
    }
}

extension Notification.Name {
    static let breakbreadEvenSplitRequested = Notification.Name("breakbread.evenSplitRequested")
}
