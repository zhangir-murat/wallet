import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

enum WalletSpace {
    static let name = "wallet"
}

/// Screen measurements the stack needs to place cards in screen space.
struct WalletScreenMetrics: Equatable {
    var size: CGSize = .zero
    var safeArea = EdgeInsets()

    var cardWidth: CGFloat { WalletLayout.cardWidth(for: size.width) }
    /// Bottom of the visible screen, below the home indicator, in the wallet coordinate space.
    var viewportBottom: CGFloat { size.height + safeArea.bottom }
    /// Where the top of an expanded card sits: toolbar bottom + 10 pt.
    var expandedCardTop: CGFloat { WalletLayout.toolbarBottom + WalletLayout.selectedCardTopGap }
}

/// Latest scroll offset, read only when a card is selected. Not observed, so scrolling never re-renders the stack.
final class ScrollOffsetBox {
    var value: CGFloat = 0
}

/// Natural (collapsed) position and full height of every card in a section.
struct StackGeometry {
    private(set) var top: [WalletCardID: CGFloat] = [:]
    private(set) var height: [WalletCardID: CGFloat] = [:]
    private(set) var totalHeight: CGFloat = 0

    init(items: [WalletItem], cardWidth: CGFloat, overlap: CGFloat) {
        var y: CGFloat = 0
        var previous: TransitionPathway?
        for (index, item) in items.enumerated() {
            let pathway = TransitionPathway(kind: item.kind)
            if let previous, previous != pathway { y += WalletLayout.groupSpacing }
            top[item.id] = y
            let h = pathway == .pass
                ? WalletLayout.passHeight(for: item.kind, cardWidth: cardWidth)
                : WalletLayout.paymentCardHeight(for: cardWidth)
            height[item.id] = h
            if index == items.count - 1 {
                totalHeight = y + h          // the last card shows in full
            } else {
                y += overlap                 // later cards cover the rest of this one
            }
            previous = pathway
        }
    }
}

struct WalletCardStack: View {
    let items: [WalletItem]
    let store: WalletStore
    let coordinator: WalletTransitionCoordinator
    let metrics: WalletScreenMetrics
    let scrollOffset: ScrollOffsetBox
    let reduceMotion: Bool

    @State private var origin: CGFloat = 0
    @State private var dragInProgress = false

