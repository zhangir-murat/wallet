import Observation
import QuartzCore
import SwiftUI

/// Cards keep the store's stable string identifiers through every transition.
typealias WalletCardID = String

enum WalletTransitionState: Equatable {
    case collapsed
    case expanding(WalletCardID)
    case expanded(WalletCardID)
    case interactiveDismissal(WalletCardID)
    case collapsing(WalletCardID)

    var cardID: WalletCardID? {
        switch self {
        case .collapsed: nil
        case let .expanding(id), let .expanded(id), let .interactiveDismissal(id), let .collapsing(id): id
        }
    }
}

/// Geometry captured the moment a card is selected, so the card leaves from, and returns to,
/// exactly where it was on screen.
struct CardSelectionSnapshot: Equatable {
    var cardID: WalletCardID
    var pathway: TransitionPathway
    /// Card frame in the wallet coordinate space (origin at the top of the safe area).
    var frame: CGRect
    var stackIndex: Int
    /// Distance the wallet content has scrolled (content top above its resting position).
    var scrollOffset: CGFloat
    var safeArea: EdgeInsets
}

/// The single authority for which card is selected and how far each part of the transition has progressed.
/// Views read these values; only the coordinator changes them, always inside an animation transaction,
/// so every transition can be interrupted and retargeted mid-flight.
@MainActor
@Observable
final class WalletTransitionCoordinator {
    private(set) var state: WalletTransitionState = .collapsed
    private(set) var snapshot: CardSelectionSnapshot?

    /// 0 = card resting in the stack, 1 = card at the top. Springs may briefly overshoot 1.
    var progress: CGFloat = 0
    /// Crossfade between the Wallet header (0) and the expanded card controls (1).
    var chrome: CGFloat = 0
    /// Entrance of the details container under the expanded card.
    var details: CGFloat = 0
    /// Downward finger travel while interactively dismissing.
    var dragOffset: CGFloat = 0
    /// Reduce Motion replaces travel with a short crossfade; this hides the stack while the card jumps.
    var reduceMotionHidden = false

    let tuning = MotionTuning()
    /// Debug scrubbing: progress values are driven directly by a slider with animations off.
    var isScrubbing = false

    private var generation = 0
    private var pending: CardSelectionSnapshot?
    /// Debug autoplay asks the stack to select a card; the stack supplies the real geometry.
    var scriptedSelection: WalletCardID?
    #if DEBUG
    private var startedAt: CFTimeInterval = 0
    private func logStart() { startedAt = CACurrentMediaTime() }
    private func log(_ event: String) {
        print(String(format: "WALLET_TRANSITION %@ %@ %.0f ms", event, state.cardID ?? "-", (CACurrentMediaTime() - startedAt) * 1000))
    }
    #else
    private func logStart() {}
    private func log(_ event: String) {}
    #endif

    var selectedID: WalletCardID? { state.cardID }
    var pathway: TransitionPathway { snapshot?.pathway ?? .payment }
    var isEngaged: Bool { state != .collapsed }
    var isCollapsing: Bool { if case .collapsing = state { true } else { false } }
    var isOpen: Bool {
        switch state {
        case .expanded, .interactiveDismissal: true
        default: false
        }
    }

    // MARK: Selection

    func select(_ snapshot: CardSelectionSnapshot, reduceMotion: Bool) {
        switch state {
        case .collapsed:
            break
        case let .collapsing(id):
            if id == snapshot.cardID {
                reopen(reduceMotion: reduceMotion)
            } else {
                pending = snapshot            // opens as soon as the current card has settled
            }
            return
        case let .expanding(id), let .expanded(id), let .interactiveDismissal(id):
            if id == snapshot.cardID { close(reduceMotion: reduceMotion) }
            return
        }

        self.snapshot = snapshot
        pending = nil
        open(snapshot.cardID, reduceMotion: reduceMotion)
    }

