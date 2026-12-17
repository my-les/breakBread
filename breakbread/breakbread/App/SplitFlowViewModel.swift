import SwiftUI

@Observable
class SplitFlowViewModel {
    var currentUserName: String = UserProfile.guest.displayName
    var restaurant: Restaurant?
    var members: [PartyMember] = []
    var lineItems: [LineItem] = []
    var subtotal: Double = 0
    var tax: Double = 0
    var fees: Double = 0
    var tipPreset: TipPreset = UserPreferences.defaultTipPreset
    var customTipPercent: Double?
    /// JPEG/PNG (or other bitmap) bytes for the receipt preview and OCR.
    var receiptImageData: Data?
    var isProcessingReceipt = false
    var ocrError: String?
    /// Lines flagged after OCR validation / low confidence (review UI).
    var uncertainLineIDs: Set<UUID> = []
    var receiptValidation: ReceiptValidationResult?
    var currentStep: SplitStep = .search
    var partyCount: Int = 2
    var isQuickTipFlow = false
    var payerMemberID: UUID?
    var requestStatuses: [UUID: PaymentRequestStatus] = [:]
    var preferredRequestMethod: RequestMethod = .venmo
    var restaurantMenu: [MenuSection] = []
    var isLoadingMenu = false
    /// When starting from a saved party, dinners persist against this id.
    var activePartyID: UUID?

    enum SplitStep: Int, CaseIterable {
        case search = 0
        case menuPicker = 10
        case party = 1
        case scan = 2
        case review = 3
        case assign = 4
        case tip = 5
        case quickTip = 6
        case splitEven = 9
        case summary = 7
        case payment = 8
    }

    var tipPercent: Double {
        customTipPercent ?? tipPreset.rawValue
    }

    var tipAmount: Double {
        subtotal * tipPercent / 100
    }

    var total: Double {
        subtotal + tax + fees + tipAmount
    }

    var isUsingCustomTip: Bool {
        customTipPercent != nil
    }

    func selectTipPreset(_ preset: TipPreset) {
        customTipPercent = nil
        tipPreset = preset
    }

    var payerMember: PartyMember? {
        guard let payerMemberID else { return nil }
        return members.first(where: { $0.id == payerMemberID })
    }

    var requestRecipients: [PartyMember] {
        members.filter { $0.id != payerMemberID }
    }

    func totalForMember(_ member: PartyMember) -> Double {
        let itemTotal = lineItems.reduce(0.0) { sum, item in
            sum + item.amount(for: member.id)
        }

        let hasAssignments = lineItems.contains { $0.assignedUnitCount > 0 }

        guard subtotal > 0, hasAssignments else {
            let evenShare = total / Double(max(members.count, 1))
            return evenShare
        }

        let proportion = itemTotal / subtotal
        let memberTax = tax * proportion
        let memberFees = fees * proportion
        let memberTip = tipAmount * proportion
        return itemTotal + memberTax + memberFees + memberTip
    }

    func itemsForMember(_ member: PartyMember) -> [LineItem] {
        lineItems.filter { $0.units(for: member.id) > 0 }
    }

    func unitsAssigned(item: LineItem, member: PartyMember) -> Int {
        guard let index = lineItems.firstIndex(where: { $0.id == item.id }) else { return 0 }
        return lineItems[index].units(for: member.id)
    }

    /// Single-unit lines: toggle on/off. Multi-unit: add one for this member when possible.
    func toggleAssignment(item: LineItem, member: PartyMember) {
        guard let index = lineItems.firstIndex(where: { $0.id == item.id }) else { return }
        if lineItems[index].quantity == 1 {
            if lineItems[index].units(for: member.id) > 0 {
                lineItems[index].unitAssignments.removeValue(forKey: member.id)
            } else {
                lineItems[index].unitAssignments = [member.id: 1]
            }
            return
        }
        incrementAssignment(item: item, member: member)
    }

    func incrementAssignment(item: LineItem, member: PartyMember) {
        guard let index = lineItems.firstIndex(where: { $0.id == item.id }) else { return }
        let row = lineItems[index]
        guard row.unassignedUnitCount > 0 else { return }
        let current = row.units(for: member.id)
        lineItems[index].unitAssignments[member.id] = current + 1
    }

    func decrementAssignment(item: LineItem, member: PartyMember) {
        guard let index = lineItems.firstIndex(where: { $0.id == item.id }) else { return }
        let current = lineItems[index].units(for: member.id)
        guard current > 0 else { return }
        if current <= 1 {
            lineItems[index].unitAssignments.removeValue(forKey: member.id)
        } else {
            lineItems[index].unitAssignments[member.id] = current - 1
        }
    }

