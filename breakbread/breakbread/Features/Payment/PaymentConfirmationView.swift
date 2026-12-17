import SwiftUI
import SwiftData

struct PaymentConfirmationView: View {
    @Environment(SplitFlowViewModel.self) private var vm
    @Environment(\.dismissSplitFlow) private var dismissFlow
    @Environment(\.modelContext) private var modelContext

    @State private var checkmarkScale: CGFloat = 0
    @State private var hasPersistedSplit = false

    var body: some View {
        VStack(spacing: BBSpacing.xl) {
            Spacer()

            ZStack {
                Circle()
                    .fill(BBColor.success.opacity(0.1))
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(BBColor.success)
                    .frame(width: 80, height: 80)
                    .scaleEffect(checkmarkScale)

                Image(systemName: "checkmark")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(.white)
                    .scaleEffect(checkmarkScale)
            }

            VStack(spacing: BBSpacing.sm) {
                Text("you're all set!")
                    .font(BBFont.title)
                    .foregroundStyle(BBColor.primaryText)

                if let name = vm.restaurant?.name {
                    Text(name)
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                }

                Text(CurrencyFormatter.formatShort(vm.total))
                    .font(BBFont.heroNumber)
                    .foregroundStyle(BBColor.primaryText)
                    .padding(.top, BBSpacing.sm)

                Text("split \(vm.members.count) ways")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }

            Spacer()

            VStack(spacing: BBSpacing.sm) {
                BBButton(title: "done") {
                    HapticManager.success()
                    dismissFlow()
                }

                Button("split again") {
                    vm.reset()
                    dismissFlow()
                }
                .font(BBFont.body)
                .foregroundStyle(BBColor.secondaryText)
            }
            .padding(.horizontal, BBSpacing.lg)
            .padding(.bottom, BBSpacing.xl)
        }
        .frame(maxWidth: .infinity)
        .background(BBColor.background)
        .navigationBarHidden(true)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                checkmarkScale = 1
            }
            HapticManager.success()
            persistSplitIfNeeded()
        }
    }

    private func persistSplitIfNeeded() {
        guard !hasPersistedSplit else { return }

        let payer = vm.payerMember ?? vm.members.first
        let payerID = payer?.id ?? vm.payerMemberID

        var memberTotals: [UUID: Double] = [:]
        for member in vm.members where member.id != payerID {
            memberTotals[member.id] = vm.totalForMember(member)
        }

        let linkedPartyID = resolvePartyID()

        let split = SavedSplit(
            restaurantName: vm.restaurant?.name,
            restaurantPlaceId: vm.restaurant?.id,
            total: vm.total,
            tipPercent: vm.tipPercent,
            memberCount: vm.members.count,
            userShare: vm.totalForMember(payer ?? PartyMember(name: vm.resolvedCurrentUserName)),
            createdAt: .now,
            payerMemberID: payerID,
            subtotal: vm.subtotal,
            tax: vm.tax,
            fees: vm.fees,
            preferredRequestMethod: vm.preferredRequestMethod.rawValue,
            partyID: linkedPartyID
        )

        split.setLineItems(vm.lineItems)
        split.setMembers(vm.members)
        split.setRequestStatuses(vm.requestStatuses)
        split.setMemberTotals(memberTotals)
        modelContext.insert(split)

        touchParty(id: linkedPartyID)
        saveCrowdsourcedMenuItems()
        hasPersistedSplit = true
        Analytics.shared.track(.splitCompleted(memberCount: vm.members.count, total: vm.total))
    }

    /// Prefer the party the flow was started from; otherwise auto-create/reuse by name.
    private func resolvePartyID() -> UUID? {
        if let active = vm.activePartyID {
            return active
        }
        return autoSaveParty()?.id
    }

    private func touchParty(id: UUID?) {
        guard let id else { return }
        let descriptor = FetchDescriptor<SavedParty>()
        guard let parties = try? modelContext.fetch(descriptor),
              let party = parties.first(where: { $0.id == id }) else { return }
        party.lastUsed = .now
        party.setMembers(vm.members)
    }

    private func saveCrowdsourcedMenuItems() {
        guard let placeId = vm.restaurant?.id,
              let restaurantName = vm.restaurant?.name,
              !vm.lineItems.isEmpty else { return }

        let descriptor = FetchDescriptor<CrowdsourcedMenuItem>(
            predicate: #Predicate { $0.placeId == placeId }
        )
        let existing = (try? modelContext.fetch(descriptor)) ?? []

        for item in vm.lineItems {
            let cleanName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanName.isEmpty, item.price > 0 else { continue }

            if let match = existing.first(where: {
                $0.itemName.lowercased() == cleanName.lowercased()
            }) {
                match.timesOrdered += 1
                match.lastSeen = .now
                if item.price > 0 { match.price = item.price }
            } else {
                let newItem = CrowdsourcedMenuItem(
                    placeId: placeId,
                    restaurantName: restaurantName,
                    itemName: cleanName,
                    price: item.price
                )
                modelContext.insert(newItem)
            }
        }
    }

    @discardableResult
    private func autoSaveParty() -> SavedParty? {
        let realMembers = vm.members.filter {
            !$0.name.hasPrefix("Person ") && !$0.isCurrentUser
        }
        guard realMembers.count >= 1 else { return nil }

        let partyName = vm.restaurant?.name ?? "Party"
        let descriptor = FetchDescriptor<SavedParty>()
        if let existing = (try? modelContext.fetch(descriptor))?.first(where: {
            $0.name.caseInsensitiveCompare(partyName) == .orderedSame
        }) {
            existing.setMembers(vm.members)
            existing.lastUsed = .now
            vm.activePartyID = existing.id
            return existing
        }

        let party = SavedParty(name: partyName)
        party.setMembers(vm.members)
        party.lastUsed = .now
        modelContext.insert(party)
        vm.activePartyID = party.id
        return party
    }
}

#Preview {
    let vm = SplitFlowViewModel()
    vm.restaurant = Restaurant(id: "1", name: "Carbone", address: "")
    vm.members = [
        PartyMember(name: "You", isCurrentUser: true),
        PartyMember(name: "Alex"),
    ]
    vm.subtotal = 82.00
    vm.tax = 7.28

    return PaymentConfirmationView().environment(vm)
}
