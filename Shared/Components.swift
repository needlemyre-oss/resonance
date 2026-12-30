import SwiftUI

// MARK: - Petal geometry (shared by the logo and the breathing flower)

enum Petal {
    /// A pointed petal from `center` outwards: full near the middle, tapering to a tip.
    static func path(center: CGPoint, angle: Double, length: Double, width: Double) -> Path {
        let cx = Double(center.x), cy = Double(center.y)
        let dx = cos(angle), dy = sin(angle)
        let px = -dy, py = dx
        func pt(_ along: Double, _ side: Double) -> CGPoint {
            CGPoint(x: cx + dx * along + px * side, y: cy + dy * along + py * side)
        }
        var path = Path()
        path.move(to: pt(0, 0))
        path.addCurve(to: pt(length, 0), control1: pt(length * 0.30, width), control2: pt(length * 0.80, width * 0.55))
        path.addCurve(to: pt(0, 0), control1: pt(length * 0.80, -width * 0.55), control2: pt(length * 0.30, -width))
        path.closeSubpath()
        return path
    }
}

// MARK: - Logo

struct BloomPetals: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = Double(min(rect.width, rect.height)) / 100.0
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        for i in 0..<6 {
            let angle = -Double.pi / 2 + Double(i) * Double.pi / 3
            path.addPath(Petal.path(center: center, angle: angle, length: 42 * unit, width: 15 * unit))
        }
        return path
    }
}

/// The Resonance mark: six petals with a hollow centre.
struct BloomMark: View {
    var color: Color = .white

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                BloomPetals().fill(color)
                Circle()
                    .frame(width: d * 0.14, height: d * 0.14)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

// MARK: - Breathing flower

/// Grey flower built from nested petal outlines, like rings of light. The rings open with the breath
/// and the whole flower turns very slowly.
enum BreathFlower {
    /// `spin` scales the slow turning; 0 holds the flower still (Reduce Motion).
    static func draw(context: GraphicsContext, size: CGSize, time: Double, expansion: Double, detail: Bool = true, spin: Double = 1) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let maxR = Double(min(size.width, size.height)) * 0.46
        let e = min(max(expansion, 0), 1)
        let bloom = e * e * (3 - 2 * e) // smoothstep: the opening eases in and out

        let petalCount = 6
        let ringCount = detail ? 10 : 6
        let turn = time * 0.04 * spin
        let length = maxR * (0.46 + 0.54 * bloom)
        let width = length * 0.46 * (0.8 + 0.2 * bloom)

        for p in 0..<petalCount {
            let angle = turn - Double.pi / 2 + Double(p) / Double(petalCount) * 2 * Double.pi

            // A faint body so each petal reads as one shape.
            let body = Petal.path(center: center, angle: angle, length: length, width: width)
            context.fill(body, with: .color(Color.white.opacity(0.025 + 0.035 * bloom)))

            // Nested outlines: the outer one is brightest, the inner ones fade toward the centre.
            for r in 0..<ringCount {
                let t = Double(r) / Double(ringCount - 1)   // 0 = outer edge, 1 = innermost ring
                let scale = 1 - t * 0.86
                let ring = Petal.path(center: center, angle: angle, length: length * scale, width: width * scale)
                let alpha = 0.10 + 0.50 * (1 - t) * (0.6 + 0.4 * bloom)
                context.stroke(
                    ring,
                    with: .color(Color.white.opacity(alpha)),
                    lineWidth: detail ? 1.0 : 0.8
                )
            }
        }

        // Quiet centre: a small grey point.
        let coreR = maxR * (0.06 + 0.02 * bloom)
        let core = CGRect(x: Double(center.x) - coreR, y: Double(center.y) - coreR, width: coreR * 2, height: coreR * 2)
        context.fill(Path(ellipseIn: core), with: .color(Color.white.opacity(0.7)))
    }
}

struct FlowerView: View {
    let expansion: Double
    var detail: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                // The breath itself (expansion) always moves; only the slow turning stops.
                BreathFlower.draw(context: context, size: size, time: t, expansion: expansion,
                                  detail: detail, spin: reduceMotion ? 0 : 1)
            }
        }
    }
}

// MARK: - Charts

/// Pulse trace paced to the current heart rate (drawn, not raw sensor data).
struct PulseWave: View {
    let bpm: Double
    var color: Color = Color.white.opacity(0.85)
    var cycles: Double = 4.0
    var lineWidth: CGFloat = 1.8
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let speed = max(bpm, 30) / 60.0
            Canvas { context, size in
                var path = Path()
                let midY = Double(size.height) * 0.62
                let width = Double(size.width)
                for x in stride(from: 0.0, through: width, by: 2.0) {
                    let phase = (x / width) * cycles * speed - t * speed * 3.0
                    let peak = exp(-pow(sin(phase * Double.pi), 8.0) * 16.0) * Double(size.height) * 0.5
                    let point = CGPoint(x: x, y: midY - peak)
                    if x == 0 {
                        path.move(to: point)
                    } else {
                        path.addLine(to: point)
                    }
                }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

struct Sparkline: View {
    let values: [Double]
    var color: Color = Color.white.opacity(0.8)
    var lineWidth: CGFloat = 2

    var body: some View {
        Canvas { context, size in
            guard values.count > 1, let lo = values.min(), let hi = values.max() else { return }
            let range = max(hi - lo, 1)
            var path = Path()
            for (i, v) in values.enumerated() {
                let x = size.width * CGFloat(i) / CGFloat(values.count - 1)
                let y = size.height * (1 - CGFloat((v - lo) / range))
                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Progress and loading

/// Thin ring that fills clockwise from the top to show progress through a set of cycles.
struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 2

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.85), value: progress)
        }
        .accessibilityHidden(true)
    }
}

/// Grey placeholder block with a slow light sweep, shown while a value is still loading.
struct SkeletonBlock: View {
    var width: CGFloat? = nil
    var height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: height / 3, style: .continuous)
        shape
            .fill(Color.white.opacity(0.08))
            .frame(width: width, height: height)
            .overlay {
                if !reduceMotion {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let phase = timeline.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: 1.6) / 1.6
                        GeometryReader { geo in
                            LinearGradient(
                                colors: [.clear, Color.white.opacity(0.14), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: geo.size.width * 0.5)
                            .offset(x: geo.size.width * (CGFloat(phase) * 1.5 - 0.5))
                        }
                        .clipShape(shape)
                    }
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Motion helpers

/// Fades and lifts content into place. Used to stagger screens as they appear.
struct Reveal: ViewModifier {
    let shown: Bool
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .animation(
                reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.6, dampingFraction: 0.85).delay(delay),
                value: shown
            )
    }
}

extension View {
    func reveal(_ shown: Bool, delay: Double = 0) -> some View {
        modifier(Reveal(shown: shown, delay: delay))
    }
}

/// A faint light at the top of the screen that breathes slowly. Still under Reduce Motion.
struct AmbientGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let pulse = reduceMotion ? 0.5 : 0.5 + 0.5 * sin(t * 2 * Double.pi / 9)
            RadialGradient(
                colors: [Color.white.opacity(0.045 + 0.025 * pulse), .clear],
                center: UnitPoint(x: 0.5, y: 0.0),
                startRadius: 0,
                endRadius: 460
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Small progress dots, the current one stretched.
struct StepDots: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(1...total, id: \.self) { i in
                Capsule()
                    .fill(i <= current ? Color.white : Color.white.opacity(0.15))
                    .frame(width: i == current ? 18 : 6, height: 6)
            }
        }
        .animation(Theme.spring, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current) of \(total)")
    }
}
