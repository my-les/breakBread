import AppIntents
import Foundation

@available(iOS 27.3, *)
@AppIntent(.tool)
struct AddPeopleToSplitIntent: AppIntent {
    static let title: LocalizedStringResource = "Add People to Split"
    static let description = IntentDescription(
        "Adds friends to the current or a new breakbread party so their shares can be calculated. Prefer this when someone names people to include on a bill.",
        categoryName: "Party"
    )
    static let openAppWhenRun = true

    @Parameter(
        title: "Names",
        description: "Comma-separated names of people to add, for example \"Alex, Jordan, Sam\"."
    )
    var names: String

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$names) to the split") {
            \.$names
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let parsed = names
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !parsed.isEmpty else {
            throw $names.needsValueError("Who should I add to the breakbread split?")
        }

        await MainActor.run {
            BreakbreadIntentNavigation.shared.enqueue(.openPartySetup)
            NotificationCenter.default.post(
                name: .breakbreadAddPeopleRequested,
                object: nil,
                userInfo: ["names": parsed]
            )
        }

        let list = parsed.joined(separator: ", ")
        return .result(dialog: IntentDialog(stringLiteral: "Adding \(list) to your breakbread party."))
    }
}

extension Notification.Name {
    static let breakbreadAddPeopleRequested = Notification.Name("breakbread.addPeopleRequested")
}
