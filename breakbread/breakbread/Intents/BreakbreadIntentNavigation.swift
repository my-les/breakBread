import Foundation
import SwiftUI

/// Bridges App Intents / Visual Intelligence / Siri tools into the running UI.
@MainActor
@Observable
final class BreakbreadIntentNavigation {
    static let shared = BreakbreadIntentNavigation()

    enum Destination: Equatable {
        case startSplit(openReceiptCapture: Bool)
        case openSavedSplit(UUID)
        case openSettleFlow(UUID?)
        case openPartySetup
        case openAssignItems(UUID?)
        case openTipTax(UUID?)
    }

    private(set) var pending: Destination?
    var splitFlowPresented = false
    var preferReceiptCapture = false

    func enqueue(_ destination: Destination) {
        pending = destination
        switch destination {
        case .startSplit(let openReceipt):
            preferReceiptCapture = openReceipt
            splitFlowPresented = true
        case .openPartySetup:
            preferReceiptCapture = false
            splitFlowPresented = true
        default:
            break
        }
        NotificationCenter.default.post(name: .breakbreadIntentNavigation, object: destination)
    }

    func consume() -> Destination? {
        let value = pending
        pending = nil
        return value
    }
}

extension Notification.Name {
    static let breakbreadIntentNavigation = Notification.Name("breakbread.intentNavigation")
}
