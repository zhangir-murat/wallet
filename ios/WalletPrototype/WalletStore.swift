import Foundation
import Observation

enum ItemKind: String, CaseIterable, Codable, Identifiable {
    case credit, debit, cash, health, carKey, homeKey, identity, boarding, membership, rewards, pass

    var id: Self { self }

    var title: String {
        switch self {
        case .credit: "Credit card"
        case .debit: "Debit card"
        case .cash: "Cash balance"
        case .health: "Health savings"
        case .carKey: "Car key"
        case .homeKey: "Home key"
        case .identity: "Digital ID"
        case .boarding: "Boarding pass"
        case .membership: "Membership"
        case .rewards: "Rewards"
        case .pass: "Pass or ticket"
        }
    }

    var icon: String {
        switch self {
        case .credit, .debit: "creditcard"
        case .cash: "banknote"
        case .health: "cross.case"
        case .carKey: "car.side"
        case .homeKey: "key"
        case .identity: "person.text.rectangle"
        case .boarding: "airplane"
        case .membership: "figure.strengthtraining.traditional"
        case .rewards: "cup.and.saucer"
        case .pass: "ticket"
        }
    }

    var sectionID: String {
        switch self {
        case .credit, .debit, .cash: "cards"
        case .health: "health"
        case .carKey, .homeKey: "keys"
        case .identity: "identity"
        case .boarding, .membership, .rewards, .pass: "passes"
        }
    }

    var canPay: Bool { [.credit, .debit, .cash, .health].contains(self) }
}

enum WalletColor: String, CaseIterable, Codable, Identifiable {
    case graphite, rust, ocean, pine, plum, amber, slate, clay
    var id: Self { self }
    var title: String { rawValue.capitalized }
}

struct WalletSection: Codable, Identifiable {
    let id: String
    var name: String
    var icon: String
    var color: WalletColor
    var isVisible = true
    var isCustom = false

    static let all = WalletSection(id: "all", name: "All", icon: "square.grid.2x2", color: .graphite)
}

struct Transaction: Codable, Identifiable {
    var id = UUID()
    var label: String
    var time: String
    var cents: Int
    var settlesAt: Date? = nil
    var sender: String? = nil
}

struct KeyDetails: Codable {
    var isLocked = true
    var express = true
    var battery: Int? = nil
    var range: Int? = nil
    var climate = false
    var lights = false
    var trunkOpen = false
    var activity: [KeyEvent] = []
}

struct KeyEvent: Codable, Identifiable {
    var id = UUID()
    let label: String
    let time: String
}

struct IDDetails: Codable {
    var holder = "Alex Rivera"
    var number = "A12 ••• 789"
    var birthDate = "Apr 14, 1994"
    var expiry = "Jun 2034"
    var express = true
}

struct FlightDetails: Codable {
    var from = "SFO"
    var to = "JFK"
    var route = "San Francisco to New York"
    var flight = "SL 482"
    var gate = "B12"
    var seat = "14A"
    var group = "3"
    var boards = "7:35 AM"
    var date = "Thu, Dec 3"
}

struct WalletItem: Codable, Identifiable {
    var id: String
    var kind: ItemKind
    var title: String
    var note: String
    var color: WalletColor
    var sections: Set<String>
    var lastFour: String? = nil
    var balance = 0
    var transactions: [Transaction] = []
    var key: KeyDetails? = nil
    var identity: IDDetails? = nil
    var flight: FlightDetails? = nil
    var checkIns = 0
    var stamps = 0
    var rewards = 0

    var code: String { "DEMO:ORANGETOWER:\(kind.rawValue.uppercased()):\(id)" }
    var maskedNumber: String? { lastFour.map { "•••• \($0)" } }
}

struct WalletState: Codable {
    var items: [WalletItem]
    var sections: [WalletSection]
    var home = WalletState.defaultHome
    /// Set once saved wallets have been moved to open on Favorites (older builds could leave them on All).
    var startsOnFavorites: Bool? = true
    var paymentCard: String?
    var appearance: WalletAppearance = .system
}

extension WalletState {
    static let defaultHome = "favorites"
}

enum WalletAppearance: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: Self { self }
}