    var body: some View {
        let width = metrics.cardWidth
        let geometry = StackGeometry(items: items, cardWidth: width, overlap: coordinator.tuning.cardOverlap)
        let ranks = exitRanks()
        ZStack(alignment: .top) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                card(item, index: index, geometry: geometry, width: width, rank: ranks[item.id] ?? 0)
            }
        }
        .frame(width: width, height: geometry.totalHeight, alignment: .top)
        .frame(maxWidth: .infinity)
        .onChange(of: coordinator.scriptedSelection) { _, id in
            guard let id, let index = items.firstIndex(where: { $0.id == id }) else { return }
            coordinator.scriptedSelection = nil
            let item = items[index]
            select(item, index: index, natural: geometry.top[id] ?? 0, height: geometry.height[id] ?? 0)
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .named(WalletSpace.name)).minY
        } action: { newValue in
            // The stack never moves while a card is engaged (scrolling is disabled), so the origin
            // captured at selection stays valid; ignore layout jitter during the transition.
            if !coordinator.isEngaged { origin = newValue }
        }
    }

    /// Order in which non-selected cards restore when closing: nearest to the selected card first.
    private func exitRanks() -> [WalletCardID: Int] {
        guard let selected = coordinator.selectedID, let s = items.firstIndex(where: { $0.id == selected }) else { return [:] }
        var result: [WalletCardID: Int] = [:]
        for (index, item) in items.enumerated() where item.id != selected { result[item.id] = abs(index - s) - 1 }
        return result
    }

    @ViewBuilder
    private func card(_ item: WalletItem, index: Int, geometry: StackGeometry, width: CGFloat, rank: Int) -> some View {
        let natural = geometry.top[item.id] ?? 0
        let height = geometry.height[item.id] ?? 0
        let isSelected = coordinator.selectedID == item.id
        let engaged = coordinator.isEngaged
        let p = coordinator.progress
        let background = engaged && !isSelected ? min(1, max(0, p)) : 0
        let pathway = coordinator.pathway

        let y: CGFloat = {
            if isSelected {
                // Travel from the real stack position to just under the toolbar, in stack space.
                let target = metrics.expandedCardTop - origin
                return natural + (target - natural) * p + coordinator.dragOffset
            }
            guard engaged else { return natural }
            // Exit distance is computed per card so every card clears the bottom edge completely.
            let onScreenTop = origin + natural
            let exit = max(0, metrics.viewportBottom - onScreenTop) + WalletLayout.exitMargin + CGFloat(rank) * 6
            return natural + exit * p
        }()

        Button {
            guard !dragInProgress else { return }
            select(item, index: index, natural: natural, height: height)
        } label: {
            WalletStackCardFace(item: item, width: width, height: height,
                                defaultPayment: item.id == store.state.paymentCard)
        }
        .buttonStyle(CardPressStyle(animation: coordinator.tuning.pressAnimation))
        .scaleEffect(isSelected ? coordinator.dragScale : 1, anchor: .top)
        // Background cards dim, blur and fade as one progress value; the selected card stays sharp.
        .overlay {
            RoundedRectangle(cornerRadius: WalletLayout.cardCornerRadius)
                .fill(Color.black.opacity(coordinator.tuning.backgroundDim * background))
                .allowsHitTesting(false)
        }
        .blur(radius: coordinator.tuning.backgroundBlur(for: pathway) * background)
        .opacity((1 - background) * (coordinator.reduceMotionHidden && !isSelected ? 0 : 1))
        .opacity(coordinator.reduceMotionHidden && isSelected ? 0 : 1)
        .offset(y: y)
        // Stack order never changes: the selected card passes over the cards above it, and the cards
        // below it slide away to reveal it, so z-order never has to be handed back.
        .zIndex(Double(index))
        .allowsHitTesting(!engaged || isSelected)
        .simultaneousGesture(dismissDrag, including: isSelected && coordinator.isEngaged ? .all : .subviews)
        .transaction { transaction in
            // Restore cards one after another (15 ms apart) when closing; the selected card leads.
            guard coordinator.isCollapsing, !isSelected, let animation = transaction.animation else { return }
            transaction.animation = animation.delay(coordinator.tuning.restoreStagger * Double(rank))
        }
        .accessibilityLabel(isSelected && coordinator.isEngaged ? "\(item.title), close" : item.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(WalletSpace.name))
            .onChanged { value in
                dragInProgress = true
                coordinator.dragChanged(value.translation.height)
            }
            .onEnded { value in
                coordinator.dragEnded(translation: value.translation.height,
                                      velocity: value.velocity.height,
                                      reduceMotion: reduceMotion)
                // The finger lifts inside the moving card, which would also fire its tap; skip that one tap.
                Task { @MainActor in dragInProgress = false }
            }
    }

    private func select(_ item: WalletItem, index: Int, natural: CGFloat, height: CGFloat) {
        let snapshot = CardSelectionSnapshot(
            cardID: item.id,
            pathway: TransitionPathway(kind: item.kind),
            frame: CGRect(x: WalletLayout.horizontalInset, y: origin + natural, width: metrics.cardWidth, height: height),
            stackIndex: index,
            scrollOffset: scrollOffset.value,
            safeArea: metrics.safeArea)
        coordinator.select(snapshot, reduceMotion: reduceMotion)
    }
}

/// Press feedback: a 0.985 scale in 70 ms, with no darkening.
private struct CardPressStyle: ButtonStyle {
    let animation: Animation

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? WalletMotion.pressScale : 1)
            .animation(animation, value: configuration.isPressed)
    }
}

/// Full-size card artwork. Payment-style cards keep the 1.586 ratio; passes use their natural height.
/// The same view is used collapsed and expanded, so nothing is re-laid-out or stretched in flight.
struct WalletStackCardFace: View {
    let item: WalletItem
    let width: CGFloat
    let height: CGFloat
    var defaultPayment = false

    var body: some View {
        Group {
            if TransitionPathway(kind: item.kind) == .pass {
                WalletPassFace(item: item)
            } else {
                WalletCardFace(item: item, defaultPayment: defaultPayment, cornerRadius: WalletLayout.cardCornerRadius)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: WalletLayout.cardCornerRadius))
        .contentShape(RoundedRectangle(cornerRadius: WalletLayout.cardCornerRadius))
    }
}

