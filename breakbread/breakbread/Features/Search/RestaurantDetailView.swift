import SwiftUI
import SwiftData

struct RestaurantDetailView: View {
    let restaurant: Restaurant
    var onSelectForSplit: (() -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @Query private var favorites: [FavoriteRestaurant]
    @Query private var wishlist: [WishlistRestaurant]

    private var isFavorite: Bool {
        favorites.contains { $0.placeId == restaurant.id }
    }

    private var isWishlisted: Bool {
        wishlist.contains { $0.placeId == restaurant.id }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BBSpacing.xl) {
                headerImage
                restaurantInfo
                actionButtons
                bookingLinks
                detailsSection

                if let onSelectForSplit {
                    BBButton(title: "use for this split") {
                        HapticManager.tap()
                        onSelectForSplit()
                        dismiss()
                    }
                    .padding(.horizontal, BBSpacing.lg)
                }
            }
            .padding(.bottom, BBSpacing.xxl)
        }
        .background(BBColor.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("close") { dismiss() }
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }
        }
    }

    private var headerImage: some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle()
                .fill(BBColor.cardSurface)
                .frame(height: 200)
                .overlay {
                    Text(String(restaurant.name.prefix(1)))
                        .font(BBFont.courier(72, weight: .bold))
                        .foregroundStyle(BBColor.border)
                }
        }
    }

    private var restaurantInfo: some View {
        VStack(alignment: .leading, spacing: BBSpacing.sm) {
            Text(restaurant.name)
                .font(BBFont.title)
                .foregroundStyle(BBColor.primaryText)

            HStack(spacing: BBSpacing.sm) {
                Label(restaurant.category.isEmpty ? "restaurant" : restaurant.category, systemImage: "fork.knife")
                Text("·")
                Text(restaurant.priceLevelString)
                if restaurant.rating > 0 {
                    Text("·")
                    Label(String(format: "%.1f", restaurant.rating), systemImage: "star.fill")
                }
            }
            .font(BBFont.caption)
            .foregroundStyle(BBColor.secondaryText)

            if !restaurant.address.isEmpty {
                Text(restaurant.address)
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    private var actionButtons: some View {
        HStack(spacing: BBSpacing.sm) {
            Button {
                toggleFavorite()
            } label: {
                Label(
                    isFavorite ? "saved" : "save",
                    systemImage: isFavorite ? "heart.fill" : "heart"
                )
                .font(BBFont.captionBold)
                .foregroundStyle(isFavorite ? BBColor.error : BBColor.primaryText)
                .padding(.horizontal, BBSpacing.md)
                .padding(.vertical, BBSpacing.sm)
                .background(BBColor.cardSurface)
                .clipShape(Capsule())
            }

            Button {
                toggleWishlist()
            } label: {
                Label(
                    isWishlisted ? "wishlisted" : "wishlist",
                    systemImage: isWishlisted ? "bookmark.fill" : "bookmark"
                )
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.primaryText)
                .padding(.horizontal, BBSpacing.md)
                .padding(.vertical, BBSpacing.sm)
                .background(BBColor.cardSurface)
                .clipShape(Capsule())
            }

            Spacer()
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    private var bookingLinks: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("open in")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            VStack(spacing: BBSpacing.sm) {
                linkRow(title: "apple maps", subtitle: "directions & place card") {
                    openMaps()
                }
                linkRow(title: "opentable", subtitle: "search reservations") {
                    openSearchURL(host: "www.opentable.com", path: "/s", queryKey: "term")
                }
                linkRow(title: "resy", subtitle: "search reservations") {
                    openSearchURL(host: "resy.com", path: "/cities", queryKey: "query")
                }
            }
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    private func linkRow(title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                    Text(subtitle)
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.secondaryText)
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(BBColor.secondaryText)
            }
            .padding(BBSpacing.md)
            .background(BBColor.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: BBRadius.md))
        }
        .buttonStyle(.plain)
    }

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("details")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            BBCard {
                VStack(alignment: .leading, spacing: BBSpacing.md) {
                    if !restaurant.address.isEmpty {
                        detailRow(icon: "mappin", text: restaurant.address)
                    }
                    detailRow(icon: "tag.fill", text: restaurant.category.isEmpty ? "restaurant" : restaurant.category)
                    detailRow(icon: "dollarsign.circle", text: restaurant.priceLevelString)
                    if restaurant.rating > 0 {
                        detailRow(icon: "star.fill", text: "\(String(format: "%.1f", restaurant.rating)) rating")
                    }
                }
            }
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    private func detailRow(icon: String, text: String) -> some View {
        HStack(spacing: BBSpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(BBColor.secondaryText)
                .frame(width: 20)
            Text(text)
                .font(BBFont.body)
                .foregroundStyle(BBColor.primaryText)
        }
    }

    private func toggleFavorite() {
        if let existing = favorites.first(where: { $0.placeId == restaurant.id }) {
            modelContext.delete(existing)
        } else {
            modelContext.insert(FavoriteRestaurant(restaurant: restaurant))
        }
        try? modelContext.save()
        HapticManager.tap()
    }

    private func toggleWishlist() {
        if let existing = wishlist.first(where: { $0.placeId == restaurant.id }) {
            modelContext.delete(existing)
        } else {
            modelContext.insert(WishlistRestaurant(restaurant: restaurant))
        }
        try? modelContext.save()
        HapticManager.tap()
    }

    private func openMaps() {
        var components = URLComponents(string: "https://maps.apple.com/")
        var items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: restaurant.name)
        ]
        if !restaurant.address.isEmpty {
            items = [URLQueryItem(name: "address", value: "\(restaurant.name), \(restaurant.address)")]
        }
        if restaurant.latitude != 0 || restaurant.longitude != 0 {
            items.append(URLQueryItem(name: "ll", value: "\(restaurant.latitude),\(restaurant.longitude)"))
        }
        components?.queryItems = items
        if let url = components?.url {
            openURL(url)
        }
    }

    /// Plain web search URLs only — no unofficial OpenTable/Resy APIs.
    private func openSearchURL(host: String, path: String, queryKey: String) {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        let query = [restaurant.name, restaurant.address].filter { !$0.isEmpty }.joined(separator: " ")
        components.queryItems = [URLQueryItem(name: queryKey, value: query)]
        if let url = components.url {
            openURL(url)
        }
    }
}

#Preview {
    NavigationStack {
        RestaurantDetailView(
            restaurant: Restaurant(
                id: "1",
                name: "Carbone",
                address: "181 Thompson St, New York, NY",
                category: "Italian",
                priceLevel: 4,
                rating: 4.7
            )
        )
    }
}
