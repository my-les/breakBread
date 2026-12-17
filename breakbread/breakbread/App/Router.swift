import Foundation
import SwiftUI

enum Route: Hashable {
    case splitHistory
    case splitDetail(UUID)
    case spendingTracker
    case gamesHub
    case whoPays(partyID: UUID?)
    case partyDetail(UUID)
    case guessTheBill
    case randomPayer
    case latePenalty
    case quickTip
    case profile
    case settings
    case savedParties
    case favorites
    case wishlist
}

enum AppTab: Hashable {
    case home
    case profile
}

@Observable
class Router {
    var selectedTab: AppTab = .home
    var homePath = NavigationPath()
    var profilePath = NavigationPath()

    func push(_ route: Route) {
        switch selectedTab {
        case .home:
            homePath.append(route)
        case .profile:
            profilePath.append(route)
        }
    }

    func pop() {
        switch selectedTab {
        case .home where !homePath.isEmpty:
            homePath.removeLast()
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
        case .profile:
            profilePath = NavigationPath()
        }
    }
}
