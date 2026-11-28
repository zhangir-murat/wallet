import SwiftUI

@main
struct WalletPrototypeApp: App {
    @State private var store = WalletStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WalletHome(store: store)
                .tint(.walletAction)
                .preferredColorScheme(store.state.appearance.colorScheme)
                .task(id: store.nextRequestDue) {
                    guard let due = store.nextRequestDue else { return }
                    let remaining = max(0, due.timeIntervalSinceNow)
                    do {
                        try await Task.sleep(for: .seconds(remaining))
                        store.settleCashRequests(now: max(due, .now))
                    } catch {
                        return
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.settleCashRequests() }
                }
        }
    }
}

private extension WalletAppearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
