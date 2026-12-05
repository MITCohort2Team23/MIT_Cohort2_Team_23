//
//  RaceAudioEngine.swift
//  f1
//
//  Native AVAudioEngine + AVSpeechSynthesizer racing audio & Race Engineer radio.
//  Synthesizes multi-harmonic F1 engine sound, gear-shift transients, pulsed
//  pit-stop wheel-gun bursts, and single-announcement Race Engineer callouts.
//

import AVFoundation
import Foundation

@MainActor
@Observable
final class RaceAudioEngine: NSObject, AVSpeechSynthesizerDelegate {

    // MARK: - User Controls
    var isEngineEnabled: Bool = true {
        didSet { updateGain() }
    }
    var isEngineerEnabled: Bool = true
    var engineVolume: Float = 0.35 {
        didSet { updateGain() }
    }
    var engineerVolume: Float = 0.85

    // MARK: - Audio Engine State
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var isRunning = false
    private var isPaused = false

    // Shared synthesis parameters (written on MainActor, read on audio thread)
    private nonisolated(unsafe) var targetRPM: Float = 0.15
    private nonisolated(unsafe) var currentRPM: Float = 0.15
    private nonisolated(unsafe) var targetGain: Float = 0.0
    private nonisolated(unsafe) var wheelGunActive: Bool = false
    private nonisolated(unsafe) var wheelGunSamplePos: Int = 0
    private nonisolated(unsafe) var shiftTransientEnv: Float = 0.0
    private nonisolated(unsafe) var phase1: Float = 0
    private nonisolated(unsafe) var gunPhase: Float = 0
    private nonisolated(unsafe) var noiseSeed: UInt32 = 0x12345678
    private nonisolated(unsafe) var sampleRateFloat: Float = 44100.0

    // Gear & pit-gun state
    private var currentGear: Int = 1
    private var lastGearShiftTime: TimeInterval = 0
    private var wasInPitBox: Bool = false

