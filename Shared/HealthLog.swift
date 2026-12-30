import Foundation
import Combine

/// One heart-rate and HRV sample. Kept at most once a minute.
struct ReadingRecord: Codable, Identifiable, Sendable {
    var id: Date { date }
    let date: Date
    let heartRate: Double
    let hrv: Double
    /// "Apple Health" or "Demo data", so a shared summary is never mistaken for real readings.
    let source: String
}

/// A stress spike, or a reset that was completed.
struct EventRecord: Codable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable {
        case stressSpike
        case resetCompleted
    }

    let id: UUID
    let date: Date
    let kind: Kind
    /// Heart rate when the spike started, or when the reset finished.
    let heartRate: Double
    /// Heart rate when a reset began. Nil for spikes.
    let startHeartRate: Double?
    let hrv: Double
    let source: String

    var title: String {
        switch kind {
        case .stressSpike: return "Stress spike"
        case .resetCompleted: return "Reset completed"
        }
    }
}

/// Everything Resonance remembers, kept on this device only in a readable JSON file.
/// Nothing leaves the phone unless the user shares a summary.
@MainActor
final class HealthLog: ObservableObject {
    @Published private(set) var readings: [ReadingRecord] = []
    @Published private(set) var events: [EventRecord] = []

    private let retention: TimeInterval = 90 * 24 * 60 * 60
    private let minimumReadingGap: TimeInterval = 60
    private let fileURL: URL

    private struct Store: Codable {
        var readings: [ReadingRecord]
        var events: [EventRecord]
    }

    init() {
        let folder = (try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? FileManager.default.temporaryDirectory
        fileURL = folder.appendingPathComponent("resonance-log.json")
        load()
    }

    // MARK: Recording

    func recordReading(heartRate: Double, hrv: Double, source: DataSource) {
        if let last = readings.last, Date().timeIntervalSince(last.date) < minimumReadingGap {
            return
        }
        readings.append(ReadingRecord(date: Date(), heartRate: heartRate, hrv: hrv, source: source.label))
        save()
    }

    func recordEvent(kind: EventRecord.Kind, heartRate: Double, startHeartRate: Double? = nil, hrv: Double, source: DataSource) {
        events.append(EventRecord(
            id: UUID(),
            date: Date(),
            kind: kind,
            heartRate: heartRate,
            startHeartRate: startHeartRate,
            hrv: hrv,
            source: source.label
        ))
        save()
    }

    // MARK: Queries

    func readings(since start: Date) -> [ReadingRecord] {
        readings.filter { $0.date >= start }
    }

    func events(since start: Date) -> [EventRecord] {
        events.filter { $0.date >= start }.sorted { $0.date > $1.date }
    }

    // MARK: Shareable summary

    /// Plain-text summary for a doctor, counsellor or family member. Written to be read without the app.
    func summaryText(days: Int = 7) -> String {
        let start = Date().addingTimeInterval(-Double(days) * 24 * 60 * 60)
        let recent = readings(since: start)
        let recentEvents = events(since: start)
        let spikes = recentEvents.filter { $0.kind == .stressSpike }
        let resets = recentEvents.filter { $0.kind == .resetCompleted }

        var lines: [String] = []
        lines.append("Resonance summary, last \(days) days")
        lines.append("Created on \(Date().formatted(date: .abbreviated, time: .shortened)) from the phone's own records.")
        lines.append("")

        if recent.isEmpty {
            lines.append("No heart-rate readings in this period.")
        } else {
            let hrs = recent.map(\.heartRate)
            let hrvs = recent.map(\.hrv)
            lines.append("Heart rate: average \(Int(average(hrs))) bpm, range \(Int(hrs.min() ?? 0))–\(Int(hrs.max() ?? 0)) bpm")
            lines.append("HRV: average \(Int(average(hrvs))) ms, range \(Int(hrvs.min() ?? 0))–\(Int(hrvs.max() ?? 0)) ms")
        }
        lines.append("Stress spikes: \(spikes.count)")
        lines.append("Resets completed: \(resets.count)")
        let drops = resets.compactMap { event -> Double? in
            guard let start = event.startHeartRate else { return nil }
            return start - event.heartRate
        }
        if !drops.isEmpty {
            lines.append("Average heart-rate change during a reset: \(Int(average(drops))) bpm lower")
        }

        let sources = Set(recent.map(\.source) + recentEvents.map(\.source)).sorted()
        if !sources.isEmpty {
            lines.append("Data source: \(sources.joined(separator: ", "))")
        }

        if !recentEvents.isEmpty {
            lines.append("")
            lines.append("Timeline")
            for event in recentEvents {
                let when = event.date.formatted(date: .abbreviated, time: .shortened)
                var detail = "\(Int(event.heartRate)) bpm, HRV \(Int(event.hrv)) ms"
                if let start = event.startHeartRate {
                    detail = "\(Int(start)) → \(Int(event.heartRate)) bpm"
                }
                lines.append("• \(when): \(event.title), \(detail)")
            }
        }

        lines.append("")
        lines.append("Resonance is a wellbeing tool, not a medical device. It does not diagnose or treat any condition.")
        return lines.joined(separator: "\n")
    }

    private func average(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    // MARK: Storage

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let store = try? JSONDecoder().decode(Store.self, from: data) else { return }
        readings = store.readings
        events = store.events
    }

    private func save() {
        let cutoff = Date().addingTimeInterval(-retention)
        readings.removeAll { $0.date < cutoff }
        events.removeAll { $0.date < cutoff }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(Store(readings: readings, events: events)) else { return }
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

extension DataSource {
    /// Name used in records and in shared summaries.
    var label: String {
        switch self {
        case .health: return "Apple Health"
        case .demo: return "Demo data"
        }
    }
}
