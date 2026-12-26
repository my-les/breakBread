import Foundation
import SwiftData

// FinanceKit is STRONGLY linked (LC_LOAD_DYLIB) whenever `import FinanceKit` is compiled
// with IPHONEOS_DEPLOYMENT_TARGET >= 17.4. The framework is missing on physical iPadOS,
// which crashes App Review's automated launch. Keep BREAKBREAD_FINANCEKIT_ENABLED
// undefined until the managed entitlement is granted, then add it to
// SWIFT_ACTIVE_COMPILATION_CONDITIONS (see Docs/IOS27_AI_SETUP.md).
#if BREAKBREAD_FINANCEKIT_ENABLED && canImport(FinanceKit)
import FinanceKit
#endif

/// Matches peer cash / card deposits to unpaid breakbread debts.
/// Requires the managed FinanceKit entitlement — gated cleanly when unavailable.
actor FinanceKitSettlementService {
    static let shared = FinanceKitSettlementService()

    enum MatchResult: Sendable {
        case unavailable
        case denied
        case matched(Int)
    }

    var isSupportedOnThisDevice: Bool {
        #if BREAKBREAD_FINANCEKIT_ENABLED && canImport(FinanceKit)
        if #available(iOS 17.4, *) {
            return FinanceStore.isDataAvailable(.financialData)
        }
        #endif
        return false
    }

    func matchIncomingPayments(for splitID: UUID?) async -> MatchResult {
        #if BREAKBREAD_FINANCEKIT_ENABLED && canImport(FinanceKit)
        guard #available(iOS 17.4, *) else { return .unavailable }
        guard FinanceStore.isDataAvailable(.financialData) else { return .unavailable }

        let store = FinanceStore.shared
        let status: AuthorizationStatus
        do {
            status = try await store.requestAuthorization()
        } catch {
            return .unavailable
        }

        guard status == .authorized else { return .denied }

        let since = Calendar.current.date(byAdding: .day, value: -45, to: .now) ?? Date.distantPast
        // `#Predicate` cannot compare FinanceKit enum cases reliably on Xcode 27.3 —
        // filter date in the predicate, then credits in Swift.
        let predicate = #Predicate<Transaction> {
            $0.transactionDate > since
        }
        let query = TransactionQuery(
            sortDescriptors: [SortDescriptor(\.transactionDate, order: .reverse)],
            predicate: predicate,
            limit: 100,
            offset: nil
        )

        let credits: [Transaction]
        do {
            let recent = try await store.transactions(query: query)
            credits = recent.filter { $0.creditDebitIndicator == .credit }
        } catch {
            return .unavailable
        }

        return await applyMatches(credits: credits, splitID: splitID)
        #else
        return .unavailable
        #endif
    }

    #if BREAKBREAD_FINANCEKIT_ENABLED && canImport(FinanceKit)
    @available(iOS 17.4, *)
    private func applyMatches(credits: [Transaction], splitID: UUID?) async -> MatchResult {
        do {
            let container = try ModelContainer(
                for: SavedSplit.self,
                SavedParty.self,
                CrowdsourcedMenuItem.self,
                FavoriteRestaurant.self,
                WishlistRestaurant.self
            )
            let context = ModelContext(container)
            var descriptor = FetchDescriptor<SavedSplit>(
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
            descriptor.fetchLimit = 40
            var splits = try context.fetch(descriptor)
            if let splitID {
                splits = splits.filter { $0.id == splitID }
            }

            var matched = 0
            var consumed = Set<UUID>()

            for split in splits {
                var statuses = split.getRequestStatuses()
                let totals = split.getMemberTotals()
                let members = split.getMembers()
                let payerID = split.payerMemberID

                for member in members {
                    if let payerID, member.id == payerID { continue }
                    if statuses[member.id] == .paid { continue }

                    let owed = totals[member.id] ?? (split.total / Double(max(split.memberCount, 1)))
                    guard owed > 0 else { continue }

                    guard let tx = credits.first(where: { credit in
                        guard !consumed.contains(credit.id) else { return false }
                        let amount = NSDecimalNumber(decimal: credit.transactionAmount.amount).doubleValue
                        guard abs(amount - owed) < 0.03 else { return false }
                        return Self.descriptionMentions(memberName: member.name, transaction: credit)
                    }) else {
                        continue
                    }

                    statuses[member.id] = .paid
                    consumed.insert(tx.id)
                    matched += 1
                }

                split.setRequestStatuses(statuses)
            }

            try context.save()
            return .matched(matched)
        } catch {
            return .unavailable
        }
    }

    @available(iOS 17.4, *)
    private static func descriptionMentions(memberName: String, transaction: Transaction) -> Bool {
        let needle = memberName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return true }

        let haystack = [
            transaction.transactionDescription,
            transaction.originalTransactionDescription,
            transaction.merchantName ?? ""
        ]
            .joined(separator: " ")
            .lowercased()

        // Amount-only match when the bank description carries no useful text.
        if haystack.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }

        if haystack.contains(needle) { return true }

        let tokens = needle
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
            .filter { $0.count > 2 }
        return tokens.contains { haystack.contains($0) }
    }
    #endif
}
