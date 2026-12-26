import AppIntents
import SwiftUI

// Card snippets require the assistant AI Developer Preview APIs (iOS 27.3+ / Xcode 27.3+).
@available(iOS 27.3, *)
extension SplitEntity: SnippetRepresentableEntity {
    static var snippet: some EntitySnippetContent<SplitEntity> {
        CardSnippet(supportedFamilies: [.standard]) { split, _ in
            SplitSnippetCard(
                restaurantName: split.restaurantName,
                totalFormatted: split.totalFormatted,
                summaryLine: split.summaryLine,
                tipPercent: split.tipPercent
            )
        }
    }
}

@available(iOS 27.3, *)
extension ReceiptSplitEntity: SnippetRepresentableEntity {
    static var snippet: some EntitySnippetContent<ReceiptSplitEntity> {
        CardSnippet(supportedFamilies: [.standard]) { receipt, _ in
            ReceiptSnippetCard(
                vendorName: receipt.vendorName,
                detailLine: receipt.detailLine,
                totalFormatted: receipt.totalFormatted
            )
        }
    }
}
