import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(Router.self) private var router
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @State private var splitVM = SplitFlowViewModel()
    @State private var showingSplitFlow = false

    @Query(sort: \SavedSplit.createdAt, order: .reverse, animation: .default)
    private var savedSplits: [SavedSplit]
    @Query(sort: \SavedParty.lastUsed, order: .reverse)
    private var savedParties: [SavedParty]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BBSpacing.xxl) {
                header
                tonightSection
                partiesSection
                dinnersSection
            }
            .padding(.horizontal, BBSpacing.lg)
            .padding(.bottom, BBSpacing.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(BBColor.background)
        .fullScreenCover(isPresented: $showingSplitFlow) {
            SplitFlowView()
                .environment(splitVM)
        }
        .onAppear {
            splitVM.syncCurrentUserName(appState.currentUser.displayName)
            consumePendingIntentIfNeeded()
            _ = PartyDiningAnalytics.migrateUnlinkedSplits(
                parties: Array(savedParties),
                splits: Array(savedSplits)
            )
            try? modelContext.save()
        }
        .onReceive(NotificationCenter.default.publisher(for: .breakbreadIntentNavigation)) { note in
            handleIntentDestination(note.object as? BreakbreadIntentNavigation.Destination)
        }
        .onReceive(NotificationCenter.default.publisher(for: .breakbreadEvenSplitRequested)) { note in
            let count = (note.userInfo?["peopleCount"] as? Int) ?? 2
            startEvenSplit(peopleCount: count)
        }
        .onReceive(NotificationCenter.default.publisher(for: .breakbreadAddPeopleRequested)) { note in
            let names = note.userInfo?["names"] as? [String] ?? []
            startPartyWithNames(names)
        }
        .onReceive(NotificationCenter.default.publisher(for: .breakbreadTipTaxRequested)) { note in
            if let tip = note.userInfo?["tipPercent"] as? Double {
                splitVM.customTipPercent = tip
            }
            if let tax = note.userInfo?["taxAmount"] as? Double {
                splitVM.tax = tax
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .breakbreadRequestPaymentRequested)) { note in
            if let raw = note.userInfo?["method"] as? String,
               let method = RequestMethod(rawValue: raw) {
                splitVM.preferredRequestMethod = method
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .breakbreadVisualReceiptOpened)) { note in
            if let vendor = note.userInfo?["vendorName"] as? String, !vendor.isEmpty {
                splitVM.restaurant = Restaurant(id: UUID().uuidString, name: vendor, address: "")
            }
            if let total = note.userInfo?["totalAmount"] as? Double, total > 0 {
                splitVM.subtotal = total
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("breakbread.")
                .font(BBFont.title)
                .foregroundStyle(BBColor.primaryText)

            Spacer()

            ShareLink(item: ShareAttribution.homeShareMessage()) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(BBColor.primaryText)
            }
            .simultaneousGesture(TapGesture().onEnded {
                Analytics.shared.track(.shareTapped(channel: ShareAttribution.Channel.appStoreHome.rawValue))
            })
        }
        .padding(.top, BBSpacing.md)
    }

    // MARK: - Tonight

    private var tonightParty: SavedParty? {
        PartyDiningAnalytics.tonightParty(from: Array(savedParties), splits: Array(savedSplits))
    }

    private var tonightSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.lg) {
            Text("tonight")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            if let party = tonightParty {
                tonightBlock(party: party)
            } else {
                tonightEmpty
            }
        }
    }

    private func tonightBlock(party: SavedParty) -> some View {
        let stats = PartyDiningAnalytics.stats(for: party, among: Array(savedSplits))
        let place = stats.lastDinner?.restaurantName ?? stats.favoriteSpot ?? party.name
        let meta: String = {
            if let last = stats.lastDinner {
                var parts = [
                    "last here \(last.createdAt.formatted(.dateTime.month(.abbreviated).day()).lowercased())",
                    CurrencyFormatter.formatShort(last.total)
                ]
                if last.unpaidCount > 0 {
                    parts.append("\(last.unpaidCount) unpaid")
                }
                return parts.joined(separator: " · ")
            }
            return "\(stats.dinnersLabel) with this crew"
        }()

        return VStack(alignment: .leading, spacing: BBSpacing.md) {
            Button {
                router.push(.partyDetail(party.id))
            } label: {
                VStack(alignment: .leading, spacing: BBSpacing.xs) {
                    Text("\(place.lowercased()) · \(party.name.lowercased())")
                        .font(BBFont.sectionHeader)
                        .foregroundStyle(BBColor.primaryText)
                        .multilineTextAlignment(.leading)
                    Text(meta.lowercased())
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(BBColor.border)
                .frame(height: 1)
                .padding(.vertical, BBSpacing.xs)

            VStack(alignment: .leading, spacing: BBSpacing.md) {
                Button {
                    startWhoPays(party: party)
                } label: {
                    Text("play who pays")
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                }
                .buttonStyle(.plain)

                Button {
                    startScan(with: party)
                } label: {
                    Text("scan + split")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var tonightEmpty: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("no crew yet")
                .font(BBFont.sectionHeader)
                .foregroundStyle(BBColor.primaryText)
            Text("save a party, then start tonight with who pays — the opening ritual before the check.")
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(BBColor.border)
                .frame(height: 1)
                .padding(.vertical, BBSpacing.xs)

            VStack(alignment: .leading, spacing: BBSpacing.md) {
                Button {
                    router.push(.savedParties)
                } label: {
                    Text("create a party")
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                }
                .buttonStyle(.plain)

                Button {
                    startBlankSplit()
                } label: {
                    Text("scan + split anyway")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Parties

    private var partiesSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("your parties")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            VStack(spacing: 0) {
                ForEach(savedParties) { party in
                    partyRow(party)
                    hairline
                }
                newPartyRow
            }
        }
    }

    private func partyRow(_ party: SavedParty) -> some View {
        let stats = PartyDiningAnalytics.stats(for: party, among: Array(savedSplits))
        return Button {
            router.push(.partyDetail(party.id))
        } label: {
            HStack(alignment: .firstTextBaseline) {
                Text(party.name.lowercased())
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
                Spacer()
                Text("\(stats.dinnersLabel) · \(stats.openTabLabel)".lowercased())
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }
            .padding(.vertical, BBSpacing.md)
        }
        .buttonStyle(.plain)
    }

    private var newPartyRow: some View {
        Button {
            router.push(.savedParties)
        } label: {
            HStack {
                Text("+ new party")
                    .font(BBFont.body)
                    .foregroundStyle(BBColor.secondaryText)
                Spacer()
            }
            .padding(.vertical, BBSpacing.md)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Dinners

    private var dinnersSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            Text("dinners")
                .font(BBFont.captionBold)
                .foregroundStyle(BBColor.secondaryText)
                .tracking(1)

            if recentSplits.isEmpty {
                Text("no dinners yet")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
                    .padding(.vertical, BBSpacing.sm)
            } else {
                VStack(spacing: 0) {
                    ForEach(recentSplits) { split in
                        dinnerRow(split)
                        hairline
                    }
                }

                Button {
                    router.push(.splitHistory)
                } label: {
                    Text("see all")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.top, BBSpacing.sm)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func dinnerRow(_ split: SavedSplit) -> some View {
        let place = dinnerLabel(for: split)
        return Button {
            router.push(.splitDetail(split.id))
        } label: {
            HStack(alignment: .firstTextBaseline) {
                Text(split.createdAt.formatted(.dateTime.month(.abbreviated).day()).lowercased())
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
                    .frame(width: 64, alignment: .leading)

                Text(place.lowercased())
                    .font(BBFont.body)
                    .foregroundStyle(BBColor.primaryText)
                    .lineLimit(1)

                Spacer()

                Text(CurrencyFormatter.formatShort(split.total))
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
            }
            .padding(.vertical, BBSpacing.md)
        }
        .buttonStyle(.plain)
    }

    private func dinnerLabel(for split: SavedSplit) -> String {
        if let name = split.restaurantName, !name.isEmpty { return name }
        if let partyID = split.partyID,
           let party = savedParties.first(where: { $0.id == partyID }) {
            return party.name
        }
        return "split"
    }

    private var hairline: some View {
        Rectangle()
            .fill(BBColor.border)
            .frame(height: 1)
    }

    private var recentSplits: [SavedSplit] { Array(savedSplits.prefix(6)) }

    // MARK: - Actions

    private func startWhoPays(party: SavedParty) {
        Analytics.shared.track(.gamePlayed(name: "who_pays_tonight"))
        router.push(.whoPays(partyID: party.id))
    }

    private func startScan(with party: SavedParty) {
        splitVM.reset()
        splitVM.syncCurrentUserName(appState.currentUser.displayName)
        splitVM.loadParty(party)
        splitVM.currentStep = .scan
        showingSplitFlow = true
    }

    private func startBlankSplit() {
        splitVM.reset()
        splitVM.syncCurrentUserName(appState.currentUser.displayName)
        showingSplitFlow = true
    }

    private func startEvenSplit(peopleCount: Int) {
        splitVM.reset()
        splitVM.syncCurrentUserName(appState.currentUser.displayName)
        splitVM.prepareQuickTipMembers(count: peopleCount)
        splitVM.currentStep = .splitEven
        splitVM.isQuickTipFlow = true
        showingSplitFlow = true
    }

    private func startPartyWithNames(_ names: [String]) {
        splitVM.reset()
        splitVM.syncCurrentUserName(appState.currentUser.displayName)
        var members = [PartyMember(name: splitVM.resolvedCurrentUserName, isCurrentUser: true)]
        for name in names where name.caseInsensitiveCompare(members[0].name) != .orderedSame {
            members.append(PartyMember(name: name))
        }
        splitVM.members = members
        splitVM.partyCount = members.count
        splitVM.payerMemberID = members.first?.id
        splitVM.currentStep = .party
        showingSplitFlow = true
    }

    private func consumePendingIntentIfNeeded() {
        guard let destination = BreakbreadIntentNavigation.shared.consume() else { return }
        handleIntentDestination(destination)
    }

    private func handleIntentDestination(_ destination: BreakbreadIntentNavigation.Destination?) {
        guard let destination else { return }
        splitVM.syncCurrentUserName(appState.currentUser.displayName)

        switch destination {
        case .startSplit(let openReceipt):
            splitVM.reset()
            splitVM.syncCurrentUserName(appState.currentUser.displayName)
            splitVM.currentStep = openReceipt ? .scan : .search
            showingSplitFlow = true
        case .openSavedSplit(let id):
            router.selectedTab = .home
            router.push(.splitDetail(id))
        case .openSettleFlow(let id):
            if let id {
                router.selectedTab = .home
                router.push(.splitDetail(id))
            } else {
                splitVM.reset()
                splitVM.syncCurrentUserName(appState.currentUser.displayName)
                splitVM.currentStep = .payment
                showingSplitFlow = true
            }
        case .openPartySetup:
            splitVM.reset()
            splitVM.syncCurrentUserName(appState.currentUser.displayName)
            splitVM.currentStep = .party
            showingSplitFlow = true
        case .openAssignItems(let id):
            if let id {
                router.push(.splitDetail(id))
            } else {
                splitVM.currentStep = .assign
                showingSplitFlow = true
            }
        case .openTipTax(let id):
            if let id {
                router.push(.splitDetail(id))
            } else {
                splitVM.currentStep = .tip
                showingSplitFlow = true
            }
        }
    }
}

#Preview("with parties") {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: SavedSplit.self, SavedParty.self, configurations: config)
    let party = SavedParty(name: "friday crew")
    party.setMembers([
        PartyMember(name: "Myles", isCurrentUser: true),
        PartyMember(name: "Alex"),
        PartyMember(name: "Sam"),
    ])
    party.lastUsed = .now
    let split = SavedSplit(
        restaurantName: "Carbone",
        total: 162.60,
        tipPercent: 20,
        memberCount: 3,
        userShare: 54.20,
        createdAt: Calendar.current.date(byAdding: .day, value: -7, to: .now) ?? .now,
        partyID: party.id
    )
    split.setMembers(party.getMembers())
    split.setMemberTotals([party.getMembers()[1].id: 54.20, party.getMembers()[2].id: 54.20])
    container.mainContext.insert(party)
    container.mainContext.insert(split)
    return HomeView()
        .environment(Router())
        .environment(AppState())
        .modelContainer(container)
}

#Preview("empty") {
    HomeView()
        .environment(Router())
        .environment(AppState())
        .modelContainer(for: [SavedSplit.self, SavedParty.self], inMemory: true)
}
