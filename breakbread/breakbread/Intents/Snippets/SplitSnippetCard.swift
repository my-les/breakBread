import SwiftUI

/// Branded, static snippet content for assistant card archives.
/// Keep content synchronous — no async image loads or state animations.
struct SplitSnippetCard: View {
    let restaurantName: String
    let totalFormatted: String
    let summaryLine: String
    let tipPercent: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("breakbread.")
                .font(.custom("CourierNewPS-BoldMT", size: 13))
                .foregroundStyle(Color(red: 0.133, green: 0.133, blue: 0.133))
                .tracking(0.5)

            Text(restaurantName)
                .font(.custom("CourierNewPS-BoldMT", size: 20))
                .foregroundStyle(Color(red: 0.133, green: 0.133, blue: 0.133))
                .lineLimit(2)

            Text(totalFormatted)
                .font(.custom("CourierNewPS-BoldMT", size: 28))
                .foregroundStyle(Color(red: 0.133, green: 0.133, blue: 0.133))

            Text(summaryLine)
                .font(.custom("CourierNewPSMT", size: 13))
                .foregroundStyle(Color(red: 0.4, green: 0.4, blue: 0.4))
                .lineLimit(2)

            Text("tip \(Int(tipPercent))%")
                .font(.custom("CourierNewPSMT", size: 11))
                .foregroundStyle(Color(red: 0.4, green: 0.4, blue: 0.4))
                .tracking(1)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
    }
}

struct ReceiptSnippetCard: View {
    let vendorName: String
    let detailLine: String
    let totalFormatted: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("breakbread.")
                .font(.custom("CourierNewPS-BoldMT", size: 13))
                .foregroundStyle(Color(red: 0.133, green: 0.133, blue: 0.133))

            Text(vendorName)
                .font(.custom("CourierNewPS-BoldMT", size: 20))
                .foregroundStyle(Color(red: 0.133, green: 0.133, blue: 0.133))
                .lineLimit(2)

            if totalFormatted != "$0.00", totalFormatted != "$0" {
                Text(totalFormatted)
                    .font(.custom("CourierNewPS-BoldMT", size: 24))
                    .foregroundStyle(Color(red: 0.133, green: 0.133, blue: 0.133))
            }

            Text(detailLine)
                .font(.custom("CourierNewPSMT", size: 13))
                .foregroundStyle(Color(red: 0.4, green: 0.4, blue: 0.4))
                .lineLimit(2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
    }
}
