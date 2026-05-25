import SwiftUI

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: BBSpacing.xl) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(BBColor.secondaryText)
                        .frame(width: 32, height: 32)
                }
            }
            .padding(.top, BBSpacing.md)

            Spacer()

            BBCard {
                VStack(spacing: BBSpacing.sm) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(BBColor.secondaryText)
                    Text("subscriptions coming soon")
                        .font(BBFont.sectionHeader)
                        .foregroundStyle(BBColor.primaryText)
                    Text("we’re improving this feature and will bring it back in a future update.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, BBSpacing.md)
            }
            .padding(.horizontal, BBSpacing.lg)

            Spacer()

            BBButton(title: "done", style: .secondary) { dismiss() }
                .padding(.horizontal, BBSpacing.lg)
                .padding(.bottom, BBSpacing.xl)
        }
        .background(BBColor.background)
    }
}

#Preview {
    PaywallView()
}
