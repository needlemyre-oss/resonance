import SwiftUI

struct BreatheView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 16) {
            // Technique chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BreathingProtocol.allCases) { proto in
                        let selected = proto == model.selectedProtocol
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                model.selectProtocol(proto)
                            }
                            Haptics.shared.tap()
                        } label: {
                            Text(proto.shortName)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(selected ? Color.black : Color.white.opacity(0.85))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(selected ? Color.white : Theme.cardRaised, in: Capsule())
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel(proto.rawValue)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Theme.hPad)
            }

            BreathPacerDisplay(model: model)

            // Technique info + play/pause
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.selectedProtocol.rawValue)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                    Text(model.selectedProtocol.summary)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Button {
                    model.isPacerRunning.toggle()
                    Haptics.shared.tap()
                } label: {
                    Image(systemName: model.isPacerRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.black)
                        .frame(width: 52, height: 52)
                        .background(Color.white, in: Circle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(model.isPacerRunning ? "Pause" : "Resume")
            }
            .card()
            .padding(.horizontal, Theme.hPad)
        }
    }
}

/// Flower plus the phase and countdown under it. Used here and in the reset flow.
struct BreathPacerDisplay: View {
    @ObservedObject var model: AppModel
    /// 0...1 progress through the reset's cycles. Nil hides the ring (the free Breathe tab).
    var progress: Double? = nil

    var body: some View {
        VStack(spacing: 14) {
            FlowerView(expansion: model.expansion)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let progress {
                        ProgressRing(progress: progress)
                    }
                }
                .frame(maxHeight: .infinity)
                .padding(.horizontal, Theme.hPad)
                .accessibilityHidden(true)

            VStack(spacing: 2) {
                Text(model.phase.title)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Color.white)
                Text("\(Int(model.phaseRemaining.rounded(.up)))")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .opacity(model.isPacerRunning ? 1 : 0.5)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(model.phase.title), \(Int(model.phaseRemaining.rounded(.up))) seconds")
        }
    }
}
