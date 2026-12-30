import SwiftUI

/// The two-minute pre-exam reset: breathe → ground → summary.
struct ResetFlowView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, Theme.hPad)
                    .padding(.top, 12)

                Group {
                    switch model.resetStep {
                    case .breathe: breatheStep
                    case .ground: groundStep
                    case .summary: ResetSummary(model: model)
                    }
                }
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(i <= model.resetStep.rawValue ? Color.white : Color.white.opacity(0.15))
                        .frame(height: 4)
                        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: model.resetStep)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(model.resetStep.rawValue + 1) of 3")

            Button {
                model.closeReset()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 36, height: 36)
                    .background(Theme.cardRaised, in: Circle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Close")
        }
    }

    // MARK: Step 1: breathe

    private var breatheStep: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text("Breathe with the flower")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.white)
                Text("Two short breaths in, one long breath out · \(min(model.resetCycles + 1, model.resetCycleTarget)) of \(model.resetCycleTarget)")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
            }
            .padding(.top, 24)
            .padding(.horizontal, Theme.hPad)

            BreathPacerDisplay(
                model: model,
                progress: Double(model.resetCycles) / Double(model.resetCycleTarget)
            )

            HStack(spacing: 6) {
                Image(systemName: model.toneEnabled ? "speaker.wave.2" : "speaker.slash")
                Text(model.toneEnabled ? "Eyes closed? Follow the tone." : "Turn on the breath tone in Settings to follow with eyes closed.")
            }
            .font(.system(size: 13))
            .foregroundStyle(Theme.tertiary)
            .padding(.horizontal, Theme.hPad)

            Button("Skip to grounding") {
                model.skipToGround()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Theme.secondary)
            .padding(.bottom, 20)
        }
    }

    // MARK: Step 2: ground

    private var groundStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()

            StepDots(current: model.groundStep, total: 5)

            Text("Come back to the room")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.secondary)

            Text(GroundingPrompt.full(model.groundStep))
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
                .id(model.groundStep)
                .transition(.opacity.combined(with: .offset(y: 8)))

            Text("Take your time. Tap when you've done it.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.tertiary)

            Spacer()

            Button {
                model.advanceGround()
            } label: {
                PrimaryButtonLabel(title: model.groundStep == 5 ? "Finish" : "Done", icon: "checkmark")
            }
            .buttonStyle(.pressable)
            .padding(.bottom, 20)
        }
        .padding(.horizontal, 28)
    }
}

/// Step 3. Its own view so the entrance plays each time the summary appears.
struct ResetSummary: View {
    @ObservedObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        let start = Int(model.resetStartHeartRate)
        let now = Int(model.monitor.heartRate)
        let hasChange = model.resetHeartRates.count > 2 && start != now

        return VStack(alignment: .leading, spacing: 20) {
            Spacer()

            BloomMark()
                .frame(width: 56, height: 56)
                .scaleEffect(shown || reduceMotion ? 1 : 0.6)
                .animation(.spring(response: 0.7, dampingFraction: 0.6), value: shown)
                .reveal(shown)

            Text("You're ready.")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.white)
                .reveal(shown, delay: 0.08)

            if hasChange {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(start)")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(Theme.secondary)
                            .monospacedDigit()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.tertiary)
                        Text("\(now)")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("bpm")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Heart rate went from \(start) to \(now) beats per minute")

                    Sparkline(values: model.resetHeartRates)
                        .frame(height: 60)
                }
                .card()
                .reveal(shown, delay: 0.16)
            } else {
                Text("Your heart rate will show here once your Apple Watch records a new reading.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .reveal(shown, delay: 0.16)
            }

            Text("Slow breathing with a long exhale is one of the quickest ways to settle your body before an exam.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .reveal(shown, delay: 0.22)

            Spacer()

            Button {
                model.closeReset()
            } label: {
                PrimaryButtonLabel(title: "Back to studying")
            }
            .buttonStyle(.pressable)
            .padding(.bottom, 20)
            .reveal(shown, delay: 0.3)
        }
        .padding(.horizontal, 28)
        .onAppear { shown = true }
    }
}
