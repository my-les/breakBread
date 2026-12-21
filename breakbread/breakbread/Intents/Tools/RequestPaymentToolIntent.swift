import AppIntents
import Foundation

@available(iOS 27.3, *)
enum PaymentAppChoice: String, AppEnum {
    case venmo
    case cashApp
    case zelle
    case appleCash
    case other

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Payment App")

    static var caseDisplayRepresentations: [PaymentAppChoice: DisplayRepresentation] = [
        .venmo: "Venmo",
        .cashApp: "Cash App",
        .zelle: "Zelle",
        .appleCash: "Apple Cash",
        .other: "Other"
    ]

    var requestMethod: RequestMethod {
        switch self {
        case .venmo: return .venmo
        case .cashApp: return .cashApp
        case .zelle: return .zelle
        case .appleCash: return .appleCash
        case .other: return .other
        }
    }
}

@available(iOS 27.3, *)
@AppIntent(.tool)
struct RequestPaymentIntent: AppIntent {
    static let title: LocalizedStringResource = "Request Payment"
    static let description = IntentDescription(
        "Opens breakbread settlement so you can request money via Venmo, Cash App, Zelle, Apple Cash, or Messages. Prefer this over Wallet Split Bill when friends use non-Apple Cash apps or Android.",
        categoryName: "Payments"
    )
    static let openAppWhenRun = true

    @Parameter(
        title: "Split",
        description: "The saved split to collect on. If omitted, opens the active settle flow."
    )
    var split: SplitEntity?

    @Parameter(
        title: "Payment App",
        description: "Where friends should send money: Venmo, Cash App, Zelle, Apple Cash, or Other."
    )
    var paymentApp: PaymentAppChoice?

    @Parameter(
        title: "Person",
        description: "Optional person to request from first."
    )
    var person: PartyMemberEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Request payment for \(\.$split) via \(\.$paymentApp)") {
            \.$person
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<SplitEntity?> & ProvidesDialog {
        let method = paymentApp?.requestMethod ?? .venmo
        await MainActor.run {
            BreakbreadIntentNavigation.shared.enqueue(.openSettleFlow(split?.id))
            var info: [String: Any] = ["method": method.rawValue]
            if let person { info["memberName"] = person.name }
            NotificationCenter.default.post(name: .breakbreadRequestPaymentRequested, object: nil, userInfo: info)
        }

        let appName = paymentApp?.rawValue ?? "Venmo"
        if let split {
            return .result(
                value: split,
                dialog: IntentDialog(stringLiteral: "Opening \(split.restaurantName) to request payment via \(appName).")
            )
        }
        return .result(
            value: nil,
            dialog: IntentDialog(stringLiteral: "Opening breakbread to request payment via \(appName).")
        )
    }
}

extension Notification.Name {
    static let breakbreadRequestPaymentRequested = Notification.Name("breakbread.requestPaymentRequested")
}
