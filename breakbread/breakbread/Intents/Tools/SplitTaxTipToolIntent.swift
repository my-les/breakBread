import AppIntents
import Foundation

@available(iOS 27.3, *)
@AppIntent(.tool)
struct SplitTaxAndTipIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Tax and Tip"
    static let description = IntentDescription(
        "Sets tip percent and/or tax on a breakbread split and redistributes those amounts across the party. Tip is a percentage of the subtotal (for example 20 for 20%).",
        categoryName: "Splits"
    )
    static let openAppWhenRun = true

    @Parameter(
        title: "Split",
        description: "The saved split to update. If omitted, opens the tip screen on the active flow."
    )
    var split: SplitEntity?

    @Parameter(
        title: "Tip Percent",
        description: "Tip as a percentage of the subtotal, typically between 0 and 40."
    )
    var tipPercent: Double?

    @Parameter(
        title: "Tax Amount",
        description: "Tax in the local currency as a number, for example 4.85."
    )
    var taxAmount: Double?

    static var parameterSummary: some ParameterSummary {
        Summary("Set tax and tip on \(\.$split)") {
            \.$tipPercent
            \.$taxAmount
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<SplitEntity?> & ProvidesDialog {
        if tipPercent == nil && taxAmount == nil {
            await MainActor.run {
                BreakbreadIntentNavigation.shared.enqueue(.openTipTax(split?.id))
            }
            return .result(
                value: split,
                dialog: IntentDialog(stringLiteral: "Opening breakbread to set tax and tip.")
            )
        }

        if let tipPercent, !(0...40).contains(tipPercent) {
            throw $tipPercent.needsValueError("Tip percent should be between 0 and 40.")
        }
        if let taxAmount, taxAmount < 0 {
            throw $taxAmount.needsValueError("Tax can’t be negative.")
        }

        if let split {
            let store = await SplitIntentStore.shared
            if let updated = await store.updateTipTax(
                splitID: split.id,
                tipPercent: tipPercent,
                tax: taxAmount
            ) {
                await MainActor.run {
                    BreakbreadIntentNavigation.shared.enqueue(.openSavedSplit(updated.id))
                }
                return .result(
                    value: updated,
                    dialog: IntentDialog(stringLiteral: dialogMessage(for: updated, tipPercent: tipPercent, taxAmount: taxAmount))
                )
            }
        }

        await MainActor.run {
            BreakbreadIntentNavigation.shared.enqueue(.openTipTax(split?.id))
            var info: [String: Any] = [:]
            if let tipPercent { info["tipPercent"] = tipPercent }
            if let taxAmount { info["taxAmount"] = taxAmount }
            NotificationCenter.default.post(name: .breakbreadTipTaxRequested, object: nil, userInfo: info)
        }

        return .result(
            value: split,
            dialog: IntentDialog(stringLiteral: "Opening breakbread to apply tax and tip.")
        )
    }

    private func dialogMessage(for split: SplitEntity, tipPercent: Double?, taxAmount: Double?) -> String {
        var parts: [String] = ["Updated \(split.restaurantName)."]
        if let tipPercent {
            parts.append("Tip is \(Int(tipPercent))%.")
        }
        if let taxAmount {
            parts.append("Tax is \(CurrencyFormatter.formatShort(taxAmount)).")
        }
        parts.append("New total \(split.totalFormatted).")
        return parts.joined(separator: " ")
    }
}

extension Notification.Name {
    static let breakbreadTipTaxRequested = Notification.Name("breakbread.tipTaxRequested")
}
