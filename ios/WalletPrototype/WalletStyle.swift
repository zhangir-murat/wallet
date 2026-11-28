import SwiftUI
import UIKit

extension Color {
    static let walletPaper = adaptive(light: 0xF6F1E8, dark: 0x201D19)
    static let walletPanel = adaptive(light: 0xFFFDF8, dark: 0x302A25)
    static let walletInk = adaptive(light: 0x26211C, dark: 0xFBF2E4)
    static let walletMuted = adaptive(light: 0x675A4C, dark: 0xC9B8A6)
    static let walletLine = adaptive(light: 0xDDD0BE, dark: 0x504339)
    static let walletAction = adaptive(light: 0xA13514, dark: 0xFF956A)
    static let walletActionText = adaptive(light: 0xFFFFFF, dark: 0x2D150A)
    static let walletPositive = adaptive(light: 0x27603C, dark: 0x94D4A8)

    init(hex: UInt32) {
        self.init(uiColor: UIColor(walletHex: hex))
    }

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(walletHex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(walletHex hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 255) / 255,
                  green: CGFloat((hex >> 8) & 255) / 255,
                  blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

extension WalletColor {
    var background: Color {
        switch self {
        case .graphite: Color(hex: 0x242724)
        case .rust: Color(hex: 0x963615)
        case .ocean: Color(hex: 0x214355)
        case .pine: Color(hex: 0x294538)
        case .plum: Color(hex: 0x5A3B57)
        case .amber: Color(hex: 0xF1BE75)
        case .slate: Color(hex: 0x44535D)
        case .clay: Color(hex: 0xEDB49F)
        }
    }

    var foreground: Color {
        switch self {
        case .amber, .clay: Color(hex: 0x301E16)
        default: Color(hex: 0xFFF6E9)
        }
    }
}

struct WalletMark: View {
    var body: some View {
        Image(systemName: "creditcard.fill")
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Color.walletActionText)
            .frame(width: 34, height: 34)
            .background(Color.walletAction, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(true)
    }
}

struct WalletCardFace: View {
    let item: WalletItem
    var compact = false
    var defaultPayment = false
    var cornerRadius: CGFloat = 15

    private var subtitle: String {
        if let number = item.maskedNumber { return number }
        if let key = item.key { return key.isLocked ? "Locked" : "Unlocked" }
        return item.note
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 16) {
            HStack {
                Text(item.kind.title)
                    .font(.system(.caption, design: .monospaced, weight: .semibold))
                Spacer()
                if defaultPayment {
                    Image(systemName: "wave.3.right.circle.fill")
                        .accessibilityLabel("Default payment card")
                }
            }
            Spacer(minLength: 0)
            Text(item.title)
                .font(.system(compact ? .title3 : .largeTitle, design: .serif, weight: .semibold))
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(.caption, design: .monospaced))
            }
        }
        .foregroundStyle(item.color.foreground)
        .padding(compact ? 16 : 22)
        .frame(minHeight: compact ? 109 : 186, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .trailing) {
                item.color.background
                CardPattern()
                    .stroke(item.color.foreground.opacity(0.13), lineWidth: 1)
                    .frame(width: compact ? 144 : 230)
                    .padding(.trailing, -18)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .accessibilityElement(children: .combine)
    }
}

private struct CardPattern: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for index in 0..<11 {
            let step = CGFloat(index) * rect.width / 17
            let x = rect.minX + step
            path.move(to: CGPoint(x: x - rect.width / 4, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.width / 2, y: rect.minY))
            path.addLine(to: CGPoint(x: x + rect.width, y: rect.minY))
        }
        return path
    }

}

struct WalletButton: View {
    let title: String
    let icon: String
    var primary = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 46)
                .padding(.horizontal, 12)
        }
        .buttonStyle(WalletPressStyle(primary: primary))
    }
}

private struct WalletPressStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    let primary: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(primary ? Color.walletActionText : Color.walletInk)
            .background(primary ? Color.walletAction : Color.walletPanel, in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                if !primary { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.walletLine) }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.42)
    }
}

struct WalletPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color.walletPanel, in: RoundedRectangle(cornerRadius: 13))
            .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Color.walletLine) }
    }
}

struct WalletField: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(Color.walletMuted)
            Spacer(minLength: 12)
            Text(value).multilineTextAlignment(.trailing).foregroundStyle(Color.walletInk)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
