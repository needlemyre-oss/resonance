import SwiftUI

struct MainView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            AmbientGlow()

            VStack(spacing: 0) {
                HeaderBar(model: model)
                    .padding(.horizontal, Theme.hPad)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                if model.showSpikeBanner {
                    SpikeBanner(model: model)
                        .padding(.horizontal, Theme.hPad)
                        .padding(.bottom, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Group {
                    switch model.tab {
                    case .today: TodayView(model: model)
                    case .breathe: BreatheView(model: model)
                    case .ground: GroundView(model: model)
                    case .log: HistoryView(model: model, log: model.log)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.985)))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(Theme.spring, value: model.tab)

                TabDock(selection: $model.tab)
                    .padding(.horizontal, Theme.hPad)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
            }
        }
        .fullScreenCover(isPresented: $model.showReset) {
            ResetFlowView(model: model)
        }
        .sheet(isPresented: $model.showSettings) {
            SettingsView(model: model)
        }
    }
}

// MARK: - Header

struct HeaderBar: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            BloomMark()
                .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 1) {
                Text("Resonance")
                    .font(display(18))
                    .foregroundStyle(Color.white)
                Text(model.tab.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
                    .contentTransition(.opacity)
                    .id(model.tab)
                    .transition(.opacity)
            }

            Spacer()

            Button {
                model.toneEnabled.toggle()
                Haptics.shared.tap()
            } label: {
                Image(systemName: model.toneEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(model.toneEnabled ? Color.white : Theme.secondary)
                    .frame(width: 40, height: 40)
                    .background(Theme.cardRaised, in: Circle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(model.toneEnabled ? "Breath tone on" : "Breath tone off")

            Button {
                model.showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
                    .background(Theme.cardRaised, in: Circle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Settings")
        }
    }
}

// MARK: - Spike banner (shown when auto-reset is off)

struct SpikeBanner: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let red = AutonomicState.spike.color
        HStack(spacing: 12) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 36, height: 36)
                .background(red, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("Stress spike")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                Text("\(Int(model.monitor.heartRate)) bpm · HRV \(Int(model.monitor.hrv)) ms")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.7))
            }

            Spacer(minLength: 0)

            Button {
                model.startReset()
            } label: {
                Text("Reset")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.white, in: Capsule())
            }
            .buttonStyle(.pressable)

            Button {
                withAnimation { model.showSpikeBanner = false }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.8))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Dismiss")
        }
        .padding(12)
        .background(red.opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(red.opacity(0.4), lineWidth: 1)
        )
    }
}

// MARK: - Tab dock

struct TabDock: View {
    @Binding var selection: AppTab
    @Namespace private var dockNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selection == tab
                Button {
                    withAnimation(Theme.spring) {
                        selection = tab
                    }
                    Haptics.shared.tap(intensity: 0.5, sharpness: 0.6)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 15, weight: .semibold))
                        if isSelected {
                            Text(tab.rawValue)
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                    .foregroundStyle(isSelected ? Color.black : Theme.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white)
                                .matchedGeometryEffect(id: "dockSelection", in: dockNamespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.rawValue)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(5)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.cardStroke, lineWidth: 1))
    }
}
