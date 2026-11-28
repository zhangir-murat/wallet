import SwiftUI

struct WalletHome: View {
    private enum Sheet: String, Identifiable {
        case add, sections, reorder, payment
        var id: Self { self }
    }

    let store: WalletStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var headerIcon = 44.0
    @State private var selection: String?
    @State private var sheet: Sheet?
    @State private var confirmReset = false

    private var currentSection: WalletSection {
        store.visibleSections.first { $0.id == (selection ?? store.state.home) } ?? .all
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    masthead
                        .padding(.horizontal, 20)
                    sectionBar
                    inventory
                        .padding(.horizontal, 20)
                }
                .frame(maxWidth: 610)
                .padding(.top, 12)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity)
            }
            .background(Color.walletPaper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { id in
                WalletItemDetail(store: store, itemID: id)
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .add:
                    AddItemEditor(store: store) { item in
                        selection = store.visibleSections.contains { $0.id == item.kind.sectionID }
                            ? item.kind.sectionID : "all"
                    }
                case .sections:
                    SectionEditor(store: store)
                case .reorder:
                    ItemOrderEditor(store: store, section: currentSection)
                case .payment:
                    if let id = store.state.paymentCard {
                        ReaderSheet(store: store, initialItemID: id)
                    }
                }
            }
            .confirmationDialog("Restore the original demo wallet?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset demo data", role: .destructive) {
                    store.reset()
                    selection = nil
                }
            } message: {
                Text("This removes your local changes, including added items, sections, and demo transactions.")
            }
        }
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                WalletMark()
                Text("OrangeTower Analytics")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    Button("Edit sections", systemImage: "square.grid.2x2") { sheet = .sections }
                    Button("Reorder items", systemImage: "arrow.up.arrow.down") { sheet = .reorder }
                        .disabled(store.items(in: currentSection.id).count < 2)
                    Menu {
                        ForEach(WalletAppearance.allCases) { appearance in
                            Button {
                                store.setAppearance(appearance)
                            } label: {
                                if store.state.appearance == appearance {
                                    Label(appearance.rawValue.capitalized, systemImage: "checkmark")
                                } else {
                                    Text(appearance.rawValue.capitalized)
                                }
                            }
                        }
                    } label: {
                        Label("Appearance", systemImage: "circle.lefthalf.filled")
                    }
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label("Reset demo data", systemImage: "arrow.counterclockwise")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.headline)
                        .frame(width: headerIcon, height: headerIcon)
                        .background(Color.walletPanel, in: RoundedRectangle(cornerRadius: 9))
                        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Color.walletLine) }
                }
                .accessibilityLabel("Wallet settings")
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Wallet")
                    .font(.system(.largeTitle, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button { sheet = .add } label: {
                    Label("Add", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(Color.walletPanel, in: RoundedRectangle(cornerRadius: 9))
                        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Color.walletLine) }
                }
                .accessibilityLabel("Add wallet item")
            }
            WalletButton(title: "Simulate tap to pay", icon: "wave.3.right") { sheet = .payment }
                .disabled(store.state.paymentCard == nil)
            Text("Demo only · Sample cards, balances, and passes")
                .font(.footnote)
                .foregroundStyle(Color.walletMuted)
        }
    }

    private var sectionBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(store.visibleSections) { section in
                        sectionButton(section)
                            .id(section.id)
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(currentSection.id, anchor: .center) }
            .onChange(of: currentSection.id) { _, id in
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func sectionButton(_ section: WalletSection) -> some View {
        let isSelected = section.id == currentSection.id
        return Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { selection = section.id }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: section.icon)
                if isSelected { Text(section.name).fixedSize() }
            }
            .font(.subheadline.weight(.semibold))
            .frame(minWidth: 44, minHeight: 44)
            .padding(.horizontal, isSelected ? 12 : 0)
            .foregroundStyle(isSelected ? section.color.foreground : Color.walletInk)
            .background(isSelected ? section.color.background : Color.walletPanel, in: Capsule())
            .overlay { Capsule().strokeBorder(isSelected ? Color.clear : Color.walletLine) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var inventory: some View {
        let items = store.items(in: currentSection.id)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(currentSection.name)
                    .font(.system(.title2, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.walletInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(items.count == 1 ? "1 item" : "\(items.count) items")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.walletMuted)
            }
            if items.isEmpty {
                WalletPanel {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("This section is empty").font(.headline)
                        Text("Assign items from their settings or choose another section.")
                            .font(.subheadline).foregroundStyle(Color.walletMuted)
                    }
                }
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(items) { item in
                        NavigationLink(value: item.id) {
                            WalletCardFace(item: item, compact: true, defaultPayment: item.id == store.state.paymentCard)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
