import AppIntents
import Foundation

@available(iOS 27.3, *)
@AppIntent(.tool)
struct MarkPersonPaidIntent: AppIntent {
    static let title: LocalizedStringResource = "Mark Person Paid"
    static let description = IntentDescription(
        "Marks that a friend has paid you back on a breakbread split. Use when someone says a person settled up, Venmo’d you, or Cash App’d you.",
        categoryName: "Payments"
    )

    @Parameter(
        title: "Split",
        description: "The split that was settled."
    )
    var split: SplitEntity

    @Parameter(
        title: "Person",
        description: "The person who paid you back. Name as it appears in the party."
    )
    var personName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Mark \(\.$personName) paid on \(\.$split)") {
            \.$personName
            \.$split
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<SplitEntity> & ProvidesDialog {
        let trimmed = personName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw $personName.needsValueError("Who paid you back?")
        }

        let store = await SplitIntentStore.shared
        let ok = await store.markMemberPaid(splitID: split.id, memberName: trimmed)
        guard ok else {
            throw $personName.needsValueError("I couldn’t find \(trimmed) on that split.")
        }

        let refreshed = await store.splits(matching: [split.id]).first ?? split
        return .result(
            value: refreshed,
            dialog: IntentDialog(stringLiteral: "Marked \(trimmed) as paid on \(refreshed.restaurantName).")
        )
    }
}

@available(iOS 27.3, *)
@AppIntent(.tool)
struct CheckPendingSettlementsIntent: AppIntent {
    static let title: LocalizedStringResource = "Check Pending Settlements"
    static let description = IntentDescription(
        "Lists breakbread splits where friends still owe money. Useful before requesting payment or matching Apple Cash deposits.",
        categoryName: "Payments"
    )

    static var parameterSummary: some ParameterSummary {
        Summary("Show unpaid breakbread splits")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[SplitEntity]> & ProvidesDialog {
        let store = await SplitIntentStore.shared
        let pending = await store.pendingSettlements(limit: 8)
        if pending.isEmpty {
            return .result(
                value: [],
                dialog: IntentDialog(stringLiteral: "You’re all settled — no pending breakbread payments.")
            )
        }
        let names = pending.map(\.restaurantName).joined(separator: ", ")
        return .result(
            value: pending,
            dialog: IntentDialog(stringLiteral: "You have \(pending.count) unpaid split\(pending.count == 1 ? "" : "s"): \(names).")
        )
    }
}

@available(iOS 27.3, *)
@AppIntent(.tool)
struct MatchAppleCashPaymentsIntent: AppIntent {
    static let title: LocalizedStringResource = "Match Apple Cash Payments"
    static let description = IntentDescription(
        "With permission, reads recent Apple Cash / Apple Card activity via FinanceKit and marks matching breakbread debts as paid. Falls back gracefully when FinanceKit is unavailable.",
        categoryName: "Payments"
    )
    static let openAppWhenRun = true

    @Parameter(
        title: "Split",
        description: "Optional split to match against. If omitted, checks all recent unpaid splits."
    )
    var split: SplitEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Match Apple Cash payments for \(\.$split)") {
            \.$split
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let matched = await FinanceKitSettlementService.shared.matchIncomingPayments(for: split?.id)
        switch matched {
        case .unavailable:
            return .result(dialog: IntentDialog(stringLiteral:
                "Apple Cash matching isn’t available on this device. You can still mark people paid manually in breakbread."
            ))
        case .denied:
            return .result(dialog: IntentDialog(stringLiteral:
                "Breakbread needs FinanceKit permission to read Apple Cash transactions. Enable it in Settings, or mark payments manually."
            ))
        case .matched(let count):
            if count == 0 {
                return .result(dialog: IntentDialog(stringLiteral: "No recent Apple Cash deposits matched your unpaid splits."))
            }
            return .result(dialog: IntentDialog(stringLiteral: "Marked \(count) payment\(count == 1 ? "" : "s") as settled from Apple Cash."))
        }
    }
}
