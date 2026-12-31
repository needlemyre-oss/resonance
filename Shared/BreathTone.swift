import Foundation
import AVFoundation
import Combine
import Synchronization

/// Values the UI sets and the audio thread reads. Atomics, so no locks or data races.
final class ToneParameters: Sendable {
    private let frequency = Atomic<UInt64>(196.0.bitPattern)
    private let gain = Atomic<UInt64>(0.0.bitPattern)

    func set(frequency f: Double, gain g: Double) {
        frequency.store(f.bitPattern, ordering: .relaxed)
        gain.store(g.bitPattern, ordering: .relaxed)
    }

    var currentFrequency: Double { Double(bitPattern: frequency.load(ordering: .relaxed)) }
    var currentGain: Double { Double(bitPattern: gain.load(ordering: .relaxed)) }
}

/// Oscillator state. Only ever touched by the audio render thread.
final class ToneRenderState: @unchecked Sendable {
    var phaseL = 0.0
    var phaseR = 0.0
    var frequency = 196.0
    var gain = 0.0
}

/// A soft stereo tone whose pitch follows the breath: it rises as you breathe in
/// and falls as you breathe out, so you can follow the pacer with your eyes closed.
@MainActor
final class BreathTone: ObservableObject {
    static let shared = BreathTone()

    @Published private(set) var isPlaying = false

    private let params = ToneParameters()
    private var engine: AVAudioEngine?
    private var stopTask: Task<Void, Never>?

    /// Low end (lungs empty) and high end (lungs full): G3 up to D4, a perfect fifth.
    private let lowFrequency = 196.0
    private let highFrequency = 293.66
    private let level = 0.12

    func start() {
#if os(watchOS)
        return
#else
        stopTask?.cancel()
        if isPlaying { return }
        if engine != nil {
            // Restarted while still fading out: keep the running engine.
            isPlaying = true
            return
        }

#if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
#endif

        let engine = AVAudioEngine()
        let sampleRate = engine.outputNode.outputFormat(forBus: 0).sampleRate > 0
            ? engine.outputNode.outputFormat(forBus: 0).sampleRate
            : 44_100.0

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else { return }
        let source = BreathTone.makeSourceNode(params: params, format: format, sampleRate: sampleRate)
        engine.attach(source)

        do {
            try engine.connectNode(source, to: engine.mainMixerNode, format: format)
            try engine.start()
            self.engine = engine
            isPlaying = true
        } catch {
            engine.stop()
            isPlaying = false
        }
#endif
    }

    /// Fades out, then stops the engine.
    func stop() {
        guard isPlaying else { return }
        params.set(frequency: params.currentFrequency, gain: 0)
        isPlaying = false
        stopTask?.cancel()
        stopTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, !Task.isCancelled, !self.isPlaying else { return }
            self.engine?.stop()
            self.engine = nil
        }
    }

    /// expansion: 0 = lungs empty, 1 = lungs full.
    func update(expansion: Double) {
        guard isPlaying else { return }
        let e = min(max(expansion, 0), 1)
        params.set(frequency: lowFrequency + (highFrequency - lowFrequency) * e, gain: level)
    }

    /// Built outside the main actor: the render block runs on the real-time audio thread.
    nonisolated private static func makeSourceNode(params: ToneParameters, format: AVAudioFormat, sampleRate: Double) -> AVAudioSourceNode {
        let state = ToneRenderState()
        let beat = 4.0 // small left/right offset gives the tone a gentle movement
        let twoPi = 2.0 * Double.pi
        let smoothing = 0.0006 // ~40 ms glide, so pitch changes never click

        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let targetFrequency = params.currentFrequency
            let targetGain = params.currentGain

            for frame in 0..<Int(frameCount) {
                state.frequency += (targetFrequency - state.frequency) * smoothing
                state.gain += (targetGain - state.gain) * smoothing
                state.phaseL += twoPi * state.frequency / sampleRate
                state.phaseR += twoPi * (state.frequency + beat) / sampleRate
                if state.phaseL > twoPi { state.phaseL -= twoPi }
                if state.phaseR > twoPi { state.phaseR -= twoPi }

                let left = Float(sin(state.phaseL) * state.gain)
                let right = Float(sin(state.phaseR) * state.gain)

                if buffers.count >= 2 {
                    buffers[0].mData?.assumingMemoryBound(to: Float.self)[frame] = left
                    buffers[1].mData?.assumingMemoryBound(to: Float.self)[frame] = right
                } else if let mono = buffers.first?.mData?.assumingMemoryBound(to: Float.self) {
                    mono[frame] = (left + right) * 0.5
                }
            }
            return noErr
        }
    }
}
