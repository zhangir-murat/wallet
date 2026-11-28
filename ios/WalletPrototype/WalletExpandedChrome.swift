import SwiftUI

/// Controls and details shown with an expanded card. The card itself stays in the stack;
/// this layer only adds the toolbar above it and the details container below it.
struct WalletExpandedChrome: View {
    let store: WalletStore
    let coordinator: WalletTransitionCoordinator
    let metrics: WalletScreenMetrics
    let reduceMotion: Bool
    @State private var settingsRequested = false

    var body: some View {
        if let id = coordinator.selectedID, let item = store.item(id), let snapshot = coordinator.snapshot {
            ZStack(alignment: .top) {
                detailsContainer(item, cardHeight: snapshot.frame.height)
                toolbar(item)
            }
            .environment(\.colorScheme, .dark)
        }
    }

    // MARK: Toolbar

    private func toolbar(_ item: WalletItem) -> some View {
        HStack(spacing: 10) {
            circleButton("xmark", label: "Close \(item.title)") {
                coordinator.close(reduceMotion: reduceMotion)
            }
            Spacer()
            if coordinator.pathway == .pass {
                ShareLink(item: item.code, subject: Text(item.title)) {
                    circleSymbol("square.and.arrow.up")
                }
                .accessibilityLabel("Share \(item.title)")
            }
            circleButton("ellipsis", label: "\(item.title) settings") { settingsRequested = true }
        }
        .padding(.horizontal, WalletLayout.horizontalInset)
        .padding(.top, WalletLayout.toolbarTopPadding)
        .frame(maxWidth: .infinity, alignment: .top)
        .opacity(coordinator.chrome)
        .offset(y: (1 - coordinator.chrome) * WalletMotion.toolbarOffset)
        .allowsHitTesting(coordinator.chrome > 0.5 && !coordinator.isCollapsing)
    }

    private func circleButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { circleSymbol(symbol) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }

    private func circleSymbol(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: WalletLayout.toolbarButtonSize, height: WalletLayout.toolbarButtonSize)
            .background(Color.white.opacity(0.16), in: Circle())
            .contentShape(Circle().inset(by: -6))
    }

    // MARK: Details

    private func detailsContainer(_ item: WalletItem, cardHeight: CGFloat) -> some View {
        let top = metrics.expandedCardTop + cardHeight + WalletLayout.transactionTopSpacing
        let d = coordinator.details
        let dragFade = max(0, 1 - max(0, coordinator.dragOffset) / 160)
        return ScrollView {
            WalletItemDetail(store: store, itemID: item.id, embedded: true,
                             settingsRequest: $settingsRequested) {
                coordinator.resetImmediately()
            }
            .padding(.horizontal, WalletLayout.horizontalInset)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .clipShape(RoundedRectangle(cornerRadius: WalletLayout.transactionCornerRadius))
        .padding(.top, top)
        // One cohesive container: fade, rise and sharpen together, never row by row.
        .opacity(d * dragFade)
        .offset(y: (1 - d) * WalletMotion.transactionOffset + coordinator.dragOffset)
        .blur(radius: (1 - d) * WalletMotion.transactionBlur)
        .allowsHitTesting(d > 0.5 && !coordinator.isCollapsing)
    }
}
