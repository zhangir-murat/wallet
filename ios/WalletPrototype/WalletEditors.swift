import SwiftUI

struct AddItemEditor: View {
    let store: WalletStore
    let onAdd: (WalletItem) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var kind = ItemKind.credit
    @State private var title = ""
    @State private var note = ""
    @State private var lastFour = ""
    @State private var color = WalletColor.graphite
    @State private var design: CardDesign?

    private let addable: [ItemKind] = [.credit, .debit, .cash, .carKey, .homeKey, .identity, .pass]
    private var selectedKind: ItemKind { design?.kind ?? kind }
    private var draft: WalletItem {
        .init(id: "preview", kind: selectedKind,
              title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? design?.title ?? selectedKind.title : title,
              note: note, color: color, sections: [], lastFour: lastFour.isEmpty ? nil : lastFour)
    }
    private var validDigits: Bool {
        lastFour.isEmpty || (lastFour.utf8.count == 4 && lastFour.utf8.allSatisfy { (48...57).contains($0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    WalletCardFace(item: draft, compact: true)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                Section("Item") {
                    Picker("Type", selection: $kind) {
                        ForEach(addable) { itemKind in Label(itemKind.title, systemImage: itemKind.icon).tag(itemKind) }
                    }
                    .onChange(of: kind) { _, _ in design = nil }
                    if kind.canPay {
                        NavigationLink {
                            CardDesignPicker(kind: kind) { option in
                                design = option
                                title = option.title
                                color = option.color
                            }
                        } label: {
                            LabeledContent("Sample design", value: design?.issuer ?? "Custom")
                        }
                    }
                    TextField("Name", text: $title)
                        .onChange(of: title) { _, value in if value.count > 70 { title = String(value.prefix(70)) } }
                    TextField("Details", text: $note)
                        .onChange(of: note) { _, value in if value.count > 100 { note = String(value.prefix(100)) } }
                    if selectedKind.canPay {
                        TextField("Last four demo digits (optional)", text: $lastFour)
                            .keyboardType(.numberPad)
                            .onChange(of: lastFour) { _, value in
                                let digits = String(decoding: value.utf8.filter { (48...57).contains($0) }.prefix(4), as: UTF8.self)
                                if digits != value { lastFour = digits }
                            }
                    }
                    ColorPickerRow(selection: $color)
                }
                Section {
                    Text("Use sample details. Added items are stored on this device.")
                        .font(.footnote).foregroundStyle(Color.walletMuted)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.walletPaper)
            .navigationTitle("Add wallet item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let item = WalletState.newItem(kind: selectedKind, title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                                                       note: note, lastFour: lastFour, color: color)
                        store.addItem(item)
                        onAdd(item)
                        dismiss()
                    }
                    .disabled(selectedKind.canPay && !validDigits)
                }
            }
        }
    }
}

struct ItemSettings: View {
    let store: WalletStore
    let itemID: String
    let onRemove: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirmRemoval = false

