import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(Router.self) private var router
    @Environment(AppState.self) private var appState
    @State private var splitVM = SplitFlowViewModel()
    @State private var showingSplitFlow = false
    @Query(sort: \SavedSplit.createdAt, order: .reverse, animation: .default)
    private var savedSplits: [SavedSplit]
    @Query(sort: \SavedParty.lastUsed, order: .reverse)
    private var savedParties: [SavedParty]

    var body: some View {
        ScrollView {
            VStack(spacing: BBSpacing.xl) {
                header
                savedPartiesSection
                quickStartSection
                featuredGamesSection
                recentSplitsSection
            }
            .padding(.horizontal, BBSpacing.lg)
            .padding(.bottom, BBSpacing.xxl)
        }
        .background(BBColor.background)
        .fullScreenCover(isPresented: $showingSplitFlow) {
            SplitFlowView()
                .environment(splitVM)
        }
        .onAppear {
            splitVM.syncCurrentUserName(appState.currentUser.displayName)
            consumePendingIntentIfNeeded()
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

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("breakbread.")
                .font(BBFont.title)
                .foregroundStyle(BBColor.primaryText)

            Spacer()

            ShareLink(item: ShareAttribution.homeShareMessage()) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(BBColor.primaryText)
            }
            .simultaneousGesture(TapGesture().onEnded {
                Analytics.shared.track(.shareTapped(channel: ShareAttribution.Channel.appStoreHome.rawValue))
            })
        }
        .padding(.top, BBSpacing.md)
    }

    // MARK: - Quick Start

    private var quickStartSection: some View {
        VStack(spacing: BBSpacing.md) {
            BBButton(title: "split a bill") {
                HapticManager.tap()
                splitVM.reset()
                splitVM.syncCurrentUserName(appState.currentUser.displayName)
                showingSplitFlow = true
            }

            HStack(spacing: BBSpacing.sm) {
                quickAction(icon: "gamecontroller.fill", label: "play a game") {
                    HapticManager.tap()
                    router.openGames()
                }

                quickAction(icon: "divide", label: "even split") {
                    splitVM.reset()
                    splitVM.syncCurrentUserName(appState.currentUser.displayName)
                    splitVM.currentStep = .splitEven
                    splitVM.isQuickTipFlow = true
                    showingSplitFlow = true
                }

                quickAction(icon: "percent", label: "quick tip") {
                    splitVM.reset()
                    splitVM.syncCurrentUserName(appState.currentUser.displayName)
                    splitVM.currentStep = .quickTip
                    showingSplitFlow = true
                }
            }
        }
    }

    private func quickAction(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: BBSpacing.sm) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                Text(label)
                    .font(BBFont.caption)
                    .tracking(0.5)
            }
            .foregroundStyle(BBColor.primaryText)
            .frame(maxWidth: .infinity)
            .frame(height: 80)
            .background(BBColor.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: BBRadius.lg))
        }
    }

    // MARK: - Featured Games

    private var featuredGamesSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            HStack {
                Text("games")
                    .font(BBFont.captionBold)
                    .foregroundStyle(BBColor.secondaryText)
                    .tracking(1)
                Spacer()
                Button("see all") {
                    HapticManager.tap()
                    router.openGames()
                }
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
            }

            VStack(spacing: BBSpacing.sm) {
                featuredGameCard(
                    icon: "person.3.sequence.fill",
                    title: "random payer",
                    subtitle: "who's covering tonight",
                    route: .randomPayer
                )
                featuredGameCard(
                    icon: "questionmark.bubble.fill",
                    title: "guess the bill",
                    subtitle: "closest guess wins",
                    route: .guessTheBill
                )
                featuredGameCard(
                    icon: "clock.badge.exclamationmark.fill",
                    title: "late penalty",
                    subtitle: "late to dinner pays",
                    route: .latePenalty
                )
            }
        }
    }

    private func featuredGameCard(
        icon: String,
        title: String,
        subtitle: String,
        route: Route
    ) -> some View {
        Button {
            HapticManager.tap()
            Analytics.shared.track(.gamePlayed(name: title))
            router.openGames(route: route)
        } label: {
            HStack(spacing: BBSpacing.md) {
                Image(systemName: icon)
                    .font(.system(size: 22))
                    .frame(width: 44, height: 44)
                    .foregroundStyle(BBColor.primaryText)
                    .background(BBColor.background)
                    .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                    Text(subtitle)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(BBColor.secondaryText)
            }
            .padding(BBSpacing.md)
            .background(BBColor.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: BBRadius.lg))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Recent Splits

    private var recentSplitsSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            HStack {
                Text("recent")
                    .font(BBFont.captionBold)
                    .foregroundStyle(BBColor.secondaryText)
                    .tracking(1)
                Spacer()
                if !savedSplits.isEmpty {
                    Button("see all") {
                        router.push(.splitHistory)
                    }
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
                }
            }

            if !pendingSplits.isEmpty {
                Button {
                    Task { await remindAllUnpaidOnHome() }
                } label: {
                    HStack {
                        Image(systemName: "bell")
                            .font(.system(size: 14))
                        Text("remind all unpaid (\(pendingSplits.count))")
                            .font(BBFont.captionBold)
                        Spacer()
                    }
                    .foregroundStyle(BBColor.primaryText)
                    .padding(BBSpacing.md)
                    .background(BBColor.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: BBRadius.md))
                    .overlay {
                        RoundedRectangle(cornerRadius: BBRadius.md)
                            .strokeBorder(BBColor.border, lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)
            }

            if recentSplits.isEmpty {
                BBCard {
                    VStack(spacing: BBSpacing.sm) {
                        Image(systemName: "receipt")
                            .font(.system(size: 28))
                            .foregroundStyle(BBColor.secondaryText)
                        Text("no splits yet")
                            .font(BBFont.body)
                            .foregroundStyle(BBColor.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, BBSpacing.lg)
                }
            } else {
                ForEach(recentSplits) { split in
                    recentSplitRow(split)
                }
            }
        }
    }

    private var pendingSplits: [SavedSplit] {
        savedSplits.filter { $0.hasPendingSettlements() }
    }

    @MainActor
    private func remindAllUnpaidOnHome() async {
        var total = 0
        for split in pendingSplits {
            total += await ReminderService.shared.remindAllUnpaid(on: split)
        }
        Analytics.shared.track(.remindAll(count: total))
        if total > 0 { HapticManager.success() }
    }

    private func recentSplitRow(_ split: SavedSplit) -> some View {
        Button {
            router.push(.splitDetail(split.id))
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(split.restaurantName ?? "Split")
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                    HStack(spacing: BBSpacing.xs) {
                        Text(split.createdAt.formatted(.dateTime.month(.abbreviated).day()))
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.secondaryText)
                        if split.hasPendingSettlements() {
                            Text("· pending")
                                .font(BBFont.caption)
                                .foregroundStyle(BBColor.accent)
                        }
                    }
                }
                Spacer()
                Text(CurrencyFormatter.formatShort(split.total))
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)
            }
            .padding(BBSpacing.md)
            .background(BBColor.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: BBRadius.md))
        }
        .buttonStyle(.plain)
    }

    private var recentSplits: [SavedSplit] { Array(savedSplits.prefix(3)) }

    // MARK: - Saved Parties

    private var savedPartiesSection: some View {
        VStack(alignment: .leading, spacing: BBSpacing.md) {
            HStack {
                Text("your parties")
                    .font(BBFont.captionBold)
                    .foregroundStyle(BBColor.secondaryText)
                    .tracking(1)
                Spacer()
                Button("see all") {
                    router.push(.savedParties)
                }
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: BBSpacing.sm) {
                    addPartyCard

                    ForEach(savedParties.prefix(5)) { party in
                        partyChip(party)
                    }
                }
            }
        }
    }

    private var addPartyCard: some View {
        Button {
            router.push(.savedParties)
        } label: {
            VStack(spacing: BBSpacing.sm) {
                ZStack {
                    Circle()
                        .strokeBorder(BBColor.border, style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                        .frame(width: 44, height: 44)
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(BBColor.secondaryText)
                }
                Text("new party")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }
        }
    }

    private func partyChip(_ party: SavedParty) -> some View {
        let members = party.getMembers()

        return Button {
            splitVM.reset()
            splitVM.syncCurrentUserName(appState.currentUser.displayName)
            splitVM.members = members
            splitVM.partyCount = max(2, members.count)
            splitVM.currentStep = .scan
            showingSplitFlow = true
        } label: {
            VStack(spacing: BBSpacing.xs) {
                HStack(spacing: -6) {
                    ForEach(members.prefix(3)) { member in
                        BBAvatar(name: member.name, size: 28)
                            .overlay(Circle().strokeBorder(BBColor.cardSurface, lineWidth: 2))
                    }
                }
                Text(party.name)
                    .font(BBFont.small)
                    .foregroundStyle(BBColor.primaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, BBSpacing.sm)
            .padding(.vertical, BBSpacing.sm)
            .background(BBColor.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: BBRadius.md))
        }
    }
}

#Preview {
    HomeView()
        .environment(Router())
        .environment(AppState())
        .modelContainer(for: SavedSplit.self, inMemory: true)
}
