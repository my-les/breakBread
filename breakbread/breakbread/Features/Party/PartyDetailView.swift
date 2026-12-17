import SwiftUI
import SwiftData

struct PartyDetailView: View {
    let partyID: UUID

    @Environment(Router.self) private var router
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedParty.lastUsed, order: .reverse) private var parties: [SavedParty]
    @Query(sort: \SavedSplit.createdAt, order: .reverse) private var allSplits: [SavedSplit]

    @State private var splitVM = SplitFlowViewModel()
    @State private var showingSplitFlow = false

    private var party: SavedParty? {
        parties.first(where: { $0.id == partyID })
    }

    private var dinners: [SavedSplit] {
        guard let party else { return [] }
        return PartyDiningAnalytics.dinners(for: party, among: Array(allSplits))
    }

    private var stats: PartyDiningStats {
        guard let party else {
            return PartyDiningStats(
                dinnerCount: 0,
                totalSpent: 0,
                openBalance: 0,
                unpaidRecipientCount: 0,
                favoriteSpot: nil,
                lastDinner: nil
            )
        }
        return PartyDiningAnalytics.stats(for: party, among: Array(allSplits))
    }

    var body: some View {
        Group {
            if let party {
                ScrollView {
                    VStack(alignment: .leading, spacing: BBSpacing.xxl) {
                        header(party)
                        statsLine
                        startTonight(party)
                        openBalances(party)
                        dinnersList
                        whoPaysSection(party)
                        membersLine(party)
                    }
                    .padding(.horizontal, BBSpacing.lg)
                    .padding(.bottom, BBSpacing.xxl)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("party not found")
                    .font(BBFont.body)
                    .foregroundStyle(BBColor.secondaryText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(BBColor.background)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showingSplitFlow) {
            SplitFlowView()
                .environment(splitVM)
        }
    }

    private func header(_ party: SavedParty) -> some View {
        VStack(alignment: .leading, spacing: BBSpacing.sm) {
            Text(party.name.lowercased())
                .font(BBFont.courier(36, weight: .bold))
                .foregroundStyle(BBColor.primaryText)
                .padding(.top, BBSpacing.md)

            Text(memberInitialsLine(party))
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)
        }
    }

    private var statsLine: some View {
        VStack(alignment: .leading, spacing: BBSpacing.xs) {
            hairline
            Text(statsSummary.lowercased())
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
                .padding(.vertical, BBSpacing.sm)
            hairline
        }
    }

    private var statsSummary: String {
        var parts = [stats.dinnersLabel, CurrencyFormatter.formatShort(stats.totalSpent) + " spent"]
        if let spot = stats.favoriteSpot {
            parts.append("favorite \(spot)")
        }
        return parts.joined(separator: " · ")
    }

    private func startTonight(_ party: SavedParty) -> some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("tonight")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            Button {
                startWhoPays(party)
            } label: {
                Text("play who pays")
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
            }
            .buttonStyle(.plain)

            Button {
                startScan(party)
            } label: {
                Text("start tonight — scan + split")
                    .font(BBFont.body)
                    .foregroundStyle(BBColor.secondaryText)
            }
            .buttonStyle(.plain)
        }
    }

    private func openBalances(_ party: SavedParty) -> some View {
        let rows = balanceRows(party: party)
        return VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("open balances")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            if rows.isEmpty {
                Text("all settled")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            } else {
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        HStack {
                            Text(row.label.lowercased())
                                .font(BBFont.body)
                                .foregroundStyle(BBColor.primaryText)
                            Spacer()
                            Text(CurrencyFormatter.formatShort(row.amount))
                                .font(BBFont.bodyBold)
                                .foregroundStyle(BBColor.primaryText)
                        }
                        .padding(.vertical, BBSpacing.sm)
                        hairline
                    }
                }
            }
        }
    }

    private var dinnersList: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("dinners")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            if dinners.isEmpty {
                Text("no dinners with this crew yet")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            } else {
                VStack(spacing: 0) {
                    ForEach(dinners) { split in
                        Button {
                            router.push(.splitDetail(split.id))
                        } label: {
                            HStack {
                                Text(split.createdAt.formatted(.dateTime.month(.abbreviated).day()).lowercased())
                                    .font(BBFont.caption)
                                    .foregroundStyle(BBColor.secondaryText)
                                    .frame(width: 64, alignment: .leading)
                                Text((split.restaurantName ?? "split").lowercased())
                                    .font(BBFont.body)
                                    .foregroundStyle(BBColor.primaryText)
                                    .lineLimit(1)
                                Spacer()
                                Text(CurrencyFormatter.formatShort(split.total))
                                    .font(BBFont.bodyBold)
                                    .foregroundStyle(BBColor.primaryText)
                            }
                            .padding(.vertical, BBSpacing.sm)
                        }
                        .buttonStyle(.plain)
                        hairline
                    }
                }
            }
        }
    }

    private func whoPaysSection(_ party: SavedParty) -> some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("who pays")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            Text("the opening ritual — before the check, before the scan.")
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)

            Button {
                startWhoPays(party)
            } label: {
                Text("open games for this crew")
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
            }
            .buttonStyle(.plain)
        }
    }

    private func membersLine(_ party: SavedParty) -> some View {
        VStack(alignment: .leading, spacing: BBSpacing.sm) {
            hairline
            Text(party.getMembers().map { $0.name.lowercased() }.joined(separator: " · "))
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
                .padding(.vertical, BBSpacing.sm)
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(BBColor.border)
            .frame(height: 1)
    }

    private func memberInitialsLine(_ party: SavedParty) -> String {
        party.getMembers()
            .map { String($0.name.prefix(1)).uppercased() }
            .joined(separator: "  ")
    }

    private struct BalanceRow: Identifiable {
        let id: String
        let label: String
        let amount: Double
    }

    private func balanceRows(party: SavedParty) -> [BalanceRow] {
        var owed: [String: Double] = [:]
        for split in dinners {
            let statuses = split.getRequestStatuses()
            let totals = split.getMemberTotals()
            let members = Dictionary(uniqueKeysWithValues: split.getMembers().map { ($0.id, $0.name) })
            for (memberID, amount) in totals {
                guard statuses[memberID] != .paid, amount > 0 else { continue }
                let name = members[memberID] ?? "friend"
                owed[name, default: 0] += amount
            }
        }
        return owed
            .map { BalanceRow(id: $0.key, label: "\($0.key) owes", amount: $0.value) }
            .sorted { $0.amount > $1.amount }
    }

    private func startWhoPays(_ party: SavedParty) {
        Analytics.shared.track(.gamePlayed(name: "who_pays_party"))
        router.push(.whoPays(partyID: party.id))
    }

    private func startScan(_ party: SavedParty) {
        splitVM.reset()
        splitVM.syncCurrentUserName(appState.currentUser.displayName)
        splitVM.loadParty(party)
        splitVM.currentStep = .scan
        showingSplitFlow = true
    }
}

#Preview {
    NavigationStack {
        PartyDetailView(partyID: UUID())
            .environment(Router())
            .environment(AppState())
    }
    .modelContainer(for: [SavedSplit.self, SavedParty.self], inMemory: true)
}
