import SwiftUI

/// A readable record of the last week: today's trend, what happened, and a summary to share.
struct HistoryView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var log: HealthLog
    @State private var appeared = false

    var body: some View {
        let weekStart = Date().addingTimeInterval(-7 * 24 * 60 * 60)
        let dayStart = Calendar.current.startOfDay(for: Date())
        let today = log.readings(since: dayStart)
        let week = log.events(since: weekStart)
        let spikes = week.filter { $0.kind == .stressSpike }.count
        let resets = week.filter { $0.kind == .resetCompleted }.count

        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {

                // Today's trend
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        SectionLabel(text: "Today")
                        Spacer()
                        Text("\(today.count) \(today.count == 1 ? "reading" : "readings")")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.tertiary)
                    }

                    if today.count > 1 {
                        TrendChart(values: today.map(\.heartRate), unit: "bpm")
                            .frame(height: 150)
                    } else {
                        Text("Heart rate will draw here as readings arrive from your watch or demo data.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
                    }

                    HStack(spacing: 24) {
                        averageLabel(title: "Avg heart rate", value: today.map(\.heartRate), unit: "bpm")
                        averageLabel(title: "Avg HRV", value: today.map(\.hrv), unit: "ms")
                    }
                }
                .card()
                .reveal(appeared)

                // Week at a glance
                HStack(spacing: 12) {
                    StatTile(title: "Spikes, 7 days", value: spikes)
                    StatTile(title: "Resets, 7 days", value: resets)
                }
                .reveal(appeared, delay: 0.06)

                // Timeline
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel(text: "Last 7 days")
                        .padding(.bottom, 10)

                    if week.isEmpty {
                        Text("Nothing logged yet. Stress spikes and completed resets appear here.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 8)
                    }

                    ForEach(Array(week.enumerated()), id: \.element.id) { index, event in
                        EventRow(event: event, isLast: index == week.count - 1)
                    }
                }
                .card()
                .reveal(appeared, delay: 0.12)

                // Share
                ShareLink(item: log.summaryText(days: 7)) {
                    SecondaryButtonLabel(title: "Share summary with a doctor or family", icon: "square.and.arrow.up")
                }
                .buttonStyle(.pressable)
                .reveal(appeared, delay: 0.18)

                Text("Stored only on this iPhone. Nothing is sent unless you choose to share it. The summary is plain text, so anyone can read it.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .reveal(appeared, delay: 0.22)
            }
            .padding(.horizontal, Theme.hPad)
            .padding(.bottom, 8)
        }
        .onAppear { appeared = true }
    }

    private func averageLabel(title: String, value: [Double], unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.isEmpty ? "–" : "\(Int(value.reduce(0, +) / Double(value.count)))")
                .font(display(26))
                .foregroundStyle(Color.white)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text("\(title) · \(unit)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One line of the timeline: what happened, when, and the numbers.
private struct EventRow: View {
    let event: EventRecord
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .padding(.top, 5)
                if !isLast {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 10)

            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
                Text("\(event.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())) · \(event.source)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.bottom, isLast ? 0 : 16)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var color: Color {
        switch event.kind {
        case .stressSpike: return AutonomicState.spike.color
        case .resetCompleted: return AutonomicState.calm.color
        }
    }

    private var detail: String {
        switch event.kind {
        case .stressSpike:
            return "\(Int(event.heartRate)) bpm · HRV \(Int(event.hrv)) ms"
        case .resetCompleted:
            if let start = event.startHeartRate {
                return "Heart rate \(Int(start)) → \(Int(event.heartRate)) bpm"
            }
            return "\(Int(event.heartRate)) bpm"
        }
    }
}

/// Heart-rate line with a soft fill, the latest value marked, and the range labelled.
struct TrendChart: View {
    let values: [Double]
    let unit: String

    var body: some View {
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let range = max(hi - lo, 1)

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(Int(hi)) \(unit) high")
                Spacer()
                Text("\(Int(lo)) \(unit) low")
            }
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(Theme.tertiary)

            Canvas { context, size in
                guard values.count > 1 else { return }
                func point(_ i: Int) -> CGPoint {
                    let x = size.width * CGFloat(i) / CGFloat(values.count - 1)
                    let y = size.height * (1 - CGFloat((values[i] - lo) / range))
                    return CGPoint(x: x, y: y)
                }

                var line = Path()
                line.move(to: point(0))
                for i in 1..<values.count {
                    line.addLine(to: point(i))
                }

                var area = line
                area.addLine(to: CGPoint(x: size.width, y: size.height))
                area.addLine(to: CGPoint(x: 0, y: size.height))
                area.closeSubpath()
                context.fill(area, with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0)]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: size.height)
                ))

                context.stroke(line, with: .color(Color.white.opacity(0.85)),
                               style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                let last = point(values.count - 1)
                context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)),
                             with: .color(Color.white))
            }
            .accessibilityLabel("Heart rate today, between \(Int(lo)) and \(Int(hi)) \(unit)")
        }
    }
}