    func recalculateSubtotal() {
        subtotal = lineItems.reduce(0) { $0 + $1.price }
    }

    func addLineItem(name: String, price: Double, quantity: Int = 1) {
        let qty = min(99, max(1, quantity))
        let item = LineItem(name: name, quantity: qty, price: price)
        lineItems.append(item)
        recalculateSubtotal()
    }

    /// Applies OCR output to the split (line total per row; `LineItem.price` is the full line amount).
    func applyOCRResult(_ result: OCRResult) {
        lineItems = result.lineItems
        subtotal = result.subtotal > 0 ? result.subtotal : lineItems.reduce(0) { $0 + $1.price }
        tax = result.tax
        fees = result.fees
        if result.tip > 0 {
            // Printed tip → approximate tip percent for the tip step; user can still change it.
            let base = subtotal > 0 ? subtotal : 1
            customTipPercent = (result.tip / base) * 100
        }
        uncertainLineIDs = result.uncertainLineIDs
        receiptValidation = result.validation
        if let name = result.vendorName, restaurant == nil {
            restaurant = Restaurant(id: UUID().uuidString, name: name, address: "")
        }
        ocrError = nil
        recalculateSubtotal()
    }

    func removeLineItem(at offsets: IndexSet) {
        lineItems.remove(atOffsets: offsets)
        recalculateSubtotal()
    }

    func generateShareText() -> String {
        var text = "breakbread. split\n"
        if let name = restaurant?.name {
            text += "\(name)\n"
        }
        text += String(repeating: "-", count: 30) + "\n"
        for member in members {
            let amount = totalForMember(member)
            text += "\(member.name): $\(String(format: "%.2f", amount))\n"
        }
        text += String(repeating: "-", count: 30) + "\n"
        text += "fees: $\(String(format: "%.2f", fees))\n"
        text += "total: $\(String(format: "%.2f", total))\n"
        text += "tip: \(Int(tipPercent))%\n"
        return text
    }

    func prepareQuickTipMembers(count: Int) {
        let safeCount = max(2, count)
        partyCount = safeCount
        members = [PartyMember(name: resolvedCurrentUserName, isCurrentUser: true)]
        for index in 2...safeCount {
            members.append(PartyMember(name: "Person \(index)"))
        }
        if payerMemberID == nil {
            payerMemberID = members.first?.id
        }
    }

    func setPayer(_ member: PartyMember) {
        payerMemberID = member.id
        if requestStatuses[member.id] != nil {
            requestStatuses[member.id] = nil
        }
    }

    func requestStatus(for member: PartyMember) -> PaymentRequestStatus {
        requestStatuses[member.id] ?? .notSent
    }

    func markRequestSent(for member: PartyMember) {
        requestStatuses[member.id] = .sent
    }

    func markRequestPaid(for member: PartyMember) {
        requestStatuses[member.id] = .paid
    }

    var allRequestsSent: Bool {
        let recipients = requestRecipients
        guard !recipients.isEmpty else { return false }
        return recipients.allSatisfy { requestStatuses[$0.id] == .sent || requestStatuses[$0.id] == .paid }
    }

    func loadMenu(sections: [MenuSection]) {
        restaurantMenu = sections
    }

    var hasMenu: Bool {
        !restaurantMenu.isEmpty
    }

    var resolvedCurrentUserName: String {
        let trimmed = currentUserName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? UserProfile.guest.displayName : trimmed
    }

    func syncCurrentUserName(_ name: String) {
        currentUserName = name
    }

    func reset() {
        restaurant = nil
        members = []
        lineItems = []
        subtotal = 0
        tax = 0
        fees = 0
        tipPreset = UserPreferences.defaultTipPreset
        customTipPercent = nil
        restaurantMenu = []
        isLoadingMenu = false
        receiptImageData = nil
        isProcessingReceipt = false
        ocrError = nil
        uncertainLineIDs = []
        receiptValidation = nil
        currentStep = .search
        partyCount = 2
        isQuickTipFlow = false
        payerMemberID = nil
        requestStatuses = [:]
        preferredRequestMethod = .venmo
        activePartyID = nil
    }

    func loadParty(_ party: SavedParty) {
        members = party.getMembers()
        partyCount = max(2, members.count)
        activePartyID = party.id
        if payerMemberID == nil {
            payerMemberID = members.first(where: \.isCurrentUser)?.id ?? members.first?.id
        }
    }
}
