import SwiftUI

struct WatchRootView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        TabView(selection: $model.watchPage) {
            WatchNowView(model: model)
                .tag(0)
            WatchBreatheView(model: model)
                .tag(1)
            WatchGroundView(model: model)
                .tag(2)
        }
        .tabViewStyle(.verticalPage)
        .background(Color.black.ignoresSafeArea())
    }
}

/// Small full-width capsule button.
struct WatchButton: View {
    let title: String
    var filled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(filled ? Color.black : Color.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(filled ? Color.white : Color(white: 0.16), in: Capsule())
        }
        .buttonStyle(.pressable)
    }
}

// MARK: - Page 1: now

struct WatchNowView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let state = model.state
        ScrollView {
            VStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(state.color)
                        .frame(width: 6, height: 6)
                    Text(state.rawValue)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(state.color)
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int(model.monitor.heartRate))")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("bpm")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Heart rate \(Int(model.monitor.heartRate)) beats per minute")

                Text("HRV \(Int(model.monitor.hrv)) ms")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)

                PulseWave(bpm: model.monitor.heartRate, cycles: 3.5, lineWidth: 1.5)
                    .frame(height: 22)

                if model.dataSource == .health {
                    let running = model.monitor.studySession.isRunning
                    WatchButton(title: running ? "End study session" : "Start study session", filled: !running) {
                        if running {
                            model.monitor.studySession.stop()
                        } else {
                            model.monitor.studySession.start()
                        }
                        Haptics.shared.tap()
                    }
                    Text(running ? "Watching for stress spikes" : "Live heart rate while you study")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.tertiary)
                        .multilineTextAlignment(.center)
                } else {
                    WatchButton(title: "Simulate exam stress", filled: false) {
                        model.simulateExamStress()
                    }
                    Text("Demo data")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.tertiary)
                }

                WatchButton(title: "Breathe") {
                    withAnimation { model.watchPage = 1 }
                }

                Button(model.dataSource == .demo ? "Use Apple Health" : "Use demo data") {
                    model.dataSource = model.dataSource == .demo ? .health : .demo
                }
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .padding(.horizontal, 4)
        }
    }
}

// MARK: - Page 2: breathe

struct WatchBreatheView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 4) {
            FlowerView(expansion: model.expansion, detail: false)
                .frame(maxHeight: .infinity)
                .accessibilityHidden(true)

            HStack(spacing: 6) {
                Text(model.phase.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.white)
                Text("\(Int(model.phaseRemaining.rounded(.up)))")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)

            Button {
                let all = BreathingProtocol.allCases
                if let index = all.firstIndex(of: model.selectedProtocol) {
                    model.selectProtocol(all[(index + 1) % all.count])
                    Haptics.shared.tap()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 10, weight: .semibold))
                    Text(model.selectedProtocol.shortName)
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(white: 0.16), in: Capsule())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Technique: \(model.selectedProtocol.rawValue). Tap to change.")
        }
    }
}

// MARK: - Page 3: ground

struct WatchGroundView: View {
    @ObservedObject var model: AppModel
    @State private var step = 1

    var body: some View {
        VStack(spacing: 8) {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                GeometryReader { geo in
                    ZStack {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                        Circle()
                            .fill(Color.white)
                            .frame(width: 14, height: 14)
                            .position(
                                x: 14 + (geo.size.width - 28) * 0.5 * CGFloat(1.0 + sin(t * 1.8)),
                                y: geo.size.height / 2
                            )
                    }
                }
            }
            .frame(height: 24)
            .accessibilityHidden(true)

            StepDots(current: step, total: 5)

            Text(GroundingPrompt.short(step))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .frame(maxHeight: .infinity)

            WatchButton(title: step == 5 ? "Start over" : "Done") {
                Haptics.shared.tap()
                withAnimation { step = step < 5 ? step + 1 : 1 }
            }
        }
        .padding(.horizontal, 6)
    }
}
