import SwiftUI
import SwiftData

/// Party-seeded games hub — the “who pays” opening ritual for a crew.
/// Reuses the PR #2 game screens with a `SplitGameSeed`.
struct WhoPaysView: View {
    let partyID: UUID?

    @Query(sort: \SavedParty.lastUsed, order: .reverse) private var parties: [SavedParty]
    @Query(sort: \SavedSplit.createdAt, order: .reverse) private var splits: [SavedSplit]

    private enum GamePath: String, Hashable, Identifiable {
        case guess, late, random
        var id: String { rawValue }
    }

    @State private var pendingGame: GamePath?

    private var party: SavedParty? {
        guard let partyID else { return nil }
        return parties.first(where: { $0.id == partyID })
    }

    private var seed: SplitGameSeed {
        if let party {
            let stats = PartyDiningAnalytics.stats(for: party, among: Array(splits))
            return SplitGameSeed(
                memberNames: party.getMembers().map(\.name),
                subtotal: stats.lastDinner?.total ?? 0,
                tax: 0
            )
        }
        return SplitGameSeed(memberNames: [], subtotal: 0, tax: 0)
    }

    private var hasEnoughPlayers: Bool {
        seed.memberNames.count >= 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BBSpacing.xl) {
            header
            hairline
            gamesList
            Spacer(minLength: 0)
        }
        .padding(.horizontal, BBSpacing.lg)
        .padding(.bottom, BBSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(BBColor.background)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $pendingGame) { game in
            switch game {
            case .guess:
                GuessTheBillView(seed: seed)
            case .late:
                LatePenaltyView(seed: seed)
            case .random:
                RandomPayerView(seed: seed)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: BBSpacing.sm) {
            Text("who pays")
                .font(BBFont.courier(32, weight: .bold))
                .foregroundStyle(BBColor.primaryText)
                .padding(.top, BBSpacing.md)

            if let party {
                Text(party.name.lowercased())
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
                    .tracking(1)
            }

            Text("opening ritual for tonight’s table.")
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
        }
    }

    private var gamesList: some View {
        VStack(spacing: 0) {
            gameRow(
                title: "guess the bill",
                subtitle: "closest to the total wins",
                game: .guess,
                requiresPlayers: true
            )
            hairline
            gameRow(
                title: "late = you pay",
                subtitle: "timer’s up — latecomers add to their share",
                game: .late,
                requiresPlayers: false
            )
            hairline
            gameRow(
                title: "checkout picker",
                subtitle: "spin to pick who handles the check",
                game: .random,
                requiresPlayers: false
            )
            hairline
        }
    }

    private func gameRow(
        title: String,
        subtitle: String,
        game: GamePath,
        requiresPlayers: Bool
    ) -> some View {
        let disabled = requiresPlayers && !hasEnoughPlayers
        return Button {
            pendingGame = game
            Analytics.shared.track(.gamePlayed(name: title))
            HapticManager.tap()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
                Text(subtitle)
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, BBSpacing.md)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
    }

    private var hairline: some View {
        Rectangle()
            .fill(BBColor.border)
            .frame(height: 1)
    }
}

#Preview("empty") {
    NavigationStack {
        WhoPaysView(partyID: nil)
    }
    .modelContainer(for: [SavedSplit.self, SavedParty.self], inMemory: true)
}
