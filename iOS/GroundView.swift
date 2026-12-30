import SwiftUI

struct GroundingRipple: Identifiable {
    let id = UUID()
    var center: CGPoint
    var radius: CGFloat
    var opacity: Double
    var isLeft: Bool
}

struct GroundView: View {
    @ObservedObject var model: AppModel
    @State private var step = 1

    var body: some View {
        VStack(spacing: 14) {
            BilateralPad()
                .padding(.horizontal, Theme.hPad)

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
    }
}

/// Follow the orb side to side with your eyes, or touch to send ripples.
struct BilateralPad: View {
    @State private var ripples: [GroundingRipple] = []
    @State private var orbPhase: Double = 0
    @State private var orbSpeed: Double = 1.4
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

            HStack(spacing: 10) {
                Image(systemName: "tortoise")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiary)
                Slider(value: $orbSpeed, in: 0.6...2.6)
                    .accessibilityLabel("Orb speed")
                Image(systemName: "hare")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 6)
        }
    }

    private func tick() {
        let previous = sin(orbPhase)
        orbPhase += 0.03 * orbSpeed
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
