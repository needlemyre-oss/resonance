
import SwiftUI
import Combine

@MainActor
final class AppModel: ObservableObject {

    // MARK: Navigation

    @Published var tab: AppTab = .today { didSet { syncTone() } }
    @Published var showReset = false { didSet { syncTone() } }
    @Published var showSettings = false
    @Published var watchPage = 0 { didSet { syncTone() } }

    // MARK: Preferences (saved)

    @Published var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Keys.onboarded) } }
    @Published var autoReset: Bool { didSet { defaults.set(autoReset, forKey: Keys.autoReset) } }
    @Published var toneEnabled: Bool {
        didSet {
            defaults.set(toneEnabled, forKey: Keys.tone)
            syncTone()
        }
    }
    @Published var dataSource: DataSource {
        didSet {
            defaults.set(dataSource.rawValue, forKey: Keys.source)
            monitor.use(dataSource)
        }
    }

    // MARK: Breathing pacer

    @Published var selectedProtocol: BreathingProtocol = .sigh
    @Published var isPacerRunning = true { didSet { syncTone() } }
    @Published private(set) var phase: BreathPhase = .inhale
    @Published private(set) var expansion: Double = 0.22
    @Published private(set) var phaseRemaining: Double = 4
    @Published private(set) var sessionBreaths = 0

    // MARK: Stress detection

    @Published private(set) var spikeActive = false
    @Published var showSpikeBanner = false

    // MARK: Pre-exam reset

    let resetCycleTarget = 5
    @Published var resetStep: ResetStep = .breathe { didSet { syncTone() } }
    @Published private(set) var resetCycles = 0
    @Published private(set) var resetHeartRates: [Double] = []
    @Published private(set) var resetStartHeartRate: Double = 0
    @Published var groundStep = 1
    @Published private(set) var resetsCompleted: Int

    // MARK: Engines

    let monitor: HeartMonitor
    let tone: BreathTone
    let log = HealthLog()

    private let defaults = UserDefaults.standard
    private let tickInterval = 0.05
    private var pacerTimer: AnyCancellable?
    private var monitorChanges: AnyCancellable?
    private var elapsedInStage = 0.0
    private var stageIndex = 0

    private enum Keys {
        static let onboarded = "resonance.onboarded"
        static let autoReset = "resonance.autoReset"
        static let tone = "resonance.tone"
        static let source = "resonance.source"
        static let resets = "resonance.resetsCompleted"
    }

    init() {
        monitor = HeartMonitor()
        tone = BreathTone.shared
        let saved = UserDefaults.standard
        hasOnboarded = saved.bool(forKey: Keys.onboarded)
        autoReset = saved.object(forKey: Keys.autoReset) as? Bool ?? true
        toneEnabled = saved.object(forKey: Keys.tone) as? Bool ?? true
        dataSource = DataSource(rawValue: saved.string(forKey: Keys.source) ?? "") ?? .demo
        resetsCompleted = saved.integer(forKey: Keys.resets)

        // Re-publish the monitor's changes so views only need to watch AppModel.
        monitorChanges = monitor.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
        monitor.onUpdate = { [weak self] in
            self?.handleReading()
        }
        pacerTimer = Timer.publish(every: tickInterval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tick()
            }

        if hasOnboarded {
            monitor.use(dataSource)
        }
    }

    var state: AutonomicState {
        .classify(heartRate: monitor.heartRate, hrv: monitor.hrv)
    }

    // MARK: Onboarding

    func finishOnboarding(with source: DataSource) {
        dataSource = source // starts the monitor
        withAnimation(.easeInOut(duration: 0.35)) {
            hasOnboarded = true
        }
    }

    // MARK: Readings and spike detection

    private func handleReading() {
        if showReset && resetStep != .summary {
            resetHeartRates.append(monitor.heartRate)
            if resetHeartRates.count > 240 {
                resetHeartRates.removeFirst(resetHeartRates.count - 240)
            }
        }
        if monitor.isFresh {
            log.recordReading(heartRate: monitor.heartRate, hrv: monitor.hrv, source: monitor.source)
        }
        evaluateSpike()
    }

    /// Fires once per spike episode; resets when the numbers come back down.
    private func evaluateSpike() {
        let isSpike = monitor.isFresh && state == .spike

        if isSpike && !spikeActive {
            spikeActive = true
            log.recordEvent(kind: .stressSpike, heartRate: monitor.heartRate, hrv: monitor.hrv, source: monitor.source)
            Haptics.shared.warning()
#if os(watchOS)
            if autoReset {
                selectedProtocol = .sigh
                resetPacer()
                isPacerRunning = true
                monitor.beginCalming()
                withAnimation { watchPage = 1 }
            }
#else
            if autoReset && !showReset {
                startReset()
            } else if !showReset {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    showSpikeBanner = true
                }
            }
#endif
        } else if !isSpike && spikeActive {
            spikeActive = false
            withAnimation(.easeInOut(duration: 0.3)) {
                showSpikeBanner = false
            }
        }
    }

    func simulateExamStress() {
        Haptics.shared.tap()
        monitor.simulateSpike()
    }

    // MARK: Pre-exam reset

    func startReset() {
        showSpikeBanner = false
        selectedProtocol = .sigh
        resetPacer()
        isPacerRunning = true
        resetCycles = 0
        groundStep = 1
        resetStep = .breathe
        resetStartHeartRate = monitor.heartRate
        resetHeartRates = [monitor.heartRate]
        monitor.beginCalming()
        showReset = true
    }

    func skipToGround() {
        withAnimation(.easeInOut(duration: 0.3)) {
            resetStep = .ground
        }
    }

    func advanceGround() {
        Haptics.shared.tap(intensity: 0.7, sharpness: 0.6)
        if groundStep < 5 {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                groundStep += 1
            }
        } else {
            completeReset()
        }
    }

    private func completeReset() {
        resetsCompleted += 1
        defaults.set(resetsCompleted, forKey: Keys.resets)
        log.recordEvent(
            kind: .resetCompleted,
            heartRate: monitor.heartRate,
            startHeartRate: resetStartHeartRate,
            hrv: monitor.hrv,
            source: monitor.source
        )
        Haptics.shared.success()
        withAnimation(.easeInOut(duration: 0.35)) {
            resetStep = .summary
        }
    }

    func closeReset() {
        showReset = false
        resetStep = .breathe
    }

    // MARK: Breathing pacer

    /// Only run (and buzz) while a breathing screen is on screen.
    private var pacerVisible: Bool {
#if os(watchOS)
        return watchPage == 1
#else
        if showReset { return resetStep == .breathe }
        return tab == .breathe
#endif
    }

    func selectProtocol(_ proto: BreathingProtocol) {
        selectedProtocol = proto
        resetPacer()
    }

    func resetPacer() {
        stageIndex = 0
        elapsedInStage = 0
        phase = .inhale
        expansion = 0.22
        phaseRemaining = selectedProtocol.stages[0]
    }

    private func tick() {
        guard isPacerRunning, pacerVisible else { return }

        let stages = selectedProtocol.stages
        elapsedInStage += tickInterval
        let duration = max(0.1, stages[stageIndex])
        let progress = min(1, elapsedInStage / duration)
        phaseRemaining = max(0, duration - elapsedInStage)

        switch stageIndex {
        case 0:
            phase = .inhale
            expansion = 0.22 + 0.78 * progress
        case 1:
            phase = .hold
            expansion = 1
        case 2:
            phase = .exhale
            expansion = 1 - 0.78 * progress
        default:
            phase = .rest
            expansion = 0.22
        }

        if toneEnabled {
            tone.update(expansion: expansion)
        }

        if elapsedInStage >= duration {
            elapsedInStage = 0
            advanceStage(stages: stages)
        }
    }

    /// Next non-empty stage (e.g. coherent breathing has no holds).
    private func advanceStage(stages: [Double]) {
        for _ in 0..<4 {
            stageIndex = (stageIndex + 1) % 4
            if stageIndex == 0 {
                completeCycle()
            }
            if stages[stageIndex] > 0 {
                Haptics.shared.breathCue()
                break
            }
        }
    }

    private func completeCycle() {
        sessionBreaths += 1
        if showReset && resetStep == .breathe {
            resetCycles += 1
            if resetCycles >= resetCycleTarget {
                skipToGround()
            }
        }
    }

    private func syncTone() {
        let shouldPlay = toneEnabled && isPacerRunning && pacerVisible
        if shouldPlay && !tone.isPlaying {
            tone.start()
            tone.update(expansion: expansion)
        } else if !shouldPlay && tone.isPlaying {
            tone.stop()
        }
    }
}
