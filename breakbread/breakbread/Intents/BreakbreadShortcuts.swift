import AppIntents

/// App Shortcuts for Spotlight, Action button, and the Shortcuts app.
/// Tool-marked intents (`.tool`) power assistant AI; these shortcuts keep the same actions
/// discoverable when the assistant prefers tools over classic App Shortcuts phrases.
@available(iOS 27.3, *)
struct BreakbreadShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartSplitFromReceiptIntent(),
            phrases: [
                "Split a bill with \(.applicationName)",
                "Scan a receipt in \(.applicationName)",
                "Start a split in \(.applicationName)",
                "Break bread with \(.applicationName)"
            ],
            shortTitle: "Split bill",
            systemImageName: "receipt"
        )

        AppShortcut(
            intent: StartEvenSplitIntent(),
            phrases: [
                "Even split with \(.applicationName)",
                "Split evenly in \(.applicationName)"
            ],
            shortTitle: "Even split",
            systemImageName: "divide"
        )

        AppShortcut(
            intent: AddPeopleToSplitIntent(),
            phrases: [
                "Add people in \(.applicationName)",
                "Add friends to my split in \(.applicationName)"
            ],
            shortTitle: "Add people",
            systemImageName: "person.badge.plus"
        )

        AppShortcut(
            intent: AssignItemsIntent(),
            phrases: [
                "Assign items in \(.applicationName)",
                "Who ordered what in \(.applicationName)"
            ],
            shortTitle: "Assign items",
            systemImageName: "checklist"
        )

        AppShortcut(
            intent: SplitTaxAndTipIntent(),
            phrases: [
                "Set tip in \(.applicationName)",
                "Add tax and tip in \(.applicationName)"
            ],
            shortTitle: "Tax & tip",
            systemImageName: "percent"
        )

        AppShortcut(
            intent: RequestPaymentIntent(),
            phrases: [
                "Request payment with \(.applicationName)",
                "Settle up in \(.applicationName)",
                "Venmo request with \(.applicationName)"
            ],
            shortTitle: "Request pay",
            systemImageName: "dollarsign.circle"
        )

        AppShortcut(
            intent: CheckPendingSettlementsIntent(),
            phrases: [
                "Who owes me in \(.applicationName)",
                "Pending splits in \(.applicationName)"
            ],
            shortTitle: "Who owes",
            systemImageName: "person.2"
        )

        AppShortcut(
            intent: MatchCashPaymentsIntent(),
            phrases: [
                "Match cash payments in \(.applicationName)",
                "Check payment deposits in \(.applicationName)"
            ],
            shortTitle: "Match Cash",
            systemImageName: "banknote"
        )
    }
}
