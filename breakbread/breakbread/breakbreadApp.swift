import SwiftUI
import SwiftData

@main
struct breakbreadApp: App {
    @State private var router = Router()
    @State private var appState = AppState()
    @State private var showSplash = true
    @State private var dataReady = false
    @State private var container: ModelContainer?

    var body: some Scene {
        WindowGroup {
            ZStack {
                if let container, dataReady {
                    Group {
                        if appState.isAuthenticated {
                            MainTabView()
                        } else {
                            OnboardingView()
                        }
                    }
                    .environment(router)
                    .environment(appState)
                    .modelContainer(container)
                }

                if showSplash {
                    SplashScreen()
                        .zIndex(1)
                }
            }
            .onAppear { startApp() }
            .onOpenURL { url in
                handleIncomingURL(url)
            }
        }
    }

    /// Guest-claim deep links (`breakbread://claim#…`). Full merge-back waits on companion hosting.
    private func handleIncomingURL(_ url: URL) {
        guard AppConfig.isGuestClaimEnabled else { return }
        guard url.scheme == "breakbread", url.host == "claim" else { return }
        let fragment = url.fragment ?? ""
        guard !fragment.isEmpty, GuestClaimURLBuilder.decode(fragmentOrPayload: fragment) != nil else { return }
        // Scaffold: payload validated. Surface wiring lands with companion hosting (Docs/GUEST_CLAIM.md).
        Analytics.shared.track(.shareTapped(channel: "guest_claim_open"))
    }

    private func startApp() {
        // Splash dismiss timer
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.easeOut(duration: 0.3)) {
                showSplash = false
            }
        }

        // SwiftData on background
        DispatchQueue.global(qos: .userInitiated).async {
            let c = try? ModelContainer(
                for: SavedSplit.self,
                SavedParty.self,
                CrowdsourcedMenuItem.self,
                FavoriteRestaurant.self,
                WishlistRestaurant.self
            )
            DispatchQueue.main.async {
                container = c
                dataReady = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            appState.checkAppleIDCredentialState()
        }
    }
}

struct SplashScreen: View {
    @State private var iconScale: CGFloat = 0.92
    private let iconSize: CGFloat = 160

    var body: some View {
        ZStack {
            BBColor.background
                .ignoresSafeArea()

            VStack(spacing: BBSpacing.lg) {
                // Creased-receipt AppIcon (dedicated `launch` imageset — AppIcon isn't loadable via UIImage)
                Image("launch")
                    .resizable()
                    .scaledToFit()
                    .frame(width: iconSize, height: iconSize)
                    .clipShape(RoundedRectangle(cornerRadius: iconSize * 0.2237, style: .continuous))
                    .scaleEffect(iconScale)

                Text("breakbread.")
                    .font(BBFont.courier(28, weight: .bold))
                    .foregroundStyle(BBColor.primaryText)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.1)) {
                iconScale = 1.0
            }
        }
    }
}
