import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var displayName = ""
    @State private var venmoUsername = ""
    @State private var cashAppUsername = ""
    @State private var defaultTip: TipPreset = .twenty
    @State private var hapticEnabled = true
    @State private var showDeleteAlert = false
    @State private var isDeletingAccount = false
    @State private var didLoadProfile = false

    private let privacyPolicyURL = URL(string: "https://gold-hoodie-55b.notion.site/breakbread-privacy-policy-3500452f5b2080e1a1fafeb44ca2d844")!
    private let termsURL = URL(string: "https://gold-hoodie-55b.notion.site/breakbread-terms-of-conditions-3500452f5b2080649e1bcb6473f4574d")!

    var body: some View {
        ScrollView {
            VStack(spacing: BBSpacing.xl) {
                profileSection
                paymentAccountsSection
                preferencesSection
                legalSection
                accountSection
            }
            .padding(.horizontal, BBSpacing.lg)
            .padding(.top, BBSpacing.md)
            .padding(.bottom, BBSpacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(BBColor.background)
        .navigationTitle("settings")
        .navigationBarTitleDisplayMode(.inline)
        .alert("delete account?", isPresented: $showDeleteAlert) {
            Button("cancel", role: .cancel) { }
            Button("delete", role: .destructive) {
                deleteAccount()
            }
        } message: {
            Text("this deletes your local breakbread data on this device and signs you out.")
        }
        .onAppear { loadProfileIfNeeded() }
        .dismissKeyboardOnTap()
    }

    // MARK: - Profile

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("profile")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            BBInputField(
                label: "NAME / NICKNAME",
                text: $displayName,
                placeholder: "how friends see you"
            )
        }
    }

    // MARK: - Payment Accounts

    private var paymentAccountsSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("payment accounts")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            BBInputField(
                label: "VENMO USERNAME",
                text: $venmoUsername,
                placeholder: "@username"
            )

            BBInputField(
                label: "CASH APP",
                text: $cashAppUsername,
                placeholder: "$cashtag"
            )

            BBButton(title: "save profile", style: .secondary) {
                saveProfile()
            }
        }
    }

    // MARK: - Preferences

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("preferences")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            BBCard {
                VStack(spacing: BBSpacing.md) {
                    HStack {
                        Text("default tip")
                            .font(BBFont.body)
                            .foregroundStyle(BBColor.primaryText)
                        Spacer()
                        Picker("", selection: $defaultTip) {
                            ForEach(TipPreset.allCases) { preset in
                                Text(preset.label).tag(preset)
                            }
                        }
                        .pickerStyle(.menu)
                        .font(BBFont.body)
                    }

                    Divider()

                    Toggle(isOn: $hapticEnabled) {
                        Text("haptic feedback")
                            .font(BBFont.body)
                            .foregroundStyle(BBColor.primaryText)
                    }
                    .tint(BBColor.accent)
                }
            }
        }
    }

    // MARK: - Account

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("legal")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            BBCard {
                VStack(spacing: BBSpacing.md) {
                    Link(destination: privacyPolicyURL) {
                        legalRow(title: "privacy policy")
                    }
                    .buttonStyle(.plain)

                    Divider()

                    Link(destination: termsURL) {
                        legalRow(title: "terms & conditions")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func legalRow(title: String) -> some View {
        HStack {
            Text(title)
                .font(BBFont.body)
                .foregroundStyle(BBColor.primaryText)
            Spacer()
            Image(systemName: "arrow.up.right.square")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(BBColor.secondaryText)
        }
    }

    private var accountSection: some View {
        VStack(spacing: BBSpacing.md) {
            if appState.canSignOut {
                BBButton(title: "sign out", style: .secondary) {
                    appState.signOut()
                }

                BBButton(
                    title: isDeletingAccount ? "deleting..." : "delete account",
                    style: .destructive,
                    isLoading: isDeletingAccount
                ) {
                    showDeleteAlert = true
                }
                .disabled(isDeletingAccount)
            } else if appState.isGuestSession {
                BBButton(title: "sign in with apple", style: .secondary) {
                    appState.signOut()
                }
            }
        }
        .padding(.top, BBSpacing.lg)
    }

    private func deleteAccount() {
        guard !isDeletingAccount else { return }
        isDeletingAccount = true

        // Remove locally persisted app data for this user.
        deleteAll(SavedSplit.self)
        deleteAll(SavedParty.self)
        deleteAll(CrowdsourcedMenuItem.self)

        ReminderService.shared.cancelAllReminders()
        appState.signOut()
        dismiss()
        isDeletingAccount = false
    }

    private func deleteAll<T: PersistentModel>(_ type: T.Type) {
        let descriptor = FetchDescriptor<T>()
        if let items = try? modelContext.fetch(descriptor) {
            for item in items {
                modelContext.delete(item)
            }
        }
    }

    private func loadProfileIfNeeded() {
        guard !didLoadProfile else { return }
        didLoadProfile = true
        displayName = appState.currentUser.displayName
        venmoUsername = appState.currentUser.venmoUsername ?? ""
        cashAppUsername = appState.currentUser.cashAppUsername ?? ""
    }

    private func saveProfile() {
        appState.updateDisplayName(displayName)
        appState.updatePaymentHandles(
            venmoUsername: venmoUsername,
            cashAppUsername: cashAppUsername
        )
        HapticManager.success()
    }
}

#Preview {
    NavigationStack {
        SettingsView()
            .environment(AppState())
    }
}
