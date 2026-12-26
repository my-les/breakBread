import AppIntents
import Foundation

@available(iOS 27.3, *)
@AppIntent(.tool)
struct AssignItemsIntent: AppIntent {
    static let title: LocalizedStringResource = "Assign Split Items"
    static let description = IntentDescription(
        "Opens breakbread item assignment so each person can claim the dishes they ordered. Use after a receipt has been scanned or items exist on a split.",
        categoryName: "Splits"
    )
    static let openAppWhenRun = true

    @Parameter(
        title: "Split",
        description: "Optional saved split to open. If omitted, opens assignment on the active split flow."
    )
    var split: SplitEntity?

    @Parameter(
        title: "Person",
        description: "Optional person whose items should be highlighted first."
    )
    var person: PartyMemberEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Assign items on \(\.$split)") {
            \.$person
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<SplitEntity?> & ProvidesDialog {
        let splitID = split?.id
        await MainActor.run {
            BreakbreadIntentNavigation.shared.enqueue(.openAssignItems(splitID))
            if let person {
                NotificationCenter.default.post(
                    name: .breakbreadFocusMemberRequested,
                    object: nil,
                    userInfo: ["memberName": person.name]
                )
            }
        }

        if let split {
            let message: String
            if let person {
                message = "Opening \(split.restaurantName) so \(person.name) can claim items."
            } else {
                message = "Opening \(split.restaurantName) to assign items."
            }
            return .result(value: split, dialog: IntentDialog(stringLiteral: message))
        }

        return .result(
            value: nil,
            dialog: IntentDialog(stringLiteral: "Opening breakbread to assign items.")
        )
    }
}

extension Notification.Name {
    static let breakbreadFocusMemberRequested = Notification.Name("breakbread.focusMemberRequested")
}
