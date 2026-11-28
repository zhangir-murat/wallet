import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

struct WalletItemDetail: View {
    private enum Sheet: Identifiable {
        case settings, reader, cash(CashAction)
        var id: String {
            switch self {
            case .settings: "settings"
            case .reader: "reader"
            case let .cash(action): action.rawValue
            }
        }
    }

    let store: WalletStore
    let itemID: String
    /// Embedded under an expanded card: no card face, no outer scroll view or navigation chrome.
    let embedded: Bool
    private let settingsRequest: Binding<Bool>?
    private let onRemoved: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?

    init(store: WalletStore, itemID: String, embedded: Bool = false,
         settingsRequest: Binding<Bool>? = nil, onRemoved: (() -> Void)? = nil) {
        self.store = store
        self.itemID = itemID
        self.embedded = embedded
        self.settingsRequest = settingsRequest
        self.onRemoved = onRemoved
    }

    var body: some View {
        if embedded { embeddedBody } else { screenBody }
    }

    private var embeddedBody: some View {
        Group {
            if let item = store.item(itemID) {
                VStack(alignment: .leading, spacing: 15) {
                    details(for: item)
                }
                .frame(maxWidth: 570, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(item: $sheet) { sheet in sheetContent(sheet) }
        .onChange(of: settingsRequest?.wrappedValue ?? false) { _, requested in
            guard requested else { return }
            sheet = .settings
            settingsRequest?.wrappedValue = false
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case .settings:
            ItemSettings(store: store, itemID: itemID) {
                if let onRemoved { onRemoved() } else { dismiss() }
            }
        case .reader:
            ReaderSheet(store: store, initialItemID: itemID, isIdentity: store.item(itemID)?.kind == .identity)
        case let .cash(action):
            CashSheet(store: store, itemID: itemID, action: action)
        }
    }

    private var screenBody: some View {
        Group {
            if let item = store.item(itemID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 15) {
                        WalletCardFace(item: item, defaultPayment: item.id == store.state.paymentCard)
                        details(for: item)
                    }
                    .frame(maxWidth: 570)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Item settings", systemImage: "ellipsis.circle") { sheet = .settings }
                            .labelStyle(.iconOnly)
                    }
                }
                .sheet(item: $sheet) { sheet in sheetContent(sheet) }
            }
        }
        .background(Color.walletPaper.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle(store.item(itemID)?.kind.title ?? "Wallet item")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func details(for item: WalletItem) -> some View {
        switch item.kind {
        case .credit, .debit, .cash, .health:
            paymentDetails(item)
        case .carKey, .homeKey:
            if let key = item.key { keyDetails(key, item: item) }
        case .identity:
            if let identity = item.identity { identityDetails(identity) }
        case .boarding:
            if let flight = item.flight { flightDetails(flight) }
            if !embedded { DemoCode(item: item) }
        case .membership:
            WalletPanel { WalletField(title: "Check-ins this month", value: "\(item.checkIns)") }
            WalletButton(title: "Simulate check-in", icon: "checkmark.circle") {
                store.editItem(item.id) { $0.checkIns += 1 }
            }
            if !embedded { DemoCode(item: item) }
        case .rewards:
            WalletPanel {
                VStack(alignment: .leading, spacing: 10) {
                    WalletField(title: "Stamps", value: "\(item.stamps) / 10")
                    ProgressView(value: Double(item.stamps), total: 10)
                        .accessibilityLabel("Stamps earned")
                    WalletField(title: "Free drinks available", value: "\(item.rewards)")
                }
            }
            HStack {
                WalletButton(title: "Add stamp", icon: "cup.and.saucer") {
                    store.editItem(item.id) {
                        $0.stamps += 1
                        if $0.stamps == 10 {
                            $0.stamps = 0
                            $0.rewards += 1
                        }
                    }
                }
                WalletButton(title: "Redeem", icon: "gift", primary: false) {
                    store.editItem(item.id) {
                        if $0.rewards > 0 { $0.rewards -= 1 }
                    }
                }
                .disabled(item.rewards == 0)
            }
            if !embedded { DemoCode(item: item) }
        case .pass:
            if !embedded { DemoCode(item: item) }
        }
    }

    private func paymentDetails(_ item: WalletItem) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            WalletPanel {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.kind == .credit ? "Demo card balance" : "Demo available balance")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.walletMuted)
                    Text(item.balance.dollars)
                        .font(.system(.largeTitle, design: .serif, weight: .semibold))
                        .foregroundStyle(Color.walletInk)
                        .monospacedDigit()
                    if !item.note.isEmpty {
                        Text(item.note).font(.footnote).foregroundStyle(Color.walletMuted)
                    }
                }
            }
            WalletButton(title: "Simulate tap to pay", icon: "wave.3.right") { sheet = .reader }
            if item.kind == .cash {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { cashButtons }
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(maxWidth: .infinity)
                    VStack(spacing: 8) { cashButtons }
                }
            }
            if item.id == "ever" {
                WalletPanel {
                    VStack(alignment: .leading, spacing: 8) {
                        WalletField(title: "Demo contributions", value: "$2,900 of $4,400")
                        ProgressView(value: 2900, total: 4400).accessibilityLabel("Demo contributions")
                    }
                }
            }
            Text("Activity")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            WalletPanel {
                if item.transactions.isEmpty {
                    Text("Simulated transactions will appear here.")
                        .font(.subheadline).foregroundStyle(Color.walletMuted)
                } else {
                    VStack(spacing: 11) {
                        ForEach(Array(item.transactions.prefix(12))) { entry in
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.label).font(.subheadline.weight(.medium))
                                    Text(entry.settlesAt == nil ? entry.time : "Pending")
                                        .font(.caption).foregroundStyle(Color.walletMuted)
                                }
                                Spacer(minLength: 12)
                                Text(entry.cents > 0 ? "+\(entry.cents.dollars)" : entry.cents.dollars)
                                    .monospacedDigit().font(.subheadline.weight(.semibold))
                                    .foregroundStyle(entry.cents > 0 && entry.settlesAt == nil ? Color.walletPositive : Color.walletInk)
                            }
                            .accessibilityElement(children: .combine)
                            if entry.id != item.transactions.prefix(12).last?.id { Divider() }
                        }
                    }
                }
            }
        }
        .foregroundStyle(Color.walletInk)
    }

    private var cashButtons: some View {
        ForEach(CashAction.allCases) { action in
            WalletButton(title: action.title, icon: action.icon, primary: false) {
                sheet = .cash(action)
            }
        }
    }

    private func keyDetails(_ key: KeyDetails, item: WalletItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            WalletPanel {
                VStack(spacing: 10) {
                    WalletField(title: "Status", value: key.isLocked ? "Locked" : "Unlocked")
                    if let battery = key.battery, let range = key.range {
                        WalletField(title: "Battery", value: "\(battery)%")
                        WalletField(title: "Range", value: "\(range) mi")
                        WalletField(title: "Trunk", value: key.trunkOpen ? "Open" : "Closed")
                        WalletField(title: "Climate", value: key.climate ? "On · 70°F" : "Off")
                        WalletField(title: "Lights", value: key.lights ? "On" : "Off")
                    }
                    WalletField(title: "Demo express mode", value: key.express ? "On" : "Off")
                }
            }
            let controls: [KeyAction] = item.kind == .homeKey ? [.lock] : [.lock, .trunk, .climate, .lights]
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 9)], spacing: 9) {
                ForEach(controls) { action in
                    WalletButton(title: action.title(for: key), icon: action.icon(for: key), primary: action == .lock) {
                        store.useKey(action, id: item.id)
                    }
                }
            }
            if !key.activity.isEmpty {
                Text("Activity")
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                WalletPanel {
                    VStack(spacing: 10) {
                        ForEach(Array(key.activity.prefix(6))) { event in
                            WalletField(title: event.label, value: event.time)
                        }
                    }
                }
            }
        }
        .foregroundStyle(Color.walletInk)
    }

    private func identityDetails(_ identity: IDDetails) -> some View {
        VStack(spacing: 14) {
            WalletPanel {
                VStack(spacing: 10) {
                    WalletField(title: "Name", value: identity.holder)
                    WalletField(title: "Document", value: identity.number)
                    WalletField(title: "Birth date", value: identity.birthDate)
                    WalletField(title: "Expires", value: identity.expiry)
                    WalletField(title: "Demo express mode", value: identity.express ? "On" : "Off")
                }
            }
            WalletButton(title: "Present demo ID", icon: "person.text.rectangle") { sheet = .reader }
        }
    }

    private func flightDetails(_ flight: FlightDetails) -> some View {
        WalletPanel {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(flight.from) → \(flight.to)")
                    .font(.system(.largeTitle, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityLabel(flight.route)
                Text(flight.route).font(.footnote).foregroundStyle(Color.walletMuted)
                    .accessibilityHidden(true)
                Divider()
                WalletField(title: "Flight", value: "\(flight.flight) · \(flight.date)")
                WalletField(title: "Gate", value: flight.gate)
                WalletField(title: "Seat", value: flight.seat)
                WalletField(title: "Group", value: flight.group)
                WalletField(title: "Boards", value: flight.boards)
            }
        }
    }
}

private struct DemoCode: View {
    let item: WalletItem
    private static let context = CIContext()

    private var codeImage: CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(item.code.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        return Self.context.createCGImage(output, from: output.extent)
    }

    var body: some View {
        WalletPanel {
            VStack(spacing: 10) {
                if let code = codeImage {
                    Image(decorative: code, scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 148, height: 148)
                        .padding(16)
                        .background(.white, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                }
                Text("Demo QR code")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.walletMuted)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
