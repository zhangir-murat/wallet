#if DEBUG
import SwiftUI

/// Development-only tuning panel for the card transitions. Compiled out of release builds and
/// opened from the wallet menu (Animation inspector) in debug builds.
struct WalletAnimationInspector: View {
    @Bindable var tuning: MotionTuning
    let coordinator: WalletTransitionCoordinator
    let onClose: () -> Void
    @State private var scrub: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Animation inspector").font(.headline)
                Spacer()
                Button("Reset") { tuning.reset() }
                Button("Done", action: onClose).fontWeight(.semibold)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    slider("Pass open", value: $tuning.passOpenDuration, range: 0.2...0.8, ms: true)
                    slider("Pass close", value: $tuning.passCloseDuration, range: 0.2...0.9, ms: true)
                    slider("Payment open", value: $tuning.paymentOpenDuration, range: 0.2...0.8, ms: true)
                    slider("Payment close", value: $tuning.paymentCloseDuration, range: 0.2...0.9, ms: true)
                    slider("Spring bounce", value: $tuning.openBounce, range: 0...0.25)
                    Toggle("Physical spring (300 / 30)", isOn: $tuning.usesPhysicalSpring)
                    slider("Background blur", value: cg($tuning.backgroundBlur), range: 0...24, unit: "pt")
                    slider("Background dim", value: $tuning.backgroundDim, range: 0...0.7)
                    slider("Card overlap", value: cg($tuning.cardOverlap), range: 30...70, unit: "pt")
                    slider("Transaction delay", value: $tuning.transactionDelay, range: 0...0.2, ms: true)
                    Picker("Playback", selection: $tuning.playbackSpeed) {
                        Text("0.25×").tag(0.25); Text("0.5×").tag(0.5); Text("1×").tag(1.0); Text("2×").tag(2.0)
                    }
                    .pickerStyle(.segmented)
                    Divider()
                    Toggle("Frame-by-frame scrub", isOn: Binding(
                        get: { coordinator.isScrubbing },
                        set: { coordinator.isScrubbing = $0; if $0 { coordinator.scrub(to: CGFloat(scrub)) } }))
                    Text(coordinator.selectedID == nil
                         ? "Open a card, then turn on scrubbing to step through its transition."
                         : "Drag to step through the selected card's transition.")
                        .font(.caption).foregroundStyle(.secondary)
                    Slider(value: $scrub, in: 0...1, step: 1.0 / 60) {
                        Text("Progress")
                    }
                    .disabled(!coordinator.isScrubbing || coordinator.selectedID == nil)
                    .onChange(of: scrub) { _, value in coordinator.scrub(to: CGFloat(value)) }
                }
            }
        }
        .font(.subheadline)
        .padding(14)
        .frame(maxHeight: 360)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 10)
    }

    private func cg(_ binding: Binding<CGFloat>) -> Binding<Double> {
        Binding(get: { Double(binding.wrappedValue) }, set: { binding.wrappedValue = CGFloat($0) })
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, ms: Bool = false, unit: String = "") -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(ms ? "\(Int((value.wrappedValue * 1000).rounded())) ms"
                        : unit.isEmpty ? String(format: "%.2f", value.wrappedValue) : "\(Int(value.wrappedValue.rounded())) \(unit)")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
        }
    }
}
#endif
