import SwiftUI

/// Identifies which `PartyMember` row is being edited in a sheet.
struct PartyMemberEditingToken: Identifiable, Hashable {
    let id: UUID
}

/// Edit name + optional Venmo / Cash App for one party member (split flow or saved party).
struct PartyMemberEditorSheet: View {
    @Binding var member: PartyMember
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var venmo: String = ""
    @State private var cashApp: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BBSpacing.lg) {
                    BBInputField(label: "NAME", text: $name, placeholder: "friend")

                    BBInputField(
                        label: "VENMO (OPTIONAL)",
                        text: $venmo,
                        placeholder: "@username"
                    )

                    BBInputField(
                        label: "CASH APP (OPTIONAL)",
                        text: $cashApp,
                        placeholder: "$cashtag"
                    )

                    Text("used when you send a Venmo or Cash App request to this person.")
                        .font(BBFont.small)
                        .foregroundStyle(BBColor.secondaryText)
                }
                .padding(.horizontal, BBSpacing.lg)
                .padding(.top, BBSpacing.md)
            }
            .background(BBColor.background)
            .navigationTitle("edit member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel") {
                        dismiss()
                    }
                    .font(BBFont.body)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("done") {
                        applyAndDismiss()
                    }
                    .font(BBFont.bodyBold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                name = member.name
                venmo = member.venmoUsername.map { "@\($0)" } ?? ""
                cashApp = member.cashAppUsername.map { "$\($0)" } ?? ""
            }
        }
    }

    private func applyAndDismiss() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        member.name = trimmed
        member.venmoUsername = PartyPaymentHandleNormalization.venmo(venmo)
        member.cashAppUsername = PartyPaymentHandleNormalization.cashApp(cashApp)
        dismiss()
    }
}
