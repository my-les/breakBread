import SwiftUI
import SwiftData

struct SavedSplitDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var splits: [SavedSplit]

    init(splitID: UUID) {
        _splits = Query(
            filter: #Predicate<SavedSplit> { split in
                split.id == splitID
            },
            sort: [SortDescriptor(\SavedSplit.createdAt, order: .reverse)]
        )
    }

    private var split: SavedSplit? { splits.first }

    var body: some View {
        Group {
            if let split {
                ScrollView {
                    VStack(spacing: BBSpacing.lg) {
                        summaryCard(split)
                        settlementCard(split)
                        itemsCard(split)
                    }
                    .padding(.horizontal, BBSpacing.lg)
                    .padding(.vertical, BBSpacing.md)
                }
                .background(BBColor.background)
                .navigationTitle(split.restaurantName ?? "split details")
                .navigationBarTitleDisplayMode(.inline)
            } else {
                VStack(spacing: BBSpacing.sm) {
                    Image(systemName: "receipt")
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(BBColor.secondaryText)
                    Text("split not found")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(BBColor.background)
            }
        }
    }

    private func summaryCard(_ split: SavedSplit) -> some View {
        BBCard {
            VStack(spacing: BBSpacing.sm) {
                row("total", split.total)
                row("your share", split.userShare)
                HStack {
                    Text("tip")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                    Spacer()
                    Text("\(Int(split.tipPercent))%")
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                }
                HStack {
                    Text("date")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                    Spacer()
                    Text(split.createdAt.formatted(.dateTime.month(.abbreviated).day().year()))
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                }
            }
        }
    }

    private func settlementCard(_ split: SavedSplit) -> some View {
        let members = split.getMembers()
        let totals = split.getMemberTotals()
        let statuses = split.getRequestStatuses()
        let payerID = split.payerMemberID
        let recipients = members.filter { $0.id != payerID && totals[$0.id] != nil }
        let counts = split.settledRecipientCount()

        return BBCard {
            VStack(alignment: .leading, spacing: BBSpacing.md) {
                HStack {
                    Text("settlement")
                        .font(BBFont.captionBold)
                        .foregroundStyle(BBColor.secondaryText)
                        .tracking(1)
                    Spacer()
                    if counts.total > 0 {
                        Text("\(counts.settled) of \(counts.total) settled")
                            .font(BBFont.small)
                            .foregroundStyle(counts.settled == counts.total ? BBColor.success : BBColor.secondaryText)
                    }
                }

                if recipients.isEmpty {
                    Text("no payment requests were saved for this split.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                } else {
                    ForEach(recipients) { member in
                        settlementRow(
                            split: split,
                            member: member,
                            amount: totals[member.id] ?? 0,
                            status: statuses[member.id] ?? .notSent
                        )
                    }

                    if split.hasPendingSettlements() {
                        Button {
                            Task {
                                let count = await ReminderService.shared.remindAllUnpaid(on: split)
                                Analytics.shared.track(.remindAll(count: count))
                                if count > 0 { HapticManager.success() }
                            }
                        } label: {
                            Text("remind all unpaid")
                                .font(BBFont.captionBold)
                                .foregroundStyle(BBColor.primaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, BBSpacing.sm)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func settlementRow(
        split: SavedSplit,
        member: PartyMember,
        amount: Double,
        status: PaymentRequestStatus
    ) -> some View {
        HStack(spacing: BBSpacing.sm) {
            BBAvatar(name: member.name, size: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(member.name)
                    .font(BBFont.body)
                    .foregroundStyle(BBColor.primaryText)
                Text(settlementStatusLabel(status))
                    .font(BBFont.small)
                    .foregroundStyle(settlementStatusColor(status))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(CurrencyFormatter.formatShort(amount))
                .font(BBFont.bodyBold)
                .foregroundStyle(BBColor.primaryText)
                .fixedSize(horizontal: true, vertical: false)

            Button {
                toggleSettlement(split: split, member: member, current: status)
            } label: {
                Text(status == .paid ? "pending" : "settled")
                    .font(BBFont.captionBold)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(status == .paid ? BBColor.primaryText : BBColor.onAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(status == .paid ? BBColor.cardSurface : BBColor.accent)
                    .clipShape(Capsule())
                    .overlay {
                        if status == .paid {
                            Capsule().strokeBorder(BBColor.border, lineWidth: 1)
                        }
                    }
            }
        }
    }

    private func toggleSettlement(split: SavedSplit, member: PartyMember, current: PaymentRequestStatus) {
        var statuses = split.getRequestStatuses()
        if current == .paid {
            statuses[member.id] = .sent
        } else {
            statuses[member.id] = .paid
        }
        split.setRequestStatuses(statuses)
        try? modelContext.save()
        HapticManager.tap()
    }

    private func settlementStatusLabel(_ status: PaymentRequestStatus) -> String {
        switch status {
        case .notSent: return "not sent"
        case .sent: return "pending"
        case .paid: return "settled"
        }
    }

    private func settlementStatusColor(_ status: PaymentRequestStatus) -> Color {
        switch status {
        case .notSent: return BBColor.secondaryText
        case .sent: return BBColor.accent
        case .paid: return BBColor.success
        }
    }

    private func itemsCard(_ split: SavedSplit) -> some View {
        let items = split.getLineItems()

        return BBCard {
            VStack(alignment: .leading, spacing: BBSpacing.sm) {
                Text("receipt items")
                    .font(BBFont.captionBold)
                    .foregroundStyle(BBColor.secondaryText)
                    .tracking(1)

                if items.isEmpty {
                    Text("no line items were saved for this split.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                } else {
                    ForEach(items) { item in
                        HStack(spacing: BBSpacing.sm) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(BBFont.body)
                                    .foregroundStyle(BBColor.primaryText)
                                if item.quantity > 1 {
                                    Text("\(item.quantity) × \(CurrencyFormatter.formatShort(item.unitPrice)) each")
                                        .font(BBFont.small)
                                        .foregroundStyle(BBColor.secondaryText)
                                }
                            }
                            Spacer()
                            Text(CurrencyFormatter.formatShort(item.price))
                                .font(BBFont.bodyBold)
                                .foregroundStyle(BBColor.primaryText)
                        }
                    }
                }
            }
        }
    }

    private func row(_ label: String, _ value: Double) -> some View {
        HStack {
            Text(label)
                .font(BBFont.body)
                .foregroundStyle(BBColor.secondaryText)
            Spacer()
            Text(CurrencyFormatter.formatShort(value))
                .font(BBFont.bodyBold)
                .foregroundStyle(BBColor.primaryText)
        }
    }
}

#Preview {
    NavigationStack {
        SavedSplitDetailView(splitID: UUID())
    }
    .modelContainer(for: SavedSplit.self, inMemory: true)
}
