import Foundation
import Combine
#if canImport(HealthKit)
import HealthKit
#endif

/// Heart rate and HRV from Apple Health, or from a built-in simulation (demo mode)
/// so the app works fully offline and without an Apple Watch.
@MainActor
final class HeartMonitor: ObservableObject {
    @Published private(set) var heartRate: Double = 72
    @Published private(set) var hrv: Double = 62
    @Published private(set) var history: [Double] = []
    @Published private(set) var lastUpdate: Date = .distantPast
    @Published private(set) var source: DataSource = .demo
    @Published private(set) var status: String = ""
    @Published private(set) var hasLiveData = false

    /// Called on the main actor whenever a new reading arrives.
    var onUpdate: (() -> Void)?

    /// A reading counts for stress detection only if it's recent.
    var isFresh: Bool { Date().timeIntervalSince(lastUpdate) < 10 * 60 }

    // Demo simulation
    private var demoTimer: AnyCancellable?
    private var demoTargetHR = 72.0
    private var demoTargetHRV = 62.0
    private var demoRate = 0.15

#if canImport(HealthKit)
    let healthStore = HKHealthStore()
    private var queries: [HKQuery] = []
    private var lastHRDate: Date = .distantPast
    private var lastHRVDate: Date = .distantPast
#endif

#if os(watchOS)
    private var studySessionChanges: AnyCancellable?

    lazy var studySession: StudySession = {
        let session = StudySession(store: healthStore)
        session.onHeartRate = { [weak self] bpm in
            self?.ingestLiveHeartRate(bpm)
        }
        // Re-publish so views showing "Start / End study session" update.
        studySessionChanges = session.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
        return session
    }()
#endif

    // MARK: Source switching

    func use(_ newSource: DataSource) {
        stopAll()
        source = newSource
        history = []
        hasLiveData = false
        switch newSource {
        case .demo: startDemo()
        case .health: startHealth()
        }
    }

    private func stopAll() {
        demoTimer = nil
#if os(watchOS)
        if studySession.isRunning {
            studySession.stop()
        }
#endif
#if canImport(HealthKit)
        for query in queries { healthStore.stop(query) }
        queries = []
        lastHRDate = .distantPast
        lastHRVDate = .distantPast
#endif
    }

    private func record(_ bpm: Double) {
        history.append(bpm)
        if history.count > 40 {
            history.removeFirst(history.count - 40)
        }
    }

    // MARK: Demo

    private func startDemo() {
        status = "Demo data"
        heartRate = 72
        hrv = 62
        demoTargetHR = 72
        demoTargetHRV = 62
        demoRate = 0.15
        demoTimer = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.stepDemo()
            }
        stepDemo()
    }

    private func stepDemo() {
        heartRate += (demoTargetHR - heartRate) * demoRate + Double.random(in: -0.8...0.8)
        hrv += (demoTargetHRV - hrv) * demoRate + Double.random(in: -0.6...0.6)
        heartRate = max(45, heartRate)
        hrv = max(10, hrv)
        record(heartRate)
        lastUpdate = Date()
        onUpdate?()
    }

    /// Demo only: heart rate climbs and HRV drops, like sitting down in an exam hall.
    func simulateSpike() {
        guard source == .demo else { return }
        demoTargetHR = 118
        demoTargetHRV = 26
        demoRate = 0.25
    }

    /// Demo only: called when a reset starts, so the numbers settle the way slow breathing tends to.
    func beginCalming() {
        guard source == .demo else { return }
        demoTargetHR = 76
        demoTargetHRV = 58
        demoRate = 0.05
    }

    // MARK: Apple Health

    private func startHealth() {
#if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            status = "Apple Health isn't available on this device"
            return
        }
        status = "Connecting to Apple Health…"

        let read: Set<HKObjectType> = [
            HKQuantityType(.heartRate),
            HKQuantityType(.heartRateVariabilitySDNN)
        ]
#if os(watchOS)
        let share: Set<HKSampleType> = [HKObjectType.workoutType()]
#else
        let share: Set<HKSampleType> = []
#endif

        Task {
            do {
                try await healthStore.requestAuthorization(toShare: share, read: read)
                self.authorizationFinished(granted: true)
            } catch {
                self.authorizationFinished(granted: false)
            }
        }
#else
        status = "Apple Health isn't available on this device"
#endif
    }

#if canImport(HealthKit)
    private func authorizationFinished(granted: Bool) {
        guard source == .health else { return }
        guard granted else {
            status = "Allow Health access in Settings"
            return
        }
        status = "Waiting for Apple Watch readings"

        let hrQuery = HeartMonitor.makeQuery(heartRate: true) { [weak self] readings in
            guard let monitor = self else { return }
            Task { @MainActor in
                monitor.ingestHeartRate(readings)
            }
        }
        let hrvQuery = HeartMonitor.makeQuery(heartRate: false) { [weak self] readings in
            guard let monitor = self else { return }
            Task { @MainActor in
                monitor.ingestHRV(readings)
            }
        }
        healthStore.execute(hrQuery)
        healthStore.execute(hrvQuery)
        queries = [hrQuery, hrvQuery]
    }

    /// Built outside the main actor: HealthKit calls these handlers on a background queue.
    nonisolated private static func makeQuery(
        heartRate: Bool,
        onReadings: @escaping @Sendable ([Reading]) -> Void
    ) -> HKAnchoredObjectQuery {
        let identifier: HKQuantityTypeIdentifier = heartRate ? .heartRate : .heartRateVariabilitySDNN
        let type = HKQuantityType(identifier)
        let predicate = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-86_400), end: nil)

        let handler: @Sendable (HKAnchoredObjectQuery, [HKSample]?, [HKDeletedObject]?, HKQueryAnchor?, Error?) -> Void = { _, samples, _, _, _ in
            let unit = heartRate
                ? HKUnit.count().unitDivided(by: .minute())
                : HKUnit.secondUnit(with: .milli)
            let readings = (samples as? [HKQuantitySample] ?? [])
                .sorted { $0.endDate < $1.endDate }
                .map { Reading(date: $0.endDate, value: $0.quantity.doubleValue(for: unit)) }
            if !readings.isEmpty {
                onReadings(readings)
            }
        }

        let query = HKAnchoredObjectQuery(type: type, predicate: predicate, anchor: nil, limit: HKObjectQueryNoLimit, resultsHandler: handler)
        query.updateHandler = handler
        return query
    }

    private func ingestHeartRate(_ readings: [Reading]) {
        guard source == .health else { return }
        var changed = false
        for reading in readings where reading.date > lastHRDate {
            lastHRDate = reading.date
            heartRate = reading.value
            record(reading.value)
            changed = true
        }
        guard changed else { return }
        lastUpdate = max(lastHRDate, lastHRVDate)
        hasLiveData = true
        status = "Live from Apple Health"
        onUpdate?()
    }

    private func ingestHRV(_ readings: [Reading]) {
        guard source == .health, let latest = readings.last, latest.date > lastHRVDate else { return }
        lastHRVDate = latest.date
        hrv = latest.value
        lastUpdate = max(lastHRDate, lastHRVDate)
        hasLiveData = true
        status = "Live from Apple Health"
        onUpdate?()
    }

    /// Live heart rate from a watch study session (every few seconds).
    func ingestLiveHeartRate(_ bpm: Double) {
        guard source == .health else { return }
        heartRate = bpm
        record(bpm)
        lastHRDate = Date()
        lastUpdate = lastHRDate
        hasLiveData = true
        status = "Live heart rate"
        onUpdate?()
    }
#endif
}

struct Reading: Sendable {
    let date: Date
    let value: Double
}
