import SwiftUI

struct ItemAssignmentView: View {
    @Environment(SplitFlowViewModel.self) private var vm
    @Environment(\.splitFlowNav) private var nav

    @State private var selectedMember: PartyMember?

    var body: some View {
        VStack(spacing: 0) {
            flowHeader(title: "who got what?", step: "step 5 of 6") {
                nav.back()
            }
            .padding(.horizontal, BBSpacing.lg)

            memberSelector
                .padding(.top, BBSpacing.md)

            if vm.lineItems.contains(where: { $0.quantity > 1 }) {
                Text("tap +/− to split quantities · tap row on single items")
                    .font(BBFont.small)
                    .foregroundStyle(BBColor.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, BBSpacing.lg)
                    .padding(.top, BBSpacing.xs)
            }

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(vm.lineItems) { item in
                        itemRow(item)
                    }

                    GuestClaimShareRow()
                        .padding(.horizontal, BBSpacing.lg)
                        .padding(.top, BBSpacing.lg)
                }
                .padding(.top, BBSpacing.sm)
                .padding(.bottom, BBSpacing.xl)
            }

            bottomBar
        }
        .background(BBColor.background)
        .navigationBarHidden(true)
        .onAppear {
            if selectedMember == nil {
                selectedMember = vm.members.first
            }
        }
    }

    // MARK: - Member Selector

    private var memberSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: BBSpacing.md) {
                ForEach(vm.members) { member in
                    VStack(spacing: 4) {
                        BBAvatar(
                            name: member.name,
                            size: 48,
                            isSelected: selectedMember?.id == member.id
                        )

                        Text(firstName(member.name))
                            .font(BBFont.small)
                            .foregroundStyle(
                                selectedMember?.id == member.id
                                    ? BBColor.primaryText
                                    : BBColor.secondaryText
                            )

                        let memberTotal = vm.totalForMember(member)
                        Text(CurrencyFormatter.formatShort(memberTotal))
                            .font(BBFont.captionBold)
                            .foregroundStyle(BBColor.primaryText)
                    }
                    .onTapGesture {
                        withAnimation(.snappy(duration: 0.2)) {
                            selectedMember = member
                        }
                        HapticManager.selection()
                    }
                }
            }
            .padding(.horizontal, BBSpacing.lg)
        }
    }

    // MARK: - Item Row

    @ViewBuilder
    private func itemRow(_ item: LineItem) -> some View {
        if item.quantity > 1 {
            multiQuantityRow(item)
        } else {
            singleQuantityRow(item)
        }
    }

    private func singleQuantityRow(_ item: LineItem) -> some View {
        Button {
            guard let member = selectedMember else { return }
            withAnimation(.snappy(duration: 0.15)) {
                vm.toggleAssignment(item: item, member: member)
            }
            HapticManager.selection()
        } label: {
            itemRowContent(item, memberUnits: selectedMember.map { item.units(for: $0.id) } ?? 0)
        }
        .padding(.horizontal, BBSpacing.lg)
        .padding(.vertical, BBSpacing.md)
        .buttonStyle(.plain)
    }

    private func multiQuantityRow(_ item: LineItem) -> some View {
        HStack(spacing: BBSpacing.md) {
            if let member = selectedMember {
                unitStepper(item: item, member: member)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(BBColor.border, lineWidth: 1.5)
                    .frame(width: 24, height: 24)
            }

            itemRowContent(item, memberUnits: selectedMember.map { item.units(for: $0.id) } ?? 0)
        }
        .padding(.horizontal, BBSpacing.lg)
        .padding(.vertical, BBSpacing.md)
    }

    private func unitStepper(item: LineItem, member: PartyMember) -> some View {
        let count = item.units(for: member.id)
        let canAdd = item.unassignedUnitCount > 0

        return HStack(spacing: 4) {
            Button {
                withAnimation(.snappy(duration: 0.15)) {
                    vm.decrementAssignment(item: item, member: member)
                }
                HapticManager.selection()
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 28, height: 28)
                    .foregroundStyle(count > 0 ? BBColor.primaryText : BBColor.border)
                    .background(BBColor.cardSurface)
                    .clipShape(Circle())
            }
            .disabled(count == 0)

            Text("\(count)")
                .font(BBFont.bodyBold)
                .frame(minWidth: 20)
                .foregroundStyle(count > 0 ? BBColor.primaryText : BBColor.secondaryText)

            Button {
                withAnimation(.snappy(duration: 0.15)) {
                    vm.incrementAssignment(item: item, member: member)
                }
                HapticManager.selection()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 28, height: 28)
                    .foregroundStyle(canAdd ? BBColor.primaryText : BBColor.border)
                    .background(BBColor.cardSurface)
                    .clipShape(Circle())
            }
            .disabled(!canAdd)
        }
    }

    private func itemRowContent(_ item: LineItem, memberUnits: Int) -> some View {
        HStack(spacing: BBSpacing.md) {
            if item.quantity == 1 {
                let isAssigned = memberUnits > 0
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isAssigned ? BBColor.accent : Color.clear)
                        .frame(width: 24, height: 24)
                        .overlay {
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(isAssigned ? BBColor.accent : BBColor.border, lineWidth: 1.5)
                        }
                    if isAssigned {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(BBFont.body)
                    .foregroundStyle(BBColor.primaryText)

                if item.quantity > 1 {
                    Text("\(item.quantity) × \(CurrencyFormatter.formatShort(item.unitPrice)) each")
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.secondaryText)
                }

                let summary = assignmentSummary(for: item)
                if !summary.isEmpty {
                    Text(summary)
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.secondaryText)
                } else if item.unassignedUnitCount > 0 {
                    Text("\(item.unassignedUnitCount) unassigned")
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.error)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(CurrencyFormatter.formatShort(item.lineTotal))
                    .font(BBFont.bodyBold)
                    .foregroundStyle(BBColor.primaryText)

                if memberUnits > 0, let member = selectedMember {
                    Text(CurrencyFormatter.formatShort(item.amount(for: member.id)))
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.accent)
                } else if item.assignedUnitCount > 0, item.unassignedUnitCount > 0 {
                    Text("\(item.assignedUnitCount)/\(item.quantity) assigned")
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.secondaryText)
                }
            }
        }
    }

    private func assignmentSummary(for item: LineItem) -> String {
        vm.members.compactMap { member -> String? in
            let units = item.units(for: member.id)
            guard units > 0 else { return nil }
            return "\(firstName(member.name)) \(units)"
        }
        .joined(separator: " · ")
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider()

            let incomplete = vm.lineItems.filter { !$0.isFullyAssigned }.count

            HStack {
                VStack(alignment: .leading) {
                    if incomplete > 0 {
                        Text("\(incomplete) not fully assigned")
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.error)
                    } else {
                        Text("all items assigned")
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.success)
                    }
                }

                Spacer()

                BBButton(title: "set tip") {
                    HapticManager.tap()
                    nav.advance(.tip)
                }
                .frame(width: 160)
            }
            .padding(.horizontal, BBSpacing.lg)
            .padding(.vertical, BBSpacing.md)
        }
        .background(BBColor.background)
    }

    private func firstName(_ name: String) -> String {
        name.components(separatedBy: " ").first ?? name
    }
}

#Preview {
    let vm = SplitFlowViewModel()
    vm.members = [
        PartyMember(name: "Me", isCurrentUser: true),
        PartyMember(name: "Ju"),
    ]
    vm.lineItems = [
        LineItem(name: "Shrimp Tacos", quantity: 5, price: 15.00, unitAssignments: [:]),
        LineItem(name: "Corona", quantity: 3, price: 21.00),
    ]
    vm.subtotal = 36.00
    vm.tax = 3.00

    return ItemAssignmentView()
        .environment(vm)
}