    var body: some View {
        NavigationStack {
            Form {
                if let item = store.item(itemID) {
                    Section("Item") {
                        if let masked = item.maskedNumber {
                            LabeledContent("Demo number", value: masked)
                        }
                        ColorPickerRow(selection: Binding(get: { item.color }, set: { color in
                            store.editItem(itemID) { $0.color = color }
                        }))
                        if item.kind.canPay {
                            if store.state.paymentCard == itemID {
                                Label("Default payment card", systemImage: "checkmark.circle")
                            } else {
                                Button("Set as default payment card") { store.setDefaultPayment(itemID) }
                            }
                        }
                        if let isExpress = item.key?.express ?? item.identity?.express {
                            Toggle("Demo express mode", isOn: Binding(get: { isExpress }, set: { enabled in
                                store.editItem(itemID) {
                                    $0.key?.express = enabled
                                    $0.identity?.express = enabled
                                }
                            }))
                        }
                    }
                    Section("Sections") {
                        ForEach(store.state.sections) { section in
                            Toggle(isOn: Binding(get: { item.sections.contains(section.id) }, set: { enabled in
                                store.editItem(itemID) {
                                    if enabled { $0.sections.insert(section.id) }
                                    else { $0.sections.remove(section.id) }
                                }
                            })) { Label(section.name, systemImage: section.icon) }
                        }
                    }
                    Section {
                        Button("Remove item", role: .destructive) { confirmRemoval = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.walletPaper)
            .navigationTitle("Item settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Remove this demo item?", isPresented: $confirmRemoval, titleVisibility: .visible) {
                Button("Remove item", role: .destructive) {
                    store.removeItem(itemID)
                    dismiss()
                    onRemove()
                }
            }
        }
    }
}

struct SectionEditor: View {
    let store: WalletStore
    @Environment(\.dismiss) private var dismiss
    @State private var deleteSection: WalletSection?

    var body: some View {
        NavigationStack {
            Form {
                Section("Startup") {
                    Picker("Open wallet to", selection: Binding(get: { store.launchSectionID }, set: { store.setHome($0) })) {
                        ForEach(store.visibleSections) { section in
                            Label(section.name, systemImage: section.icon).tag(section.id)
                        }
                    }
                }
                Section("Sections") {
                    ForEach(store.state.sections) { section in
                        HStack(spacing: 9) {
                            Toggle(isOn: Binding(get: { section.isVisible }, set: { store.setSectionVisibility(section.id, visible: $0) })) {
                                Label(section.name, systemImage: section.icon)
                            }
                            if section.isCustom {
                                Button(role: .destructive) {
                                    deleteSection = section
                                } label: {
                                    Label("Delete \(section.name)", systemImage: "trash")
                                }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                                .frame(minWidth: 44, minHeight: 44)
                            }
                        }
                    }
                    .onMove { from, to in
                        var sections = store.state.sections
                        sections.move(fromOffsets: from, toOffset: to)
                        store.reorderSections(sections)
                    }
                    NavigationLink("New section") { NewSectionEditor(store: store) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.walletPaper)
            .navigationTitle("Edit sections")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Delete this section?", isPresented: Binding(
                get: { deleteSection != nil },
                set: { if !$0 { deleteSection = nil } }
            ), titleVisibility: .visible, presenting: deleteSection) { section in
                Button("Delete \(section.name)", role: .destructive) { store.removeSection(section.id) }
            } message: { _ in
                Text("Its items will still be available in All.")
            }
        }
    }
}

private struct NewSectionEditor: View {
    let store: WalletStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var icon = "airplane"
    @State private var color = WalletColor.ocean

    private let symbols = [
        ("airplane", "Travel"), ("star", "Favorites"), ("creditcard", "Cards"),
        ("key", "Keys"), ("briefcase", "Work"), ("cross.case", "Health"),
        ("ticket", "Tickets"), ("house", "Home"), ("cup.and.saucer", "Coffee"),
        ("gift", "Gifts"), ("bag", "Shopping")
    ]

    private var sectionName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var uniqueName: Bool {
        !sectionName.isEmpty && !([WalletSection.all] + store.state.sections).contains {
            $0.name.caseInsensitiveCompare(sectionName) == .orderedSame
        }
    }

    var body: some View {
        Form {
            TextField("Section name", text: $name)
                .onChange(of: name) { _, value in if value.count > 24 { name = String(value.prefix(24)) } }
            Picker("Symbol", selection: $icon) {
                ForEach(symbols.map(\.0), id: \.self) { symbol in
                    Label(symbols.first { $0.0 == symbol }?.1 ?? symbol, systemImage: symbol).tag(symbol)
                }
            }
            ColorPickerRow(selection: $color)
        }
        .scrollContentBackground(.hidden)
        .background(Color.walletPaper)
        .navigationTitle("New section")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") {
                    store.addSection(name: sectionName, icon: icon, color: color)
                    dismiss()
                }
                .disabled(!uniqueName)
            }
        }
    }
}

struct ItemOrderEditor: View {
    let store: WalletStore
    let section: WalletSection
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.items(in: section.id)) { item in
                    Label(item.title, systemImage: item.kind.icon)
                }
                .onMove { offsets, to in
                    var items = store.items(in: section.id)
                    items.move(fromOffsets: offsets, toOffset: to)
                    store.reorderItems(items, in: section.id)
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background(Color.walletPaper)
            .navigationTitle("Reorder \(section.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

private struct ColorPickerRow: View {
    @Binding var selection: WalletColor

    var body: some View {
        Picker("Color", selection: $selection) {
            ForEach(WalletColor.allCases) { color in
                Label { Text(color.title) } icon: {
                    Image(systemName: "circle.fill").foregroundStyle(color.background)
                }
                .tag(color)
            }
        }
    }
}

private struct CardDesignPicker: View {
    let kind: ItemKind
    let select: (CardDesign) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var results: [CardDesign] {
        CardDesign.samples.filter {
            $0.kind == kind && (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.issuer.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        List(results) { design in
            Button {
                select(design)
                dismiss()
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(design.title).font(.subheadline.weight(.medium))
                    Text(design.issuer).font(.footnote).foregroundStyle(Color.walletMuted)
                }
                .frame(maxWidth: .infinity, minHeight: 39, alignment: .leading)
            }
        }
        .overlay {
            if results.isEmpty { ContentUnavailableView.search(text: search) }
        }
        .scrollContentBackground(.hidden)
        .background(Color.walletPaper)
        .searchable(text: $search, prompt: "Search by issuer or card")
        .navigationTitle("Sample card designs")
        .navigationBarTitleDisplayMode(.inline)
    }
}
