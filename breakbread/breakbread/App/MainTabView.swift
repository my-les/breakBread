import SwiftUI
import SwiftData

struct MainTabView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router

        TabView(selection: $router.selectedTab) {
            Tab("home", systemImage: "house.fill", value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    HomeView()
                        .navigationDestination(for: Route.self) { route in
                            routeView(route)
                        }
                }
            }

            Tab("profile", systemImage: "person.fill", value: AppTab.profile) {
                NavigationStack(path: $router.profilePath) {
                    ProfileView()
                        .navigationDestination(for: Route.self) { route in
                            routeView(route)
                        }
                }
            }
        }
        .tint(BBColor.primaryText)
    }

    @ViewBuilder
    private func routeView(_ route: Route) -> some View {
        switch route {
        case .splitHistory:
            SplitHistoryView()
        case .splitDetail(let splitID):
            SavedSplitDetailView(splitID: splitID)
        case .spendingTracker:
            SpendingTrackerView()
        case .gamesHub:
            WhoPaysView(partyID: nil)
        case .whoPays(let partyID):
            WhoPaysView(partyID: partyID)
        case .partyDetail(let partyID):
            PartyDetailView(partyID: partyID)
        case .guessTheBill:
            GuessTheBillView()
        case .randomPayer:
            RandomPayerView()
        case .latePenalty:
            LatePenaltyView()
        case .quickTip:
            ProfileQuickTipLauncher()
        case .profile:
            ProfileView()
        case .settings:
            SettingsView()
        case .savedParties:
            SavedPartiesView()
        case .favorites:
            FavoritesView()
        case .wishlist:
            WishlistView()
        }
    }
}

/// Launches the standalone quick tip flow from profile (no live split).
private struct ProfileQuickTipLauncher: View {
    @Environment(AppState.self) private var appState
    @Environment(Router.self) private var router
    @State private var splitVM = SplitFlowViewModel()
    @State private var showing = false

    var body: some View {
        Color.clear
            .background(BBColor.background)
            .onAppear {
                guard !showing else { return }
                splitVM.reset()
                splitVM.syncCurrentUserName(appState.currentUser.displayName)
                splitVM.prepareQuickTipMembers(count: 2)
                splitVM.currentStep = .quickTip
                splitVM.isQuickTipFlow = true
                showing = true
            }
            .fullScreenCover(isPresented: $showing, onDismiss: {
                router.pop()
            }) {
                SplitFlowView()
                    .environment(splitVM)
            }
    }
}

// MARK: - Favorites View (breakbread+ feature)

