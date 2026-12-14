import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var displayName = ""
    @State private var venmoUsername = ""
    @State private var cashAppUsername = ""
    @AppStorage(UserPreferences.defaultTipPercentKey) private var defaultTipPercent: Double = TipPreset.twenty.rawValue
    @AppStorage(UserPreferences.hapticEnabledKey) private var hapticEnabled = true
    @State private var showDeleteAlert = false
    @State private var isDeletingAccount = false
    @State private var didLoadProfile = false
    @State private var financeKitStatus = "checking…"
    @State private var isMatchingAppleCash = false
    @State private var financeKitMessage: String?

    private let privacyPolicyURL = URL(string: "https://gold-hoodie-55b.notion.site/breakbread-privacy-policy-3500452f5b2080e1a1fafeb44ca2d844")!
    private let termsURL = URL(string: "https://gold-hoodie-55b.notion.site/breakbread-terms-of-conditions-3500452f5b2080649e1bcb6473f4574d")!

    var body: some View {
        ScrollView {
            VStack(spacing: BBSpacing.xl) {
                profileSection
                paymentAccountsSection
                appleCashMatchingSection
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

    // MARK: - Apple Cash matching (FinanceKit)

    private var appleCashMatchingSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("apple cash matching")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            BBCard {
                VStack(alignment: .leading, spacing: BBSpacing.md) {
                    Text("auto-mark friends as paid when Apple Cash deposits match unpaid splits. requires FinanceKit entitlement + permission.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)

                    HStack {
                        Text("status")
                            .font(BBFont.body)
                            .foregroundStyle(BBColor.primaryText)
                        Spacer()
                        Text(financeKitStatus)
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.secondaryText)
                    }

                    if let financeKitMessage {
                        Text(financeKitMessage)
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.secondaryText)
                    }

                    BBButton(
                        title: isMatchingAppleCash ? "matching…" : "match apple cash",
                        style: .secondary,
                        isLoading: isMatchingAppleCash
                    ) {
                        Task { await runAppleCashMatch() }
                    }
                    .disabled(isMatchingAppleCash)
                }
            }
        }
        .task { await refreshFinanceKitStatus() }
    }

    @MainActor
    private func refreshFinanceKitStatus() async {
        let supported = await FinanceKitSettlementService.shared.isSupportedOnThisDevice
        financeKitStatus = supported ? "available" : "unavailable on this device"
    }

    @MainActor
    private func runAppleCashMatch() async {
        isMatchingAppleCash = true
        financeKitMessage = nil
        let result = await FinanceKitSettlementService.shared.matchIncomingPayments(for: nil)
        switch result {
        case .unavailable:
            financeKitMessage = "FinanceKit isn’t available (entitlement, region, or OS)."
        case .denied:
            financeKitMessage = "Permission denied. Enable financial data access in Settings."
        case .matched(let count):
            financeKitMessage = count == 0
                ? "No matching deposits found."
                : "Marked \(count) payment\(count == 1 ? "" : "s") settled."
            if count > 0 { HapticManager.success() }
        }
        isMatchingAppleCash = false
        await refreshFinanceKitStatus()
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
                        Picker("", selection: defaultTipBinding) {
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

    private var defaultTipBinding: Binding<TipPreset> {
        Binding(
            get: { TipPreset(rawValue: defaultTipPercent) ?? .twenty },
            set: { defaultTipPercent = $0.rawValue }
        )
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
