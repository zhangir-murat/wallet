import SwiftUI
import Observation

/// Geometry for the card stack and the expanded card, in points.
/// Values follow a 402 × 874 pt reference screen; sizes that depend on the screen are derived at runtime.
enum WalletLayout {
    static let referenceWidth: CGFloat = 402
    static let horizontalInset: CGFloat = 18
    static let cardCornerRadius: CGFloat = 12
    static let paymentCardAspectRatio: CGFloat = 1.586
    static let paymentCardStackSpacing: CGFloat = 48
    static let passStackSpacing: CGFloat = 48
    static let groupSpacing: CGFloat = 24
    static let selectedCardTopGap: CGFloat = 10
    static let toolbarButtonSize: CGFloat = 32
    static let toolbarTopPadding: CGFloat = 6
    static let referencePassHeight: CGFloat = 518
    static let transactionTopSpacing: CGFloat = 18
    static let transactionCornerRadius: CGFloat = 14
    /// Extra distance below the screen edge that exiting cards travel, so no sliver stays visible.
    static let exitMargin: CGFloat = 24

    static func cardWidth(for screenWidth: CGFloat) -> CGFloat {
        max(0, screenWidth - horizontalInset * 2)
    }

    static func paymentCardHeight(for cardWidth: CGFloat) -> CGFloat {
        (cardWidth / paymentCardAspectRatio).rounded()
    }

    /// Each pass type has its own natural height, scaled from the 518 pt reference pass.
    static func passHeight(for kind: ItemKind, cardWidth: CGFloat) -> CGFloat {
        let scale = cardWidth / (referenceWidth - horizontalInset * 2)
        let factor: CGFloat = switch kind {
        case .boarding: 1.0
        case .rewards: 0.9
        case .membership: 0.82
        default: 0.76
        }
        return (referencePassHeight * factor * scale).rounded()
    }

    /// Bottom edge of the expanded toolbar, measured from the top of the safe area.
    static var toolbarBottom: CGFloat { toolbarTopPadding + toolbarButtonSize }
}

/// Every motion parameter for the card transitions, in one place.
enum WalletMotion {
    static let passOpenDuration: Double = 0.42
    static let passCloseDuration: Double = 0.56
    static let paymentOpenDuration: Double = 0.34
    static let paymentCloseDuration: Double = 0.43
    static let dampingRatio: Double = 0.86
    // Alternative physical spring configuration (enable with `MotionTuning.usesPhysicalSpring`).
    static let springMass: Double = 1.0
    static let springStiffness: Double = 300
    static let springDamping: Double = 30
    static let pressScale: CGFloat = 0.985
    static let pressDuration: Double = 0.07
    static let selectedScale: CGFloat = 1.0
    static let backgroundBlur: CGFloat = 14
    static let paymentBackgroundBlur: CGFloat = 12
    static let backgroundDimOpacity: Double = 0.48
    static let backgroundFadeDuration: Double = 0.22
    static let toolbarFadeDuration: Double = 0.18
    static let toolbarOffset: CGFloat = 3
    static let transactionDelay: Double = 0.10
    static let transactionDuration: Double = 0.24
    static let transactionExitDuration: Double = 0.16
    static let transactionOffset: CGFloat = 20
    static let transactionBlur: CGFloat = 8
    static let cardRestoreStagger: Double = 0.015
    static let maximumOvershoot: CGFloat = 6
    static let dismissDragThreshold: CGFloat = 100
    static let dismissVelocityThreshold: CGFloat = 700
    static let dragScaleReduction: CGFloat = 0.04
    static let dragScaleDistance: CGFloat = 320
    static let snapBackDuration: Double = 0.32
    static let snapBackBounce: Double = 0.08
    static let passOpenBounce: Double = 0.08
    static let passCloseBounce: Double = 0.04
    static let paymentOpenBounce: Double = 0.05
    static let paymentCloseBounce: Double = 0.04
    static let reduceMotionFade: Double = 0.14
}

enum TransitionPathway: Equatable {
    case payment, pass

    init(kind: ItemKind) {
        switch kind {
        case .boarding, .membership, .rewards, .pass: self = .pass
        default: self = .payment
        }
    }
}