enum CashAction: String, CaseIterable, Identifiable {
    case send, request, add
    var id: Self { self }
    var title: String {
        switch self {
        case .send: "Send"
        case .request: "Request"
        case .add: "Add money"
        }
    }

    var icon: String {
        switch self {
        case .send: "arrow.up.right"
        case .request: "arrow.down.left"
        case .add: "plus"
        }
    }
}

enum KeyAction: String, Identifiable {
    case lock, trunk, climate, lights
    var id: Self { self }

    func title(for key: KeyDetails) -> String {
        switch self {
        case .lock: key.isLocked ? "Unlock" : "Lock"
        case .trunk: key.trunkOpen ? "Close trunk" : "Open trunk"
        case .climate: key.climate ? "Climate off" : "Climate on"
        case .lights: key.lights ? "Lights off" : "Lights on"
        }
    }

    func icon(for key: KeyDetails) -> String {
        switch self {
        case .lock: key.isLocked ? "lock.open" : "lock"
        case .trunk: "car.rear"
        case .climate: "fan"
        case .lights: "headlight.high.beam"
        }
    }
}

struct Merchant: Identifiable {
    let id: String
    let cents: Int

    static let samples = [
        Merchant(id: "Blue Hour Coffee", cents: 475),
        Merchant(id: "Northside Market", cents: 2318),
        Merchant(id: "Cityline Transit", cents: 290),
        Merchant(id: "Lumen Books", cents: 1640),
        Merchant(id: "Pine & Co.", cents: 3800),
        Merchant(id: "Sushi Den", cents: 2760)
    ]
}

extension Int {
    var dollars: String {
        (Decimal(self) / 100).formatted(.currency(code: "USD").locale(Locale(identifier: "en_US")))
    }

    static func cashCents(from input: String, separator: String) -> Int? {
        let pieces = input.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: separator)
        guard pieces.count <= 2, pieces.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              pieces[0].count <= 6, (pieces.last?.count ?? 0) <= (pieces.count == 2 ? 2 : 6) else { return nil }
        let whole = Int(pieces[0]) ?? 0
        let fraction = pieces.count == 2 ? pieces[1].padding(toLength: 2, withPad: "0", startingAt: 0) : "0"
        let cents = whole * 100 + (Int(fraction) ?? 0)
        return cents > 0 ? cents : nil
    }
}