    // MARK: - Race Engineer Single-Announcement Controller
    private let synthesizer = AVSpeechSynthesizer()
    private var isCurrentlySpeaking = false
    private var pendingAnnouncement: (text: String, priority: Int)?
    private var lastEventTime: [String: TimeInterval] = [:]
    private var lastAnnouncedLap: Int = 0
    private var wasInPit: Bool = false
    private var announcedFinish: Bool = false
    private var announcedStart: Bool = false

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Continue silently if audio session cannot be activated
        }

        let engine = AVAudioEngine()
        let format = engine.outputNode.inputFormat(forBus: 0)
        let sampleRate = Float(format.sampleRate > 0 ? format.sampleRate : 44100)
        self.sampleRateFloat = sampleRate

        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)

            self.currentRPM += (self.targetRPM - self.currentRPM) * 0.025
            let baseFreq = 85.0 + self.currentRPM * 275.0
            let gain = self.targetGain

            for frame in 0..<Int(frameCount) {
                self.phase1 += (2.0 * Float.pi * baseFreq) / sampleRate
                if self.phase1 > 2.0 * Float.pi { self.phase1 -= 2.0 * Float.pi }

                // Multi-harmonic F1 V6-turbo-hybrid timbre
                let h1 = sinf(self.phase1) * 0.42
                let h2 = sinf(self.phase1 * 2.0) * 0.26
                let h3 = sinf(self.phase1 * 3.0) * 0.16
                let h4 = sinf(self.phase1 * 4.0) * 0.10
                let h5 = sinf(self.phase1 * 5.0) * 0.06

                // Subtle exhaust rasp
                self.noiseSeed = self.noiseSeed &* 1664525 &+ 1013904223
                let noise = (Float(self.noiseSeed & 0xFFFF) / 32768.0 - 1.0) * 0.08 * self.currentRPM

                // Brief ignition-cut dip during gear shift (preserved)
                let shiftCut = 1.0 - self.shiftTransientEnv * 0.45
                var sample = (h1 + h2 + h3 + h4 + h5 + noise) * gain * shiftCut

                // Crisp gear-shift transient (preserved)
                if self.shiftTransientEnv > 0.001 {
                    sample += (noise * 2.2 + sinf(self.phase1 * 1.5) * 0.25) * self.shiftTransientEnv * gain * 1.4
                    self.shiftTransientEnv *= 0.9965
                }

                // Event-driven pulsed pit-stop wheel-gun sequence (4 bursts while in pit box)
                if self.wheelGunActive {
                    let sec = Float(self.wheelGunSamplePos) / self.sampleRateFloat
                    self.wheelGunSamplePos += 1
                    let inBurst = (sec >= 0.20 && sec <= 0.38)
                        || (sec >= 0.58 && sec <= 0.76)
                        || (sec >= 0.98 && sec <= 1.16)
                        || (sec >= 1.38 && sec <= 1.56)
                    if inBurst {
                        self.gunPhase += (2.0 * Float.pi * 620.0) / sampleRate
                        if self.gunPhase > 2.0 * Float.pi { self.gunPhase -= 2.0 * Float.pi }
                        let gunWave = sinf(self.gunPhase) * 0.55 + sinf(self.gunPhase * 1.9) * 0.45
                        sample += (gunWave + noise * 2.0) * 0.28 * max(gain, 0.14)
                    }
                }

                for buffer in ablPointer {
                    let buf = buffer.mData?.assumingMemoryBound(to: Float.self)
                    buf?[frame] = sample
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        do {
            try engine.start()
            self.audioEngine = engine
            self.sourceNode = node
            self.isRunning = true
            updateGain()
        } catch {
            // Audio engine unavailable
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isCurrentlySpeaking = false
        pendingAnnouncement = nil
        audioEngine?.stop()
        audioEngine = nil
        sourceNode = nil
        isRunning = false
    }

    func resetRaceState() {
        lastEventTime.removeAll()
        lastAnnouncedLap = 0
        wasInPit = false
        wasInPitBox = false
        announcedFinish = false
        announcedStart = false
        currentGear = 1
        shiftTransientEnv = 0
        wheelGunActive = false
        wheelGunSamplePos = 0
        pendingAnnouncement = nil
        isCurrentlySpeaking = false
        synthesizer.stopSpeaking(at: .immediate)
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        updateGain()
        if paused {
            wheelGunActive = false
            audioEngine?.pause()
            if synthesizer.isSpeaking {
                synthesizer.pauseSpeaking(at: .word)
            }
        } else {
            if let engine = audioEngine, !engine.isRunning {
                try? engine.start()
            }
            if synthesizer.isPaused && isEngineerEnabled {
                synthesizer.continueSpeaking()
            }
        }
    }

    // MARK: - Per-Frame Update

    func update(state: RaceState, isLightsOut: Bool, isFinished: Bool, mode: SimulationViewMode) {
        if isPaused != state.isPaused {
            setPaused(state.isPaused)
        } else {
            updateGain()
        }

        let now = Date.timeIntervalSinceReferenceDate
        let normSpeed = max(0.0, min(1.0, Float(state.userSpeedKmh) / 320.0))
        let newGear = max(1, min(8, Int(normSpeed * 7.5) + 1))

        if !state.isPaused && newGear != currentGear && (now - lastGearShiftTime) > 0.18 {
            currentGear = newGear
            lastGearShiftTime = now
            shiftTransientEnv = 1.0
        }

        let gearProgress = (normSpeed * 7.0).truncatingRemainder(dividingBy: 1.0)
        targetRPM = state.isPaused ? 0.10 : (0.16 + normSpeed * 0.56 + gearProgress * 0.28)

        // Event-driven wheel-gun sequence triggered when entering the pit box
        if state.isUserInPitBox && !state.isPaused {
            if !wasInPitBox {
                wheelGunSamplePos = 0
            }
            wheelGunActive = true
        } else {
            wheelGunActive = false
        }
        wasInPitBox = state.isUserInPitBox

        guard !state.isPaused, isEngineerEnabled else {
            return
        }

        // 1. Race Start (Priority 3)
        if isLightsOut && !announcedStart {
            announcedStart = true
            enqueue("Lights out and away we go. Keep it clean into Sainte Devote.", key: "start", priority: 3, now: now, cooldown: 30)
        }

        // 2. Pit Entry & Exit (Priority 3)
        if state.isPittingUser && !wasInPit {
            enqueue("Box this lap. Watch your pit lane speed.", key: "pit_in", priority: 3, now: now, cooldown: 15)
        }
        if !state.isPittingUser && wasInPit && state.userPitsCompleted > 0 {
            enqueue("Tyre change complete. You're clear to rejoin.", key: "pit_out", priority: 3, now: now, cooldown: 12)
        }
        wasInPit = state.isPittingUser

        // 3. Lap & Final Lap (Priority 2 / 1)
        if state.currentLap > lastAnnouncedLap && state.currentLap > 1 {
            lastAnnouncedLap = state.currentLap
            if state.currentLap == state.totalLaps {
                enqueue("Final lap. Bring it home.", key: "final_lap", priority: 2, now: now, cooldown: 30)
            } else if mode == .engineer {
                let gap = String(format: "%.1f", abs(state.gapSeconds))
                if state.userPosition == 1 {
                    enqueue("Lap \(state.currentLap). You lead by \(gap) seconds.", key: "lap_status", priority: 1, now: now, cooldown: 18)
                } else {
                    enqueue("Lap \(state.currentLap). Gap to leader is \(gap) seconds.", key: "lap_status", priority: 1, now: now, cooldown: 18)
                }
            }
        }

        // 4. Race Finish (Priority 4)
        if isFinished && !announcedFinish {
            announcedFinish = true
            let posText = state.userPosition == 1 ? "P1! Great win in Monaco." : "Chequered flag. P\(state.userPosition)."
            enqueue(posText, key: "finish", priority: 4, now: now, cooldown: 60)
        }
    }

    // MARK: - Single-Announcement Controller

    private func enqueue(_ text: String, key: String, priority: Int, now: TimeInterval, cooldown: TimeInterval) {
        if let prev = lastEventTime[key], now - prev < cooldown {
            return
        }
        lastEventTime[key] = now

        if isCurrentlySpeaking {
            if let existing = pendingAnnouncement {
                if priority >= existing.priority {
                    pendingAnnouncement = (text, priority)
                }
            } else {
                pendingAnnouncement = (text, priority)
            }
            return
        }

        speakNow(text)
    }

    private func speakNow(_ text: String) {
        isCurrentlySpeaking = true
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-GB")
        utterance.rate = 0.52
        utterance.pitchMultiplier = 0.96
        utterance.volume = engineerVolume
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isCurrentlySpeaking = false
            if let next = self.pendingAnnouncement, !self.isPaused, self.isEngineerEnabled {
                self.pendingAnnouncement = nil
                self.speakNow(next.text)
            }
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isCurrentlySpeaking = false
        }
    }

    private func updateGain() {
        if !isRunning || isPaused || !isEngineEnabled {
            targetGain = 0.0
        } else {
            targetGain = max(0.0, min(0.45, engineVolume * 0.24))
        }
    }
}