/// Live, adjustable copy of `WalletMotion` used by the coordinator.
/// The debug inspector edits it; release builds always use the defaults.
@Observable
final class MotionTuning {
    var passOpenDuration = WalletMotion.passOpenDuration
    var passCloseDuration = WalletMotion.passCloseDuration
    var paymentOpenDuration = WalletMotion.paymentOpenDuration
    var paymentCloseDuration = WalletMotion.paymentCloseDuration
    /// Bounce used for opening; closing uses half of it, matching the reference's calmer return.
    var openBounce = WalletMotion.passOpenBounce
    var usesPhysicalSpring = false
    var backgroundBlur = WalletMotion.backgroundBlur
    var backgroundDim = WalletMotion.backgroundDimOpacity
    var cardOverlap = WalletLayout.paymentCardStackSpacing
    var transactionDelay = WalletMotion.transactionDelay
    /// 0.25×, 0.5×, 1× or 2×. Durations and delays are divided by this value.
    var playbackSpeed: Double = 1

    func reset() {
        passOpenDuration = WalletMotion.passOpenDuration
        passCloseDuration = WalletMotion.passCloseDuration
        paymentOpenDuration = WalletMotion.paymentOpenDuration
        paymentCloseDuration = WalletMotion.paymentCloseDuration
        openBounce = WalletMotion.passOpenBounce
        usesPhysicalSpring = false
        backgroundBlur = WalletMotion.backgroundBlur
        backgroundDim = WalletMotion.backgroundDimOpacity
        cardOverlap = WalletLayout.paymentCardStackSpacing
        transactionDelay = WalletMotion.transactionDelay
        playbackSpeed = 1
    }

    private func scaled(_ seconds: Double) -> Double { seconds / max(playbackSpeed, 0.05) }

    private func spring(duration: Double, bounce: Double) -> Animation {
        if usesPhysicalSpring {
            // Speed changes scale stiffness by speed² and damping by speed, which keeps the curve's shape.
            let s = max(playbackSpeed, 0.05)
            return .interpolatingSpring(mass: WalletMotion.springMass,
                                        stiffness: WalletMotion.springStiffness * s * s,
                                        damping: WalletMotion.springDamping * s,
                                        initialVelocity: 0)
        }
        return .spring(duration: scaled(duration), bounce: bounce)
    }

    func openAnimation(_ pathway: TransitionPathway) -> Animation {
        switch pathway {
        case .pass: spring(duration: passOpenDuration, bounce: openBounce)
        case .payment: spring(duration: paymentOpenDuration, bounce: openBounce * WalletMotion.paymentOpenBounce / WalletMotion.passOpenBounce)
        }
    }

    func closeAnimation(_ pathway: TransitionPathway) -> Animation {
        switch pathway {
        case .pass: spring(duration: passCloseDuration, bounce: openBounce * WalletMotion.passCloseBounce / WalletMotion.passOpenBounce)
        case .payment: spring(duration: paymentCloseDuration, bounce: openBounce * WalletMotion.paymentCloseBounce / WalletMotion.passOpenBounce)
        }
    }

    var toolbarAnimation: Animation { .easeInOut(duration: scaled(WalletMotion.toolbarFadeDuration)) }
    var transactionInAnimation: Animation {
        .easeOut(duration: scaled(WalletMotion.transactionDuration)).delay(scaled(transactionDelay))
    }
    var transactionOutAnimation: Animation { .easeIn(duration: scaled(WalletMotion.transactionExitDuration)) }
    var snapBackAnimation: Animation { .spring(duration: scaled(WalletMotion.snapBackDuration), bounce: WalletMotion.snapBackBounce) }
    var pressAnimation: Animation { .easeOut(duration: scaled(WalletMotion.pressDuration)) }
    var reduceMotionAnimation: Animation { .easeInOut(duration: scaled(WalletMotion.reduceMotionFade)) }
    var restoreStagger: Double { scaled(WalletMotion.cardRestoreStagger) }

    func backgroundBlur(for pathway: TransitionPathway) -> CGFloat {
        pathway == .payment ? backgroundBlur * WalletMotion.paymentBackgroundBlur / WalletMotion.backgroundBlur : backgroundBlur
    }
}