@Observable
final class WalletStore {
    private static let storageKey = "orangetower.wallet.prototype.v1"
    private let defaults: UserDefaults
    private(set) var state: WalletState

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        state = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(WalletState.self, from: $0) } ?? .demo()
        if state.startsOnFavorites != true {
            // One-time move for wallets saved by earlier builds, which could fall back to All for good.
            update {
                $0.home = WalletState.defaultHome
                $0.startsOnFavorites = true
            }
        }
        settleCashRequests()
    }

    /// The section shown when the app opens: the chosen one if it's visible, otherwise Favorites, otherwise All.
    var launchSectionID: String {
        let visible = Set(visibleSections.map(\.id))
        for id in [state.home, WalletState.defaultHome] where visible.contains(id) { return id }
        return WalletSection.all.id
    }

    var visibleSections: [WalletSection] { [.all] + state.sections.filter(\.isVisible) }
    var paymentItems: [WalletItem] { state.items.filter { $0.kind.canPay } }
    var nextRequestDue: Date? {
        state.items.flatMap(\.transactions).compactMap(\.settlesAt).min()
    }

    func item(_ id: String) -> WalletItem? { state.items.first { $0.id == id } }

    func items(in section: String) -> [WalletItem] {
        section == "all" ? state.items : state.items.filter { $0.sections.contains(section) }
    }

    func reset() {
        update { $0 = .demo() }
    }

    func setAppearance(_ appearance: WalletAppearance) {
        update { $0.appearance = appearance }
    }

    func setHome(_ id: String) {
        guard visibleSections.contains(where: { $0.id == id }) else { return }
        update { $0.home = id }
    }

    func setSectionVisibility(_ id: String, visible: Bool) {
        guard let index = state.sections.firstIndex(where: { $0.id == id }) else { return }
        update {
            $0.sections[index].isVisible = visible
        }
    }

    func addSection(name: String, icon: String, color: WalletColor) {
        update { $0.sections.append(WalletSection(id: UUID().uuidString, name: name, icon: icon, color: color, isCustom: true)) }
    }

    func removeSection(_ id: String) {
        guard state.sections.contains(where: { $0.id == id && $0.isCustom }) else { return }
        update {
            $0.sections.removeAll { $0.id == id }
            for index in $0.items.indices { $0.items[index].sections.remove(id) }
            if $0.home == id { $0.home = WalletState.defaultHome }
        }
    }

    func reorderSections(_ sections: [WalletSection]) {
        update { $0.sections = sections }
    }

    func reorderItems(_ ordered: [WalletItem], in section: String) {
        var items = ordered.makeIterator()
        update {
            for index in $0.items.indices where section == "all" || $0.items[index].sections.contains(section) {
                if let item = items.next() { $0.items[index] = item }
            }
        }
    }

    func addItem(_ item: WalletItem) {
        update {
            $0.items.insert(item, at: 0)
            if $0.paymentCard == nil && item.kind.canPay { $0.paymentCard = item.id }
        }
    }

    func removeItem(_ id: String) {
        update {
            $0.items.removeAll { $0.id == id }
            if $0.paymentCard == id { $0.paymentCard = $0.items.first { $0.kind.canPay }?.id }
        }
    }

    func setDefaultPayment(_ id: String) {
        guard item(id)?.kind.canPay == true else { return }
        update { $0.paymentCard = id }
    }

    func editItem(_ id: String, _ change: (inout WalletItem) -> Void) {
        guard let index = state.items.firstIndex(where: { $0.id == id }) else { return }
        update { change(&$0.items[index]) }
    }

    func pay(with id: String, at merchant: Merchant) -> Bool {
        guard let item = item(id), item.kind.canPay,
              item.kind == .credit || item.balance >= merchant.cents else { return false }
        editItem(id) {
            $0.balance += $0.kind == .credit ? merchant.cents : -merchant.cents
            $0.transactions.insert(Transaction(label: merchant.id, time: "Just now", cents: -merchant.cents), at: 0)
        }
        return true
    }

    func transfer(_ action: CashAction, for id: String, cents: Int, person: String, now: Date = .now) -> Bool {
        guard let item = item(id), item.kind == .cash, cents > 0,
              action != .send || item.balance >= cents else { return false }
        editItem(id) {
            let transaction: Transaction
            switch action {
            case .send:
                $0.balance -= cents
                transaction = Transaction(label: "To \(person)", time: "Just now", cents: -cents)
            case .request:
                transaction = Transaction(label: "Request to \(person)", time: "Just now", cents: cents,
                                          settlesAt: now.addingTimeInterval(4), sender: person)
            case .add:
                $0.balance += cents
                transaction = Transaction(label: "From demo bank", time: "Just now", cents: cents)
            }
            $0.transactions.insert(transaction, at: 0)
        }
        return true
    }

    func settleCashRequests(now: Date = .now) {
        guard let next = nextRequestDue, next <= now else { return }
        update { state in
            for index in state.items.indices where state.items[index].kind == .cash {
                var item = state.items[index]
                for entry in item.transactions.indices {
                    guard let due = item.transactions[entry].settlesAt, due <= now else { continue }
                    item.balance += item.transactions[entry].cents
                    item.transactions[entry].label = "From \(item.transactions[entry].sender ?? "demo contact")"
                    item.transactions[entry].settlesAt = nil
                    item.transactions[entry].sender = nil
                }
                state.items[index] = item
            }
        }
    }

    func useKey(_ action: KeyAction, id: String) {
        editItem(id) { item in
            guard var key = item.key else { return }
            switch action {
            case .lock:
                key.isLocked.toggle()
                if item.kind == .homeKey {
                    key.activity.insert(KeyEvent(label: key.isLocked ? "Locked by Alex" : "Unlocked by Alex",
                                                 time: Date.now.formatted(date: .omitted, time: .shortened)), at: 0)
                }
            case .trunk: key.trunkOpen.toggle()
            case .climate: key.climate.toggle()
            case .lights: key.lights.toggle()
            }
            item.key = key
        }
    }

    private func update(_ change: (inout WalletState) -> Void) {
        change(&state)
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