/// A pass drawn at its full height: header strip (visible while stacked), primary fields, and a code.
struct WalletPassFace: View {
    let item: WalletItem

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .frame(height: 48)
            Divider().overlay(item.color.foreground.opacity(0.18))
            VStack(alignment: .leading, spacing: 18) {
                primary
                Spacer(minLength: 0)
                code
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .foregroundStyle(item.color.foreground)
        .background(item.color.background)
        .accessibilityElement(children: .combine)
    }

    private var header: some View {
        HStack {
            Text(item.title)
                .font(.system(.headline, design: .serif, weight: .semibold))
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(headerTag)
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .textCase(.uppercase)
                .lineLimit(1)
        }
        .padding(.horizontal, 18)
    }

    private var headerTag: String {
        switch item.kind {
        case .boarding: "Seat \(item.flight?.seat ?? "—")"
        case .membership: "Member"
        case .rewards: "Loyalty"
        default: item.kind.title
        }
    }

    @ViewBuilder
    private var primary: some View {
        switch item.kind {
        case .boarding:
            let flight = item.flight ?? FlightDetails()
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    field(flight.route.components(separatedBy: " to ").first ?? "", flight.from, large: true)
                    Spacer()
                    Image(systemName: "airplane").font(.title3).accessibilityHidden(true)
                    Spacer()
                    field(flight.route.components(separatedBy: " to ").last ?? "", flight.to, large: true, trailing: true)
                }
                HStack {
                    field("Flight", flight.flight)
                    Spacer(); field("Gate", flight.gate)
                    Spacer(); field("Group", flight.group)
                    Spacer(); field("Boards", flight.boards, trailing: true)
                }
            }
        case .membership:
            HStack {
                field("Member", item.identity?.holder ?? "Alex Rivera", large: false)
                Spacer()
                field("Check-ins", "\(item.checkIns)", trailing: true)
            }
        case .rewards:
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 8), count: 5), alignment: .leading, spacing: 8) {
                    ForEach(0..<10, id: \.self) { index in
                        Circle()
                            .strokeBorder(item.color.foreground.opacity(0.85), lineWidth: 2)
                            .background(Circle().fill(index < item.stamps ? item.color.foreground.opacity(0.92) : .clear))
                            .frame(width: 30, height: 30)
                    }
                }
                .accessibilityLabel("\(item.stamps) of 10 stamps")
                field("Free drinks", "\(item.rewards)")
            }
        default:
            field(item.kind.title, item.note)
        }
    }

    private func field(_ label: String, _ value: String, large: Bool = false, trailing: Bool = false) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
            Text(label)
                .font(.system(.caption2, design: .monospaced, weight: .semibold))
                .textCase(.uppercase)
                .opacity(0.75)
            Text(value)
                .font(large ? .system(size: 34, weight: .semibold, design: .serif) : .subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
    }

    private var code: some View {
        HStack {
            Spacer()
            if let image = QRCodeCache.shared.image(for: item.code) {
                Image(decorative: image, scale: 1)
                    .interpolation(.none)          // keep every module crisp at any scale
                    .resizable()
                    .frame(width: 118, height: 118)
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 8))
            }
            Spacer()
        }
        .accessibilityHidden(true)
    }
}

/// QR images are generated once, off the main thread where possible, and reused for every frame.
final class QRCodeCache: @unchecked Sendable {
    static let shared = QRCodeCache()
    private let lock = NSLock()
    private var images: [String: CGImage] = [:]
    private let context = CIContext()

    func image(for message: String) -> CGImage? {
        lock.lock()
        if let cached = images[message] { lock.unlock(); return cached }
        lock.unlock()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(message.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let image = context.createCGImage(output, from: output.extent) else { return nil }
        lock.lock(); images[message] = image; lock.unlock()
        return image
    }

    /// Warms the cache before any card animates.
    func preload(_ messages: [String]) {
        Task.detached(priority: .utility) {
            for message in messages { _ = QRCodeCache.shared.image(for: message) }
        }
    }
}
