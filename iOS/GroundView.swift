import SwiftUI
import Combine
import CoreMotion

struct GroundingRipple: Identifiable {
    let id = UUID()
    var center: CGPoint
    var radius: CGFloat
    var opacity: Double
    var isLeft: Bool
}

/// Reads how far the phone is tilted left or right, from -1 (left) to 1 (right).
/// Uses the gravity vector, so it needs no permission prompt.
@MainActor
final class TiltSensor: ObservableObject {
    @Published private(set) var tilt: Double = 0

    private let manager = CMMotionManager()
    private var timer: AnyCancellable?

    func start() {
        guard manager.isDeviceMotionAvailable, timer == nil else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates()
        timer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.sample()
            }
    }

    func stop() {
        timer = nil
        manager.stopDeviceMotionUpdates()
    }

    private func sample() {
        guard let motion = manager.deviceMotion else { return }
        // About 30 degrees of tilt reaches the edge of the slider.
        let target = min(max(motion.gravity.x / 0.5, -1), 1)
        // Ease toward the target so small wobbles don't make the slider jitter.
        tilt += (target - tilt) * 0.12
    }
}

struct GroundView: View {
    @ObservedObject var model: AppModel
    @StateObject private var tilt = TiltSensor()
    @State private var step = 1
    /// 0 = slowest, 1 = fastest.
    @State private var pace = 0.5
    @State private var followTilt = true

    var body: some View {
        VStack(spacing: 14) {
            BilateralPad(speed: 0.6 + 2.0 * pace)
                .padding(.horizontal, Theme.hPad)

            PaceSlider(pace: $pace, followTilt: $followTilt)
                .padding(.horizontal, Theme.hPad + 6)

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionLabel(text: "Notice your surroundings")
                    Spacer()
                    StepDots(current: step, total: 5)
                }

                Text(GroundingPrompt.full(step))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(step)
                    .transition(.opacity)

                Button {
                    Haptics.shared.tap(intensity: 0.7, sharpness: 0.6)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        step = step < 5 ? step + 1 : 1
                    }
                } label: {
                    PrimaryButtonLabel(title: step == 5 ? "Start over" : "Done, next", icon: step == 5 ? "arrow.counterclockwise" : "checkmark")
                }
                .buttonStyle(.pressable)
            }
            .card()
            .padding(.horizontal, Theme.hPad)
        }
        .onAppear { tilt.start() }
        .onDisappear { tilt.stop() }
        .onChange(of: tilt.tilt) { _, newValue in
            guard followTilt else { return }
            pace = (newValue + 1) / 2
        }
    }
}

/// A pace slider that rests where the phone is tilted. Drag it to take manual control;
/// tap the chip to hand it back to the tilt.
struct PaceSlider: View {
    @Binding var pace: Double
    @Binding var followTilt: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                SectionLabel(text: "Pace")
                Spacer()
                Button {
                    withAnimation(Theme.spring) { followTilt.toggle() }
                    Haptics.shared.tap(intensity: 0.4, sharpness: 0.4)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: followTilt ? "iphone.gen3.radiowaves.left.and.right" : "hand.draw")
                            .font(.system(size: 11, weight: .semibold))
                        Text(followTilt ? "Following tilt" : "Manual")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                    }
                    .foregroundStyle(followTilt ? Color.black : Color.white.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(followTilt ? Color.white : Theme.cardRaised, in: Capsule())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(followTilt ? "Following tilt. Tap for manual pace." : "Manual pace. Tap to follow tilt.")
            }

            GeometryReader { geo in
                let thumb: CGFloat = 28
                let travel = max(geo.size.width - thumb, 1)
                let x = travel * CGFloat(pace)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 6)
                    Capsule()
                        .fill(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.7)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: x + thumb / 2, height: 6)
                    Circle()
                        .fill(Color.white)
                        .frame(width: thumb, height: thumb)
                        .shadow(color: Color.white.opacity(0.3), radius: 8)
                        .offset(x: x)
                }
                .frame(height: thumb)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            if followTilt { followTilt = false }
                            pace = min(max((drag.location.x - thumb / 2) / travel, 0), 1)
                        }
                )
                .animation(Theme.spring, value: pace)
            }
            .frame(height: 28)
            .accessibilityElement()
            .accessibilityLabel("Pace")
            .accessibilityValue(followTilt ? "Following tilt, \(Int(pace * 100)) percent" : "\(Int(pace * 100)) percent")
            .accessibilityAdjustableAction { direction in
                followTilt = false
                switch direction {
                case .increment: pace = min(pace + 0.1, 1)
                case .decrement: pace = max(pace - 0.1, 0)
                default: break
                }
            }

            HStack {
                Image(systemName: "tortoise")
                Spacer()
                Image(systemName: "hare")
            }
            .font(.system(size: 13))
            .foregroundStyle(Theme.tertiary)
        }
    }
}