    private func open(_ id: WalletCardID, reduceMotion: Bool) {
        generation += 1
        let token = generation
        state = .expanding(id)
        dragOffset = 0
        logStart()

        if reduceMotion {
            crossfade(token: token) { [self] in
                progress = 1; chrome = 1; details = 1
            } finish: { [self] in state = .expanded(id) }
            return
        }

        withAnimation(tuning.openAnimation(pathway), completionCriteria: .logicallyComplete) {
            progress = 1
        } completion: { [weak self] in
            guard let self, self.generation == token else { return }
            self.state = .expanded(id)
            self.log("expanded(\(self.pathway == .pass ? "pass" : "payment"))")
        }
        withAnimation(tuning.toolbarAnimation) { chrome = 1 }
        withAnimation(tuning.transactionInAnimation) { details = 1 }
    }

    private func reopen(reduceMotion: Bool) {
        guard let id = snapshot?.cardID else { return }
        pending = nil
        open(id, reduceMotion: reduceMotion)
    }

    // MARK: Dismissal

    func close(reduceMotion: Bool) {
        guard let id = state.cardID, !isCollapsing else { return }
        generation += 1
        let token = generation
        state = .collapsing(id)
        logStart()

        if reduceMotion {
            crossfade(token: token) { [self] in
                progress = 0; chrome = 0; details = 0; dragOffset = 0
            } finish: { [self] in finishCollapse(reduceMotion: reduceMotion) }
            return
        }

        withAnimation(tuning.transactionOutAnimation) { details = 0 }
        withAnimation(tuning.toolbarAnimation) { chrome = 0 }
        withAnimation(tuning.closeAnimation(pathway), completionCriteria: .logicallyComplete) {
            progress = 0
            dragOffset = 0
        } completion: { [weak self] in
            guard let self, self.generation == token else { return }
            self.finishCollapse(reduceMotion: reduceMotion)
        }
    }

    private func finishCollapse(reduceMotion: Bool) {
        log("collapsed(\(pathway == .pass ? "pass" : "payment"))")
        state = .collapsed
        snapshot = nil
        if let next = pending {
            pending = nil
            select(next, reduceMotion: reduceMotion)
        }
    }

    /// Ends any transition at once, e.g. when the selected item is removed.
    func resetImmediately() {
        generation += 1
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            progress = 0; chrome = 0; details = 0; dragOffset = 0; reduceMotionHidden = false
        }
        state = .collapsed
        snapshot = nil
        pending = nil
    }

    // MARK: Interactive dismissal

    func dragChanged(_ translation: CGFloat) {
        guard let id = state.cardID, isOpen || state == .expanding(id) else { return }
        state = .interactiveDismissal(id)
        // Follow the finger 1:1 downward; resist upward travel.
        let value = translation >= 0 ? translation : -rubberBand(-translation, limit: 60)
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) { dragOffset = value }
    }

    func dragEnded(translation: CGFloat, velocity: CGFloat, reduceMotion: Bool) {
        guard case let .interactiveDismissal(id) = state else { return }
        if translation > WalletMotion.dismissDragThreshold || velocity > WalletMotion.dismissVelocityThreshold {
            state = .expanded(id)
            close(reduceMotion: reduceMotion)
        } else {
            state = .expanded(id)
            withAnimation(reduceMotion ? tuning.reduceMotionAnimation : tuning.snapBackAnimation) { dragOffset = 0 }
        }
    }

    var dragScale: CGFloat {
        1 - WalletMotion.dragScaleReduction * min(1, max(0, dragOffset) / WalletMotion.dragScaleDistance)
    }

    // MARK: Debug scrubbing

    func scrub(to value: CGFloat) {
        guard isScrubbing else { return }
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            progress = value
            chrome = min(1, value / 0.5)
            details = min(1, max(0, (value - 0.25) / 0.75))
        }
    }

    // MARK: Helpers

    private func crossfade(token: Int, change: @escaping () -> Void, finish: @escaping () -> Void) {
        withAnimation(tuning.reduceMotionAnimation, completionCriteria: .logicallyComplete) {
            reduceMotionHidden = true
        } completion: { [weak self] in
            guard let self, self.generation == token else { return }
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction, change)
            withAnimation(self.tuning.reduceMotionAnimation, completionCriteria: .logicallyComplete) {
                self.reduceMotionHidden = false
            } completion: { [weak self] in
                guard let self, self.generation == token else { return }
                finish()
            }
        }
    }

    private func rubberBand(_ distance: CGFloat, limit: CGFloat) -> CGFloat {
        limit * (1 - 1 / (distance / limit * 0.55 + 1))
    }
}
