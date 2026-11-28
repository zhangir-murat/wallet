import Foundation

extension WalletState {
    static func demo() -> WalletState {
        let sections = [
            WalletSection(id: "favorites", name: "Favorites", icon: "star", color: .rust),
            WalletSection(id: "cards", name: "Cards", icon: "creditcard", color: .ocean),
            WalletSection(id: "keys", name: "Keys", icon: "key", color: .amber),
            WalletSection(id: "work", name: "Work", icon: "briefcase", color: .plum),
            WalletSection(id: "identity", name: "ID", icon: "person.text.rectangle", color: .pine),
            WalletSection(id: "health", name: "Health", icon: "cross.case", color: .clay),
            WalletSection(id: "passes", name: "Passes", icon: "ticket", color: .slate)
        ]

        func tx(_ label: String, _ time: String, _ cents: Int) -> Transaction {
            Transaction(label: label, time: time, cents: cents)
        }

        let items = [
            WalletItem(id: "id", kind: .identity, title: "Digital ID", note: "Alex Rivera",
                       color: .pine, sections: ["favorites", "identity"], identity: IDDetails()),
            WalletItem(id: "plat", kind: .credit, title: "American Express Platinum", note: "Payment due Dec 18",
                       color: .slate, sections: ["cards"], lastFour: "1007", balance: 218437,
                       transactions: [tx("Harbor Hotel", "Yesterday", -41260), tx("Blue Hour Coffee", "Yesterday", -625), tx("Skyline Air", "Mon", -38900)]),
            WalletItem(id: "sky", kind: .credit, title: "Delta SkyMiles Platinum", note: "48,210 demo miles",
                       color: .clay, sections: ["cards"], lastFour: "3005", balance: 74012,
                       transactions: [tx("Skyline Air", "Nov 22", -61240), tx("Terminal Books", "Nov 22", -1899)]),
            WalletItem(id: "nova", kind: .carKey, title: "Nova GT", note: "Vehicle key",
                       color: .graphite, sections: ["favorites", "keys"], key: KeyDetails(battery: 78, range: 241)),
            WalletItem(id: "terra", kind: .carKey, title: "Terra X2", note: "Vehicle key",
                       color: .rust, sections: ["keys"], key: KeyDetails(battery: 64, range: 198)),
            WalletItem(id: "home", kind: .homeKey, title: "Front Door", note: "Home key",
                       color: .amber, sections: ["favorites", "keys"], key: KeyDetails(activity: [
                           KeyEvent(label: "Locked by Alex", time: "8:02 AM"),
                           KeyEvent(label: "Unlocked by Alex", time: "7:15 AM"),
                           KeyEvent(label: "Locked automatically", time: "Yesterday")
                       ])),
            WalletItem(id: "harbor", kind: .credit, title: "Sapphire Reserve for Business", note: "Statement closes Dec 5",
                       color: .graphite, sections: ["work", "cards"], lastFour: "3312", balance: 540288,
                       transactions: [tx("Cloud Hosting Co.", "Today", -24900), tx("Office Depot Plus", "Thu", -8640), tx("Payment received", "Nov 20", 150000)]),
            WalletItem(id: "lumen", kind: .credit, title: "Chase Sapphire Preferred", note: "Payment due Dec 22",
                       color: .ocean, sections: ["cards"], lastFour: "8841", balance: 31844,
                       transactions: [tx("Sushi Den", "Fri", -6420), tx("Cityline Transit", "Fri", -290)]),
            WalletItem(id: "halo", kind: .credit, title: "Everyday Card", note: "Payment due Dec 30",
                       color: .clay, sections: ["favorites", "cards"], lastFour: "4821", balance: 64218,
                       transactions: [tx("Northside Market", "Today", -5412), tx("Blue Hour Coffee", "Today", -475), tx("Pine & Co.", "Yesterday", -12800), tx("Gas & Go", "Tue", -4130)]),
            WalletItem(id: "ever", kind: .health, title: "Evergreen HSA", note: "2026 demo contributions",
                       color: .pine, sections: ["health"], lastFour: "8812", balance: 624055,
                       transactions: [tx("Riverside Pharmacy", "Nov 18", -2340), tx("Payroll contribution", "Nov 15", 18333)]),
            WalletItem(id: "iris", kind: .credit, title: "AAdvantage Executive", note: "Payment due Dec 12",
                       color: .plum, sections: ["work"], lastFour: "5520", balance: 121000,
                       transactions: [tx("Coworking Loft", "Nov 1", -45000)]),
            WalletItem(id: "quill1", kind: .debit, title: "Chase Private Client Debit", note: "Business debit",
                       color: .ocean, sections: ["work"], lastFour: "6604", balance: 1842010,
                       transactions: [tx("Payroll run", "Nov 27", -920000), tx("Client payment", "Nov 25", 1250000)]),
            WalletItem(id: "quill2", kind: .credit, title: "Amex Business Platinum", note: "Autopay on Dec 10",
                       color: .slate, sections: ["work"], lastFour: "2290", balance: 93075,
                       transactions: [tx("Design Tools Inc.", "Nov 24", -5400)]),
            WalletItem(id: "cash", kind: .cash, title: "Wallet Cash", note: "Demo balance",
                       color: .pine, sections: ["cards"], lastFour: "0193", balance: 28640,
                       transactions: [tx("From Maya", "Yesterday", 4000), tx("To Jordan", "Sun", -1850)]),
            WalletItem(id: "board", kind: .boarding, title: "Boarding Pass", note: "SFO → JFK",
                       color: .ocean, sections: ["passes"], flight: FlightDetails()),
            WalletItem(id: "gym", kind: .membership, title: "Gym Membership", note: "Member 0042-7719",
                       color: .plum, sections: ["passes"], checkIns: 12),
            WalletItem(id: "coffee", kind: .rewards, title: "Coffee Rewards", note: "Blue Hour Coffee",
                       color: .rust, sections: ["passes"], stamps: 7)
        ]
        return WalletState(items: items, sections: sections, paymentCard: "halo")
    }

    static func newItem(kind: ItemKind, title: String, note: String, lastFour: String, color: WalletColor) -> WalletItem {
        var item = WalletItem(id: UUID().uuidString, kind: kind, title: title, note: note,
                              color: color, sections: [kind.sectionID])
        if kind.canPay {
            item.lastFour = lastFour.isEmpty ? "0000" : lastFour
            if kind == .debit { item.balance = 250_000 }
        }

        switch kind {
        case .carKey: item.key = KeyDetails(battery: 90, range: 280)
        case .homeKey: item.key = KeyDetails()
        case .identity: item.identity = IDDetails(number: "DEMO ••• 042", expiry: "Aug 2028", express: false)
        default: break
        }
        return item
    }
}