/// Follow the orb side to side with your eyes, or touch to send ripples.
struct BilateralPad: View {
    /// Orb speed, set by the pace slider.
    var speed: Double = 1.6
    @State private var ripples: [GroundingRipple] = []
    @State private var orbPhase: Double = 0
    // Held in @State so the timer isn't recreated whenever a parent re-renders.
    @State private var ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                ZStack {
                    Canvas { context, size in
                        var midLine = Path()
                        midLine.move(to: CGPoint(x: size.width / 2, y: 24))
                        midLine.addLine(to: CGPoint(x: size.width / 2, y: size.height - 24))
                        context.stroke(midLine, with: .color(Color.white.opacity(0.08)), style: StrokeStyle(lineWidth: 1, dash: [5, 6]))

                        for ripple in ripples {
                            let rect = CGRect(
                                x: ripple.center.x - ripple.radius,
                                y: ripple.center.y - ripple.radius,
                                width: ripple.radius * 2,
                                height: ripple.radius * 2
                            )
                            let color = ripple.isLeft ? Color.white : Theme.secondary
                            context.stroke(Path(ellipseIn: rect), with: .color(color.opacity(ripple.opacity)), lineWidth: 2)
                        }

                        let margin: CGFloat = 48
                        let travel = size.width - margin * 2
                        let orbX = margin + travel * 0.5 * CGFloat(1.0 + sin(orbPhase))
                        let orbY = size.height * 0.5
                        context.fill(
                            Path(ellipseIn: CGRect(x: orbX - 40, y: orbY - 40, width: 80, height: 80)),
                            with: .radialGradient(
                                Gradient(colors: [Color.white.opacity(0.4), .clear]),
                                center: CGPoint(x: orbX, y: orbY),
                                startRadius: 4,
                                endRadius: 40
                            )
                        )
                        context.fill(
                            Path(ellipseIn: CGRect(x: orbX - 14, y: orbY - 14, width: 28, height: 28)),
                            with: .color(Color.white)
                        )
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                spawnRipple(at: value.location, in: geo.size)
                            }
                    )

                    VStack {
                        HStack {
                            SectionLabel(text: "Left")
                            Spacer()
                            SectionLabel(text: "Right")
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        Spacer()
                        Text("Follow the orb with your eyes, or touch to ripple")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.bottom, 14)
                    }
                    .allowsHitTesting(false)
                }
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(Theme.cardStroke, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
            .onReceive(ticker) { _ in
                tick()
            }
            .accessibilityLabel("Grounding pad. A light moves slowly from side to side.")

        }
    }

    private func tick() {
        let previous = sin(orbPhase)
        orbPhase += 0.03 * speed
        let current = sin(orbPhase)
        if (previous < 0.98 && current >= 0.98) || (previous > -0.98 && current <= -0.98) {
            Haptics.shared.tap(intensity: 0.4, sharpness: 0.3)
        }

        guard !ripples.isEmpty else { return }
        for i in ripples.indices.reversed() {
            ripples[i].radius += 2.6
            ripples[i].opacity -= 0.018
            if ripples[i].opacity <= 0 {
                ripples.remove(at: i)
            }
        }
    }

    private func spawnRipple(at point: CGPoint, in size: CGSize) {
        guard ripples.count < 35 else { return }
        ripples.append(GroundingRipple(center: point, radius: 6, opacity: 0.85, isLeft: point.x < size.width / 2))
    }
}
