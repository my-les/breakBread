import SwiftUI
import SwiftData

struct SplitHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Router.self) private var router
    @Query(sort: \SavedSplit.createdAt, order: .reverse) private var splits: [SavedSplit]
    @State private var searchText = ""
    @State private var showPendingOnly = false

    var body: some View {
        VStack(spacing: 0) {
            header
            BBSearchField(text: $searchText, placeholder: "search history")
                .padding(.horizontal, BBSpacing.lg)
                .padding(.bottom, BBSpacing.sm)

            filterBar
                .padding(.horizontal, BBSpacing.lg)
                .padding(.bottom, BBSpacing.md)

            if filteredSplits.isEmpty {
                emptyState
            } else {
                splitsList
            }
        }
        .background(BBColor.background)
    }

    private var header: some View {
        HStack {
            Text("history")
                .font(BBFont.title)
                .foregroundStyle(BBColor.primaryText)
            Spacer()
            if pendingCount > 0 {
                Button {
                    Task { await remindAll() }
                } label: {
                    Text("remind unpaid")
                        .font(BBFont.captionBold)
                        .foregroundStyle(BBColor.primaryText)
                }
            }
        }
        .padding(.horizontal, BBSpacing.lg)
        .padding(.top, BBSpacing.md)
        .padding(.bottom, BBSpacing.sm)
    }

    private var filterBar: some View {
        HStack(spacing: BBSpacing.sm) {
            filterChip(title: "all", selected: !showPendingOnly) {
                showPendingOnly = false
            }
            filterChip(title: "pending", selected: showPendingOnly) {
                showPendingOnly = true
            }
            Spacer()
            if pendingCount > 0 {
                Text("\(pendingCount) unpaid")
                    .font(BBFont.small)
                    .foregroundStyle(BBColor.secondaryText)
            }
        }
    }

    private func filterChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(BBFont.captionBold)
                .foregroundStyle(selected ? BBColor.onAccent : BBColor.primaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(selected ? BBColor.accent : BBColor.cardSurface)
                .clipShape(Capsule())
                .overlay {
                    if !selected {
                        Capsule().strokeBorder(BBColor.border, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: BBSpacing.lg) {
            Spacer()
            Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(BBColor.secondaryText)
            Text(showPendingOnly ? "no pending splits" : "no splits yet")
                .font(BBFont.body)
                .foregroundStyle(BBColor.secondaryText)
            Text(showPendingOnly ? "everyone’s settled up" : "your split history will appear here")
                .font(BBFont.caption)
                .foregroundStyle(BBColor.secondaryText)
            Spacer()
        }
    }

    private var splitsList: some View {
        ScrollView {
            LazyVStack(spacing: BBSpacing.sm) {
                ForEach(filteredSplits) { split in
                    splitRow(split)
                }
            }
            .padding(.horizontal, BBSpacing.lg)
        }
    }

    private func splitRow(_ split: SavedSplit) -> some View {
        Button {
            router.push(.splitDetail(split.id))
        } label: {
            HStack(spacing: BBSpacing.md) {
                RoundedRectangle(cornerRadius: BBRadius.sm)
                    .fill(BBColor.cardSurface)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: "receipt")
                            .font(.system(size: 18))
                            .foregroundStyle(BBColor.secondaryText)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(split.restaurantName ?? "Split")
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)

                    HStack(spacing: BBSpacing.xs) {
                        Text("\(split.memberCount) people")
                        Text("·")
                        Text(split.createdAt.formatted(.dateTime.month(.abbreviated).day()))
                        if split.hasPendingSettlements() {
                            Text("· pending")
                                .foregroundStyle(BBColor.accent)
                        }
                    }
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(CurrencyFormatter.formatShort(split.total))
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)
                    Text("you: \(CurrencyFormatter.formatShort(split.userShare))")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                }
            }
            .padding(BBSpacing.md)
            .background(BBColor.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: BBRadius.md))
        }
        .buttonStyle(.plain)
    }

    private var pendingCount: Int {
        splits.filter { $0.hasPendingSettlements() }.count
    }

    private var filteredSplits: [SavedSplit] {
        var list = Array(splits)
        if showPendingOnly {
            list = list.filter { $0.hasPendingSettlements() }
        }
        if searchText.isEmpty { return list }
        return list.filter {
            $0.restaurantName?.localizedCaseInsensitiveContains(searchText) ?? false
        }
    }

    @MainActor
    private func remindAll() async {
        var total = 0
        for split in splits where split.hasPendingSettlements() {
            total += await ReminderService.shared.remindAllUnpaid(on: split)
        }
        Analytics.shared.track(.remindAll(count: total))
        if total > 0 { HapticManager.success() }
    }
}

#Preview {
    SplitHistoryView()
        .environment(Router())
        .modelContainer(for: SavedSplit.self, inMemory: true)
}