struct FavoritesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FavoriteRestaurant.addedAt, order: .reverse) private var favorites: [FavoriteRestaurant]

    @State private var searchText = ""
    @State private var results: [Restaurant] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: BBSpacing.lg) {
            BBSearchField(text: $searchText, placeholder: "search restaurants")
                .padding(.horizontal, BBSpacing.lg)

            if isSearching {
                ProgressView().padding(.top, BBSpacing.md)
            } else if !searchText.isEmpty {
                searchResultsList
            } else {
                savedFavoritesList
            }
        }
        .background(BBColor.background)
        .navigationTitle("favorites")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: searchText) { _, query in
            searchTask?.cancel()
            guard !query.isEmpty else {
                results = []
                return
            }
            searchTask = Task {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                await search(query)
            }
        }
        .onDisappear {
            searchTask?.cancel()
        }
    }

    private var savedFavoritesList: some View {
        Group {
            if favorites.isEmpty {
                VStack(spacing: BBSpacing.sm) {
                    Spacer()
                    Image(systemName: "heart")
                        .font(.system(size: 48, weight: .light))
                        .foregroundStyle(BBColor.secondaryText)
                    Text("no favorites yet")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                    Text("search above to add favorites")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                    Spacer()
                }
            } else {
                List {
                    ForEach(favorites) { favorite in
                        let restaurant = favorite.toRestaurant()
                        restaurantRow(restaurant, isSaved: true) {
                            modelContext.delete(favorite)
                            HapticManager.tap()
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private var searchResultsList: some View {
        List {
            ForEach(results) { restaurant in
                let isSaved = favorites.contains(where: { $0.placeId == restaurant.id })
                restaurantRow(restaurant, isSaved: isSaved) {
                    toggleFavorite(restaurant: restaurant, isSaved: isSaved)
                }
            }
        }
        .listStyle(.plain)
    }

    private func restaurantRow(_ restaurant: Restaurant, isSaved: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: BBSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(restaurant.name)
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
                Text(restaurant.address)
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }

            Spacer()

            Button(isSaved ? "remove" : "save") { action() }
                .font(BBFont.captionBold)
                .foregroundStyle(isSaved ? BBColor.secondaryText : BBColor.onAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSaved ? BBColor.cardSurface : BBColor.accent)
                .clipShape(Capsule())
        }
        .padding(.vertical, BBSpacing.xs)
    }

    private func toggleFavorite(restaurant: Restaurant, isSaved: Bool) {
        if isSaved {
            if let existing = favorites.first(where: { $0.placeId == restaurant.id }) {
                modelContext.delete(existing)
            }
        } else {
            modelContext.insert(FavoriteRestaurant(restaurant: restaurant))
        }
        HapticManager.tap()
    }

    private func search(_ query: String) async {
        isSearching = true
        defer { isSearching = false }
        results = (try? await PlacesService.shared.searchRestaurants(query: query)) ?? []
    }
}

// MARK: - Wishlist View (breakbread+ feature)

struct WishlistView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WishlistRestaurant.addedAt, order: .reverse) private var wishlist: [WishlistRestaurant]

    @State private var searchText = ""
    @State private var cityText = ""
    @State private var results: [Restaurant] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: BBSpacing.lg) {
            VStack(spacing: BBSpacing.sm) {
                BBSearchField(text: $searchText, placeholder: "search restaurants")
                BBInputField(label: "CITY (OPTIONAL)", text: $cityText, placeholder: "los angeles")
            }
            .padding(.horizontal, BBSpacing.lg)

            if isSearching {
                ProgressView().padding(.top, BBSpacing.md)
            } else if !searchText.isEmpty {
                searchResultsList
            } else {
                savedWishlistList
            }
        }
        .background(BBColor.background)
        .navigationTitle("wishlist")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: searchText) { _, query in
            searchTask?.cancel()
            guard !query.isEmpty else {
                results = []
                return
            }
            searchTask = Task {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                await search(query)
            }
        }
        .onDisappear {
            searchTask?.cancel()
        }
    }

    private var savedWishlistList: some View {
        Group {
            if wishlist.isEmpty {
                VStack(spacing: BBSpacing.sm) {
                    Spacer()
                    Image(systemName: "bookmark")
                        .font(.system(size: 48, weight: .light))
                        .foregroundStyle(BBColor.secondaryText)
                    Text("no wishlist items")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                    Text("search above to add places")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                    Spacer()
                }
            } else {
                List {
                    ForEach(wishlist) { item in
                        let restaurant = Restaurant(
                            id: item.placeId,
                            name: item.name,
                            address: item.address,
                            category: item.category
                        )
                        restaurantRow(restaurant, city: item.city, isSaved: true) {
                            modelContext.delete(item)
                            HapticManager.tap()
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private var searchResultsList: some View {
        List {
            ForEach(results) { restaurant in
                let isSaved = wishlist.contains(where: { $0.placeId == restaurant.id })
                restaurantRow(restaurant, city: cityText, isSaved: isSaved) {
                    toggleWishlist(restaurant: restaurant, isSaved: isSaved)
                }
            }
        }
        .listStyle(.plain)
    }

    private func restaurantRow(_ restaurant: Restaurant, city: String, isSaved: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: BBSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(restaurant.name)
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
                Text(restaurant.address)
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
                if !city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(city)
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.secondaryText)
                }
            }

            Spacer()

            Button(isSaved ? "remove" : "save") { action() }
                .font(BBFont.captionBold)
                .foregroundStyle(isSaved ? BBColor.secondaryText : BBColor.onAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSaved ? BBColor.cardSurface : BBColor.accent)
                .clipShape(Capsule())
        }
        .padding(.vertical, BBSpacing.xs)
    }

    private func toggleWishlist(restaurant: Restaurant, isSaved: Bool) {
        if isSaved {
            if let existing = wishlist.first(where: { $0.placeId == restaurant.id }) {
                modelContext.delete(existing)
            }
        } else {
            let city = cityText.trimmingCharacters(in: .whitespacesAndNewlines)
            modelContext.insert(WishlistRestaurant(restaurant: restaurant, city: city))
        }
        HapticManager.tap()
    }

    private func search(_ query: String) async {
        isSearching = true
        defer { isSearching = false }
        results = (try? await PlacesService.shared.searchRestaurants(query: query)) ?? []
    }
}

#Preview {
    MainTabView()
        .environment(Router())
        .environment(AppState())
        .modelContainer(for: [SavedSplit.self, SavedParty.self, FavoriteRestaurant.self, WishlistRestaurant.self], inMemory: true)
}
