import SwiftUI

struct ReceiptReviewView: View {
    @Environment(SplitFlowViewModel.self) private var vm
    @Environment(\.splitFlowNav) private var nav

    @State private var showingAddItem = false
    @State private var newItemName = ""
    @State private var newItemQuantity = "1"
    @State private var newItemPrice = ""
    @State private var editingItemID: UUID?
    @State private var editingBackup: (id: UUID, name: String, quantity: Int, price: Double)?
    @State private var editName = ""
    @State private var editQuantity = ""
    @State private var editPrice = ""
    @State private var showingRescanSheet = false
    @State private var editingTax = false
    @State private var taxText = ""
    @State private var editingFees = false
    @State private var feesText = ""

    var body: some View {
        @Bindable var vm = vm

        VStack(spacing: 0) {
            flowHeader(title: "review items", step: "step 4 of 6") {
                nav.back()
            }
            .padding(.horizontal, BBSpacing.lg)

            ScrollView {
                VStack(spacing: BBSpacing.lg) {
                    if vm.restaurant != nil {
                        restaurantHeader
                    }

                    if let validation = vm.receiptValidation, validation.hasMismatch {
                        validationBanner(validation)
                    }

                    if vm.lineItems.isEmpty {
                        Button {
                            vm.ocrError = nil
                            showingRescanSheet = true
                        } label: {
                            BBCard {
                                VStack(spacing: BBSpacing.sm) {
                                    Image(systemName: "text.viewfinder")
                                        .font(.system(size: 28))
                                        .foregroundStyle(BBColor.secondaryText)
                                    Text("no items found — tap to upload or scan")
                                        .font(BBFont.body)
                                        .foregroundStyle(BBColor.secondaryText)
                                    Text("or add lines manually below")
                                        .font(BBFont.caption)
                                        .foregroundStyle(BBColor.secondaryText)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, BBSpacing.md)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    if let err = vm.ocrError, !err.isEmpty {
                        Text(err)
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.error)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, BBSpacing.lg)
                    }

                    itemsList
                    addItemSection

                    Divider()
                        .padding(.horizontal, BBSpacing.lg)

                    totalsSection
                }
                .padding(.top, BBSpacing.lg)
                .padding(.bottom, BBSpacing.xl)
            }

            bottomBar
        }
        .background(BBColor.background)
        .navigationBarHidden(true)
        .dismissKeyboardOnTap()
        .sheet(isPresented: $showingRescanSheet) {
            ReceiptRescanSheet()
        }
    }

    private func validationBanner(_ validation: ReceiptValidationResult) -> some View {
        BBCardOutlined {
            VStack(alignment: .leading, spacing: BBSpacing.xs) {
                Text("worth a second look")
                    .font(BBFont.captionBold)
                    .foregroundStyle(BBColor.secondaryText)
                    .tracking(1)
                Text(validation.summaryLine)
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.primaryText)
                Text("tap a flagged line to edit — totals stay yours to confirm.")
                    .font(BBFont.small)
                    .foregroundStyle(BBColor.secondaryText)
            }
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    // MARK: - Restaurant Header

    private var restaurantHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.restaurant?.name ?? "")
                    .font(BBFont.sectionHeader)
                    .foregroundStyle(BBColor.primaryText)
                Text(vm.restaurant?.address ?? "")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.secondaryText)
            }
            Spacer()
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    // MARK: - Items List

    private var itemsList: some View {
        VStack(spacing: 0) {
            ForEach(vm.lineItems) { item in
                itemRow(item)
            }
            .onDelete { offsets in
                vm.removeLineItem(at: offsets)
            }
        }
    }

    private func itemRow(_ item: LineItem) -> some View {
        VStack(spacing: 0) {
            if editingItemID == item.id {
                HStack(spacing: BBSpacing.sm) {
                    TextField("name", text: $editName)
                        .font(BBFont.body)
                        .padding(.horizontal, BBSpacing.sm)
                        .frame(height: 40)
                        .background(BBColor.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                    TextField("qty", text: $editQuantity)
                        .font(BBFont.body)
                        #if os(iOS) || os(tvOS) || os(visionOS)
                        .keyboardType(.numberPad)
                        #endif
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, BBSpacing.xs)
                        .frame(width: 44, height: 40)
                        .background(BBColor.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                    TextField("each $", text: $editPrice)
                        .font(BBFont.body)
                        #if os(iOS) || os(tvOS) || os(visionOS)
                        .keyboardType(.decimalPad)
                        #endif
                        .padding(.horizontal, BBSpacing.sm)
                        .frame(width: 88, height: 40)
                        .background(BBColor.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                    Button {
                        saveEdit(for: item)
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(BBColor.success)
                    }

                    Button {
                        cancelEdit()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(BBColor.border)
                    }
                }
                .padding(.horizontal, BBSpacing.lg)
                .padding(.vertical, BBSpacing.sm)
                .onChange(of: editName) { _, _ in
                    if editingItemID == item.id { applyLiveEditFromFields(for: item) }
                }
                .onChange(of: editQuantity) { _, _ in
                    if editingItemID == item.id { applyLiveEditFromFields(for: item) }
                }
                .onChange(of: editPrice) { _, _ in
                    if editingItemID == item.id { applyLiveEditFromFields(for: item) }
                }
            } else {
                let uncertain = vm.uncertainLineIDs.contains(item.id)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: BBSpacing.xs) {
                            Text(item.name)
                                .font(BBFont.body)
                                .foregroundStyle(BBColor.primaryText)
                            if uncertain {
                                Text("check")
                                    .font(BBFont.small)
                                    .foregroundStyle(BBColor.secondaryText)
                                    .tracking(0.5)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .overlay {
                                        Capsule().strokeBorder(BBColor.border, lineWidth: 1)
                                    }
                            }
                        }
                        if item.quantity > 1 {
                            Text("\(item.quantity) × \(CurrencyFormatter.formatShort(item.unitPrice)) each")
                                .font(BBFont.caption)
                                .foregroundStyle(BBColor.secondaryText)
                        }
                    }

                    Spacer()

                    Text(CurrencyFormatter.formatShort(item.price))
                        .font(BBFont.bodyBold)
                        .foregroundStyle(BBColor.primaryText)

                    Button {
                        startEditing(item)
                    } label: {
                        Image(systemName: "pencil.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(BBColor.secondaryText)
                    }

                    Button {
                        if let index = vm.lineItems.firstIndex(where: { $0.id == item.id }) {
                            vm.removeLineItem(at: IndexSet(integer: index))
                            HapticManager.tap()
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(BBColor.border)
                    }
                }
                .padding(.horizontal, BBSpacing.lg)
                .padding(.vertical, BBSpacing.sm)
                .background(uncertain ? BBColor.cardSurface.opacity(0.9) : Color.clear)
                .overlay(alignment: .leading) {
                    if uncertain {
                        Rectangle()
                            .fill(BBColor.secondaryText.opacity(0.35))
                            .frame(width: 2)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    startEditing(item)
                }
            }
        }
    }

    private func startEditing(_ item: LineItem) {
        editingBackup = (item.id, item.name, item.quantity, item.price)
        editName = item.name
        editQuantity = String(item.quantity)
        editPrice = item.unitPrice > 0 ? String(format: "%.2f", item.unitPrice) : ""
        editingItemID = item.id
        HapticManager.selection()
    }

    private func applyLiveEditFromFields(for item: LineItem) {
        guard let index = vm.lineItems.firstIndex(where: { $0.id == item.id }) else { return }
        let trimmedName = editName.trimmingCharacters(in: .whitespaces)
        let qty = parsedManualQuantity(from: editQuantity)
        let unit = parsedUnitPrice(from: editPrice)
        if !trimmedName.isEmpty {
            vm.lineItems[index].name = trimmedName
        }
        vm.lineItems[index].quantity = qty
        vm.lineItems[index].price = max(0, unit) * Double(qty)
        vm.recalculateSubtotal()
    }

    private func saveEdit(for item: LineItem) {
        applyLiveEditFromFields(for: item)
        editingBackup = nil
        editingItemID = nil
        HapticManager.tap()
    }

    private func cancelEdit() {
        if let b = editingBackup, let idx = vm.lineItems.firstIndex(where: { $0.id == b.id }) {
            vm.lineItems[idx].name = b.name
            vm.lineItems[idx].quantity = b.quantity
            vm.lineItems[idx].price = b.price
            vm.recalculateSubtotal()
        }
        editingBackup = nil
        editingItemID = nil
        HapticManager.tap()
    }

    // MARK: - Add Item

    private var addItemSection: some View {
        VStack(spacing: BBSpacing.sm) {
            if showingAddItem {
                VStack(alignment: .leading, spacing: BBSpacing.xs) {
                    Text("enter each price; we multiply by quantity for the line total")
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.secondaryText)
                        .padding(.horizontal, BBSpacing.lg)

                    HStack(spacing: BBSpacing.sm) {
                        TextField("item name", text: $newItemName)
                            .font(BBFont.body)
                            .padding(.horizontal, BBSpacing.md)
                            .frame(height: 44)
                            .background(BBColor.cardSurface)
                            .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                        TextField("qty", text: $newItemQuantity)
                            .font(BBFont.body)
                            #if os(iOS) || os(tvOS) || os(visionOS)
                            .keyboardType(.numberPad)
                            #endif
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, BBSpacing.xs)
                            .frame(width: 44, height: 44)
                            .background(BBColor.cardSurface)
                            .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                        TextField("each $", text: $newItemPrice)
                            .font(BBFont.body)
                            #if os(iOS) || os(tvOS) || os(visionOS)
                            .keyboardType(.decimalPad)
                            #endif
                            .padding(.horizontal, BBSpacing.md)
                            .frame(width: 88, height: 44)
                            .background(BBColor.cardSurface)
                            .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                        Button {
                            addItem()
                        } label: {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(BBColor.accent)
                        }
                        .disabled(newItemName.trimmingCharacters(in: .whitespaces).isEmpty || parsedUnitPrice(from: newItemPrice) <= 0)
                    }
                    .padding(.horizontal, BBSpacing.lg)

                    if pendingAddLineTotal > 0 {
                        Text("line total: \(CurrencyFormatter.formatShort(pendingAddLineTotal))")
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.secondaryText)
                            .padding(.horizontal, BBSpacing.lg)
                    }
                }
            }

            Button {
                showingAddItem.toggle()
            } label: {
                HStack {
                    Image(systemName: showingAddItem ? "chevron.up" : "plus")
                        .font(.system(size: 12, weight: .semibold))
                    Text(showingAddItem ? "done adding" : "add item")
                        .font(BBFont.captionBold)
                        .tracking(0.5)
                }
                .foregroundStyle(BBColor.secondaryText)
            }
            .padding(.horizontal, BBSpacing.lg)
        }
    }

    // MARK: - Totals

    private var totalsSection: some View {
        VStack(spacing: BBSpacing.sm) {
            totalRow("subtotal", value: displaySubtotal)
            taxRow
            feesRow
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    private func totalRow(_ label: String, value: Double) -> some View {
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

    private var taxRow: some View {
        HStack {
            Text("tax")
                .font(BBFont.body)
                .foregroundStyle(BBColor.secondaryText)
            Spacer()

            if editingTax {
                HStack(spacing: BBSpacing.xs) {
                    Text("$")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                    TextField("0.00", text: $taxText)
                        .font(BBFont.bodyBold)
                        .keyboardType(.decimalPad)
                        .frame(width: 70)
                        .padding(.horizontal, BBSpacing.xs)
                        .padding(.vertical, 4)
                        .background(BBColor.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                    Button {
                        vm.tax = Double(taxText.replacingOccurrences(of: "$", with: "")) ?? 0
                        editingTax = false
                        HapticManager.tap()
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(BBColor.success)
                    }
                }
            } else {
                Button {
                    taxText = vm.tax > 0 ? String(format: "%.2f", vm.tax) : ""
                    editingTax = true
                    HapticManager.selection()
                } label: {
                    HStack(spacing: 4) {
                        Text(CurrencyFormatter.formatShort(vm.tax))
                            .font(BBFont.bodyBold)
                            .foregroundStyle(BBColor.primaryText)
                        Image(systemName: "pencil.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(BBColor.secondaryText)
                    }
                }
            }
        }
    }

    private var feesRow: some View {
        HStack {
            Text("fees")
                .font(BBFont.body)
                .foregroundStyle(BBColor.secondaryText)
            Spacer()

            if editingFees {
                HStack(spacing: BBSpacing.xs) {
                    Text("$")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                    TextField("0.00", text: $feesText)
                        .font(BBFont.bodyBold)
                        .keyboardType(.decimalPad)
                        .frame(width: 70)
                        .padding(.horizontal, BBSpacing.xs)
                        .padding(.vertical, 4)
                        .background(BBColor.cardSurface)
                        .clipShape(RoundedRectangle(cornerRadius: BBRadius.sm))

                    Button {
                        vm.fees = Double(feesText.replacingOccurrences(of: "$", with: "")) ?? 0
                        editingFees = false
                        HapticManager.tap()
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(BBColor.success)
                    }
                }
            } else {
                Button {
                    feesText = vm.fees > 0 ? String(format: "%.2f", vm.fees) : ""
                    editingFees = true
                    HapticManager.selection()
                } label: {
                    HStack(spacing: 4) {
                        Text(CurrencyFormatter.formatShort(vm.fees))
                            .font(BBFont.bodyBold)
                            .foregroundStyle(BBColor.primaryText)
                        Image(systemName: "pencil.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(BBColor.secondaryText)
                    }
                }
            }
        }
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack {
                VStack(alignment: .leading) {
                    Text("\(vm.lineItems.count) items")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                    Text(CurrencyFormatter.formatShort(displaySubtotal))
                        .font(BBFont.sectionHeader)
                        .foregroundStyle(BBColor.primaryText)
                }

                Spacer()

                BBButton(title: "assign items") {
                    HapticManager.tap()
                    commitPendingAddIfNeeded()
                    nav.advance(.assign)
                }
                .frame(width: 180)
            }
            .padding(.horizontal, BBSpacing.lg)
            .padding(.vertical, BBSpacing.md)
            .padding(.bottom, BBSpacing.sm)
        }
        .background(BBColor.background)
    }

    // MARK: - Subtotal preview (committed rows + in-progress add row)

    private var pendingAddLineTotal: Double {
        guard showingAddItem else { return 0 }
        let unit = parsedUnitPrice(from: newItemPrice)
        guard unit > 0 else { return 0 }
        let qty = parsedManualQuantity(from: newItemQuantity)
        return unit * Double(qty)
    }

    /// Subtotal including the add row preview when the user has entered a valid unit price.
    private var displaySubtotal: Double {
        vm.subtotal + pendingAddLineTotal
    }

    // MARK: - Helpers

    private func parsedManualQuantity(from string: String) -> Int {
        max(1, min(99, Int(string.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 1))
    }

    private func parsedUnitPrice(from string: String) -> Double {
        Double(string.replacingOccurrences(of: "$", with: "").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    private func addItem() {
        let name = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        let unit = parsedUnitPrice(from: newItemPrice)
        let qty = parsedManualQuantity(from: newItemQuantity)
        guard !name.isEmpty, unit > 0 else { return }
        vm.addLineItem(name: name, price: unit * Double(qty), quantity: qty)
        newItemName = ""
        newItemQuantity = "1"
        newItemPrice = ""
        HapticManager.tap()
    }

    /// If the add row is filled but not confirmed, include it when leaving for assignment so totals stay consistent.
    private func commitPendingAddIfNeeded() {
        guard showingAddItem else { return }
        let name = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, parsedUnitPrice(from: newItemPrice) > 0 else { return }
        addItem()
    }
}

#Preview {
    let vm = SplitFlowViewModel()
    vm.lineItems = [
        LineItem(name: "Margherita Pizza", price: 18.00),
        LineItem(name: "Caesar Salad", price: 14.00),
        LineItem(name: "Sparkling Water", quantity: 2, price: 16.00),
    ]
    vm.subtotal = 40.00
    vm.tax = 3.55

    return ReceiptReviewView()
        .environment(vm)
}
