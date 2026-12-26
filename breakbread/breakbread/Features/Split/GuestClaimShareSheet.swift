import SwiftUI

/// Share affordance for guest claim links. Visible only when `AppConfig.isGuestClaimEnabled`.
struct GuestClaimShareRow: View {
    @Environment(SplitFlowViewModel.self) private var vm

    var body: some View {
        if AppConfig.isGuestClaimEnabled {
            VStack(alignment: .leading, spacing: BBSpacing.sm) {
                hairline

                if let url = claimURL {
                    ShareLink(item: url, subject: Text("claim your items"), message: Text(shareMessage(url))) {
                        HStack {
                            Text("share claim link")
                                .font(BBFont.bodyBold)
                                .foregroundStyle(BBColor.primaryText)
                            Spacer()
                            Text("friends · any phone")
                                .font(BBFont.caption)
                                .foregroundStyle(BBColor.secondaryText)
                        }
                        .padding(.vertical, BBSpacing.md)
                    }
                    .simultaneousGesture(TapGesture().onEnded {
                        Analytics.shared.track(.shareTapped(channel: "guest_claim"))
                    })

                    Text("friends open the link, claim dishes, and you pull their picks back when hosting is live.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("claim link unavailable — add items first")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                        .padding(.vertical, BBSpacing.sm)
                }

                hairline
            }
        }
    }

    private var claimURL: URL? {
        guard !vm.lineItems.isEmpty else { return nil }
        let session = GuestClaimSession(from: vm)
        return GuestClaimURLBuilder.claimURL(for: session)
    }

    private func shareMessage(_ url: URL) -> String {
        let place = vm.restaurant?.name ?? "dinner"
        return "claim your items from \(place.lowercased()) — \(url.absoluteString)"
    }

    private var hairline: some View {
        Rectangle()
            .fill(BBColor.border)
            .frame(height: 1)
    }
}

/// In-app preview of a decoded guest claim session (scaffold; merge-back needs hosting).
struct GuestClaimPreviewView: View {
    let session: GuestClaimSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BBSpacing.lg) {
                Text("claim")
                    .font(BBFont.courier(28, weight: .bold))
                    .foregroundStyle(BBColor.primaryText)

                if let place = session.restaurantName {
                    Text(place.lowercased())
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                }

                Text("scaffold only — claims won’t sync back until companion hosting is live.")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                Rectangle()
                    .fill(BBColor.border)
                    .frame(height: 1)

                ForEach(session.items) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name.lowercased())
                                .font(BBFont.body)
                                .foregroundStyle(BBColor.primaryText)
                            Text("qty \(item.quantity)")
                                .font(BBFont.caption)
                                .foregroundStyle(BBColor.secondaryText)
                        }
                        Spacer()
                        Text(CurrencyFormatter.formatShort(item.price))
                            .font(BBFont.bodyBold)
                            .foregroundStyle(BBColor.primaryText)
                    }
                    .padding(.vertical, BBSpacing.sm)
                    Rectangle()
                        .fill(BBColor.border)
                        .frame(height: 1)
                }
            }
            .padding(BBSpacing.lg)
        }
        .background(BBColor.background)
        .navigationTitle("guest claim")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    let vm = SplitFlowViewModel()
    vm.lineItems = [LineItem(name: "Pasta", quantity: 1, price: 24)]
    return GuestClaimShareRow()
        .environment(vm)
        .padding()
}
