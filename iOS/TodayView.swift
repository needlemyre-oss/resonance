import SwiftUI

struct TodayView: View {
    @ObservedObject var model: AppModel
    @State private var appeared = false

    var body: some View {
        let state = model.state
        let monitor = model.monitor
        // Apple Health starts with placeholder numbers; don't present them as readings.
        let waiting = model.dataSource == .health && !monitor.hasLiveData

        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {

                // Status
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(waiting ? Theme.secondary : state.color)
                            .frame(width: 7, height: 7)
                        Text(waiting ? "Connecting" : state.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(waiting ? Theme.secondary : state.color)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background((waiting ? Color.white : state.color).opacity(0.14), in: Capsule())

                    Text(waiting ? "Waiting for your watch" : state.headline)
                        .font(display(28))
                        .foregroundStyle(Color.white)

                    Text(waiting
                         ? "Heart rate and HRV appear here once Apple Health has readings. Demo data works without a watch."
                         : state.guidance)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(monitor.status)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.tertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(padding: 20)
                .accessibilityElement(children: .combine)
                .reveal(appeared)

                // Pre-exam reset
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pre-exam reset")
                            .font(display(18))
                            .foregroundStyle(Color.white)
                        Text("Two minutes: breathe, ground yourself, walk in ready.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                    }
                    Button {
                        model.startReset()
                    } label: {
                        PrimaryButtonLabel(title: "Start reset", icon: "play.fill")
                    }
                    .buttonStyle(.pressable)
                }
                .card()
                .reveal(appeared, delay: 0.06)

                // Metrics
                HStack(spacing: 12) {
                    MetricTile(
                        icon: "heart.fill",
                        title: "Heart rate",
                        value: "\(Int(monitor.heartRate))",
                        unit: "bpm",
                        history: monitor.history,
                        isLoading: waiting
                    )
                    MetricTile(
                        icon: "waveform.path.ecg",
                        title: "HRV",
                        value: "\(Int(monitor.hrv))",
                        unit: "ms",
                        caption: "Higher usually means calmer",
                        isLoading: waiting
                    )
                }
                .fixedSize(horizontal: false, vertical: true)
                .reveal(appeared, delay: 0.12)

                // Pulse
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        SectionLabel(text: "Pulse")
                        Spacer()
                        Text("Paced to your heart rate")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.tertiary)
                    }
                    PulseWave(bpm: monitor.heartRate)
                        .frame(height: 70)
                        .opacity(waiting ? 0.25 : 1)
                        .animation(.easeInOut(duration: 0.4), value: waiting)
                }
                .card()
                .reveal(appeared, delay: 0.18)

                // Demo controls
                if model.dataSource == .demo {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            SectionLabel(text: "Demo")
                            Spacer()
                            Text("Simulated readings")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.tertiary)
                        }
                        Text("See what happens when exam stress hits. Heart rate climbs and HRV drops, the way they would in an exam hall.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            model.simulateExamStress()
                        } label: {
                            SecondaryButtonLabel(title: "Simulate exam stress", icon: "bolt.heart")
                        }
                        .buttonStyle(.pressable)
                    }
                    .card()
                    .reveal(appeared, delay: 0.24)
                }

                // Stats
                HStack(spacing: 12) {
                    StatTile(title: "Resets done", value: model.resetsCompleted)
                    StatTile(title: "Breaths today", value: model.sessionBreaths)
                }
                .reveal(appeared, delay: 0.3)
            }
            .padding(.horizontal, Theme.hPad)
            .padding(.bottom, 8)
        }
        .onAppear { appeared = true }
    }
}

struct MetricTile: View {
    let icon: String
    let title: String
    let value: String
    let unit: String
    var history: [Double] = []
    var caption: String? = nil
    var isLoading = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.secondary)

            if isLoading {
                SkeletonBlock(width: 76, height: 32)
                    .padding(.vertical, 1)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(unit)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                }
            }

            Spacer(minLength: 0)

            if isLoading {
                Text("Waiting for readings")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
            } else if history.count > 1 {
                Sparkline(values: history)
                    .frame(height: 26)
                    .transition(.opacity)
            } else if let caption {
                Text(caption)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 16)
        .animation(.easeInOut(duration: 0.35), value: isLoading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLoading ? "\(title), waiting for readings" : "\(title), \(value) \(unit)")
    }
}

struct StatTile: View {
    let title: String
    let value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(value)")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.white)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, radius: 18)
        .accessibilityElement(children: .combine)
    }
}
