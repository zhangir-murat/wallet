import SwiftUI

struct ReaderSheet: View {
    private enum Stage: Equatable { case review, reader, receipt }

    let store: WalletStore
    let initialItemID: String
    var isIdentity = false
    @Environment(\.dismiss) private var dismiss
    @State private var selectedItem: String?
    @State private var merchantIndex = 0
    @State private var stage = Stage.review
    @State private var declined = false

    private var item: WalletItem? { store.item(selectedItem ?? initialItemID) }
    private var merchant: Merchant { Merchant.samples[merchantIndex] }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let item {
                        WalletCardFace(item: item, compact: true)
                        stageContent(item)
                    }
                }
                .frame(maxWidth: 510)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .background(Color.walletPaper.ignoresSafeArea())
            .navigationTitle(isIdentity ? "Present ID" : "Demo checkout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .alert("Demo payment declined", isPresented: $declined) {
                Button("Choose a card") { stage = .review }
            } message: {
                Text("This card has insufficient demo funds.")
            }
        }
    }

    @ViewBuilder
    private func stageContent(_ item: WalletItem) -> some View {
        switch stage {
        case .review:
            if isIdentity {
                status(title: "Review the demo ID", icon: "person.text.rectangle",
                       message: "The simulated reader requests the sample name and confirmation that the holder is over 21.")
                WalletPanel {
                    VStack(spacing: 10) {
                        WalletField(title: "Name", value: item.identity?.holder ?? "Alex Rivera")
                        WalletField(title: "Age check", value: "Over 21")
                    }
                }
            } else {
                WalletPanel {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("Card", selection: Binding(get: { selectedItem ?? initialItemID }, set: { selectedItem = $0 })) {
                            ForEach(store.paymentItems) { card in
                                Text(card.title).tag(card.id)
                            }
                        }
                        Divider()
                        Picker("Merchant", selection: $merchantIndex) {
                            ForEach(Merchant.samples.indices, id: \.self) { index in
                                Text(Merchant.samples[index].id).tag(index)
                            }
                        }
                        Divider()
                        WalletField(title: "Demo total", value: merchant.cents.dollars)
                    }
                    .pickerStyle(.menu)
                }
            }
            WalletButton(title: "Confirm simulation", icon: "checkmark.shield") { stage = .reader }
        case .reader:
            status(title: "Reader ready", icon: "wave.3.right.circle",
                   message: isIdentity ? "Tap to send the sample fields to the simulated reader." : "\(merchant.id) · \(merchant.cents.dollars)")
            WalletButton(title: "Simulate reader tap", icon: "wave.3.right") {
                guard stage == .reader else { return }
                if isIdentity || store.pay(with: item.id, at: merchant) {
                    stage = .receipt
                } else {
                    declined = true
                }
            }
        case .receipt:
            status(title: isIdentity ? "Demo ID presented" : "Demo payment complete",
                   icon: "checkmark.circle.fill",
                   message: isIdentity ? "The simulated reader received the sample name and age check." : "\(merchant.id) · \(merchant.cents.dollars)")
            WalletButton(title: "Done", icon: "checkmark") { dismiss() }
        }
    }

    private func status(title: String, icon: String, message: String) -> some View {
        WalletPanel {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon).font(.title2).foregroundStyle(Color.walletAction).accessibilityHidden(true)
                Text(title)
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityAddTraits(.isHeader)
                Text(message).font(.subheadline).foregroundStyle(Color.walletMuted)
            }
        }
    }
}

struct CashSheet: View {
    let store: WalletStore
    let itemID: String
    let action: CashAction
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var amount = ""
    @State private var person = "Maya"
    @State private var insufficientBalance = false
    private let people = ["Maya", "Jordan", "Sam", "Priya", "Leo"]

    private var cents: Int? { Int.cashCents(from: amount, separator: locale.decimalSeparator ?? ".") }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Amount in USD", text: $amount)
                        .keyboardType(.decimalPad)
                    if action == .add {
                        LabeledContent("From", value: "Demo bank")
                    } else {
                        Picker(action == .send ? "To" : "From", selection: $person) {
                            ForEach(people, id: \.self) { Text($0) }
                        }
                    }
                    LabeledContent("Demo balance", value: (store.item(itemID)?.balance ?? 0).dollars)
                } footer: {
                    if action == .request {
                        Text("The sample contact pays the request after a few seconds.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.walletPaper)
            .navigationTitle(action.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action.title) {
                        guard let cents else { return }
                        if store.transfer(action, for: itemID, cents: cents, person: person) { dismiss() }
                        else { insufficientBalance = true }
                    }
                    .disabled(cents == nil)
                }
            }
            .alert("Insufficient demo cash balance", isPresented: $insufficientBalance) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}
