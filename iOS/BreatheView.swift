import SwiftUI

struct BreatheView: View {
    @ObservedObject var model: AppModel
    @Namespace private var chipNamespace

    var body: some View {
        VStack(spacing: 16) {
            // Technique chips: one white pill glides between them.
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(BreathingProtocol.allCases) { proto in
                        let selected = proto == model.selectedProtocol
                        Button {
                            withAnimation(Theme.spring) {
                                model.selectProtocol(proto)
                            }
                            Haptics.shared.tap()
                        } label: {
                            Text(proto.shortName)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(selected ? Color.black : Color.white.opacity(0.75))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background {
                                    if selected {
                                        Capsule()
                                            .fill(Color.white)
                                            .matchedGeometryEffect(id: "chip", in: chipNamespace)
                                    } else {
                                        Capsule().fill(Theme.cardRaised)
                                    }
                                }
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
                        .font(display(16))
                        .foregroundStyle(Color.white)
                        .contentTransition(.opacity)
                    Text(model.selectedProtocol.summary)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                }

                Spacer(minLength: 0)

                Button {
                    withAnimation(Theme.spring) {
                        model.isPacerRunning.toggle()
                    }
                    Haptics.shared.tap()
                } label: {
                    Image(systemName: model.isPacerRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.black)
                        .frame(width: 52, height: 52)
                        .background(Color.white, in: Circle())
                        .shadow(color: Color.white.opacity(0.15), radius: 12, y: 3)
                        .contentTransition(.symbolEffect(.replace))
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

            VStack(spacing: 4) {
                Text(model.phase.title)
                    .font(display(24, .medium))
                    .foregroundStyle(Color.white)
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.3), value: model.phase)
                Text("\(Int(model.phaseRemaining.rounded(.up)))")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .opacity(model.isPacerRunning ? 1 : 0.5)
            .animation(Theme.spring, value: model.isPacerRunning)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(model.phase.title), \(Int(model.phaseRemaining.rounded(.up))) seconds")
        }
    }
}
