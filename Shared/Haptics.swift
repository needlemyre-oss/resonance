import Foundation
#if canImport(CoreHaptics) && !os(watchOS)
import CoreHaptics
#endif
#if os(watchOS)
import WatchKit
#endif

@MainActor
final class Haptics {
    static let shared = Haptics()

#if canImport(CoreHaptics) && !os(watchOS)
    private let engine: CHHapticEngine?
#endif

    private init() {
#if canImport(CoreHaptics) && !os(watchOS)
        engine = Haptics.makeEngine()
#endif
    }

#if canImport(CoreHaptics) && !os(watchOS)
    /// Built outside the main actor so the reset handler (called on a background thread)
    /// isn't treated as main-actor code.
    nonisolated private static func makeEngine() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return nil }
        engine.resetHandler = { [weak engine] in
            try? engine?.start()
        }
        try? engine.start()
        return engine
    }
#endif

    func tap(intensity: Float = 0.6, sharpness: Float = 0.5) {
#if os(watchOS)
        WKInterfaceDevice.current().play(.click)
#elseif canImport(CoreHaptics)
        play(intensity: intensity, sharpness: sharpness)
#endif
    }

    func breathCue() {
#if os(watchOS)
        WKInterfaceDevice.current().play(.directionUp)
#elseif canImport(CoreHaptics)
        play(intensity: 0.45, sharpness: 0.3)
#endif
    }

    func warning() {
#if os(watchOS)
        WKInterfaceDevice.current().play(.notification)
#elseif canImport(CoreHaptics)
        play(intensity: 1.0, sharpness: 0.9)
#endif
    }

    func success() {
#if os(watchOS)
        WKInterfaceDevice.current().play(.success)
#elseif canImport(CoreHaptics)
        play(intensity: 0.8, sharpness: 0.6)
#endif
    }

#if canImport(CoreHaptics) && !os(watchOS)
    private func play(intensity: Float, sharpness: Float) {
        guard let engine else { return }
        let i = CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity)
        let s = CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
        let event = CHHapticEvent(eventType: .hapticTransient, parameters: [i, s], relativeTime: 0)
        if let pattern = try? CHHapticPattern(events: [event], parameters: []),
           let player = try? engine.makePlayer(with: pattern) {
            try? player.start(atTime: CHHapticTimeImmediate)
        }
    }
#endif
}
