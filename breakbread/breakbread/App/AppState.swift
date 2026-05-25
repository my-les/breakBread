import SwiftUI
import AuthenticationServices

@Observable
class AppState {
    var isAuthenticated: Bool
    var currentUser: UserProfile
    var isLoading = false
    var showOnboarding: Bool

    private static let userKey = "breakbread_current_user"
    private static let authKey = "breakbread_is_authenticated"

    var isGuestSession: Bool {
        isAuthenticated && currentUser.id == UserProfile.guest.id
    }

    var canSignOut: Bool {
        isAuthenticated && !isGuestSession
    }

    init() {
        let wasAuthenticated = UserDefaults.standard.bool(forKey: Self.authKey)

        if wasAuthenticated,
           let data = UserDefaults.standard.data(forKey: Self.userKey),
           let user = try? JSONDecoder().decode(UserProfile.self, from: data) {
            var normalized = user
            normalized.displayName = Self.normalizeDisplayName(user.displayName)
            self.currentUser = normalized
            self.isAuthenticated = true
            self.showOnboarding = false
        } else {
            self.currentUser = .guest
            self.isAuthenticated = false
            self.showOnboarding = true
        }
    }

    func signIn(user: UserProfile) {
        var normalized = user
        normalized.displayName = Self.normalizeDisplayName(user.displayName)
        currentUser = normalized
        isAuthenticated = true
        showOnboarding = false
        persistSession()
    }

    func signInAsGuest(displayName: String) {
        let guestUser = UserProfile(
            id: UserProfile.guest.id,
            displayName: Self.normalizeDisplayName(displayName),
            createdAt: .now
        )
        signIn(user: guestUser)
    }

    func updateDisplayName(_ name: String) {
        currentUser.displayName = Self.normalizeDisplayName(name)
        persistSession()
    }

    func updatePaymentHandles(venmoUsername: String?, cashAppUsername: String?) {
        currentUser.venmoUsername = normalizedOptionalHandle(venmoUsername)
        currentUser.cashAppUsername = normalizedOptionalHandle(cashAppUsername)
        persistSession()
    }

    func signOut() {
        currentUser = .guest
        isAuthenticated = false
        showOnboarding = true
        clearPersistedSession()
    }

    func checkAppleIDCredentialState() {
        guard !isGuestSession, isAuthenticated else { return }

        let provider = ASAuthorizationAppleIDProvider()
        provider.getCredentialState(forUserID: currentUser.id) { state, _ in
            DispatchQueue.main.async {
                switch state {
                case .authorized:
                    break
                case .revoked, .notFound:
                    self.signOut()
                default:
                    break
                }
            }
        }
    }

    // MARK: - Persistence

    private func persistSession() {
        UserDefaults.standard.set(true, forKey: Self.authKey)
        if let data = try? JSONEncoder().encode(currentUser) {
            UserDefaults.standard.set(data, forKey: Self.userKey)
        }
    }

    private func clearPersistedSession() {
        UserDefaults.standard.removeObject(forKey: Self.authKey)
        UserDefaults.standard.removeObject(forKey: Self.userKey)
    }

    private static func normalizeDisplayName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.caseInsensitiveCompare("you") == .orderedSame {
            return "Me"
        }
        return trimmed
    }

    private func normalizedOptionalHandle(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
