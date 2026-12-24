import Foundation
import SwiftUI

enum Route: Hashable {
    case splitHistory
    case splitDetail(UUID)
    case spendingTracker
    case gamesHub
    case guessTheBill
    case randomPayer
    case latePenalty
    case profile
    case settings
    case savedParties
    case favorites
    case wishlist
}

enum AppTab: Hashable {
    case home
    case games
    case profile
}

@Observable
class Router {
    var selectedTab: AppTab = .home
    var homePath = NavigationPath()
    var gamesPath = NavigationPath()
    var profilePath = NavigationPath()

    func push(_ route: Route) {
        switch selectedTab {
        case .home:
            homePath.append(route)
        case .games:
            gamesPath.append(route)
        case .profile:
            profilePath.append(route)
        }
    }

    func pop() {
        switch selectedTab {
        case .home where !homePath.isEmpty:
            homePath.removeLast()
        case .games where !gamesPath.isEmpty:
            gamesPath.removeLast()
        case .profile where !profilePath.isEmpty:
            profilePath.removeLast()
        default:
            break
        }
    }

    func popToRoot() {
        switch selectedTab {
        case .home:
            homePath = NavigationPath()
        case .games:
            gamesPath = NavigationPath()
        case .profile:
            profilePath = NavigationPath()
        }
    }

    /// Jump to the games tab (and optionally open a specific game route).
    func openGames(route: Route? = nil) {
        selectedTab = .games
        gamesPath = NavigationPath()
        if let route {
            gamesPath.append(route)
        }
    }
}
