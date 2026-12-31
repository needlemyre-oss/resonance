import Foundation
import HealthKit
import Combine

/// A study session on Apple Watch. It runs a "Mind and Body" workout session only to get
/// heart rate every few seconds (normally the watch samples it every few minutes).
/// The workout is discarded at the end, so nothing is saved to the user's Activity.
@MainActor
final class StudySession: NSObject, ObservableObject {
    @Published private(set) var isRunning = false

    var onHeartRate: ((Double) -> Void)?

    private let store: HKHealthStore
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    init(store: HKHealthStore) {
        self.store = store
        super.init()
    }

    func start() {
        guard !isRunning else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .mindAndBody
        configuration.locationType = .indoor

        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            session.delegate = self
            builder.delegate = self

            let start = Date()
            session.startActivity(with: start)
            StudySession.beginCollection(builder, at: start)

            self.session = session
            self.builder = builder
            isRunning = true
        } catch {
            isRunning = false
        }
    }

    /// Nonisolated so HealthKit's background completion isn't treated as main-actor code.
    nonisolated private static func beginCollection(_ builder: HKLiveWorkoutBuilder, at start: Date) {
        builder.beginCollection(withStart: start) { _, _ in }
    }

    func stop() {
        session?.end()
        builder?.discardWorkout()
        session = nil
        builder = nil
        isRunning = false
    }
}

extension StudySession: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    // HealthKit calls these on a background queue, so they're nonisolated and hop to the main actor.

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        if toState == .ended || toState == .stopped {
            Task { @MainActor in
                self.isRunning = false
            }
        }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in
            self.isRunning = false
        }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let heartRateType = HKQuantityType(.heartRate)
        guard collectedTypes.contains(heartRateType),
              let quantity = workoutBuilder.statistics(for: heartRateType)?.mostRecentQuantity() else { return }
        let bpm = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        Task { @MainActor in
            self.onHeartRate?(bpm)
        }
    }
}
