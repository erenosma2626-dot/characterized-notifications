import AVFoundation
import CNCore
import CNSpeech
import CoreAudio
import Foundation

/// Cümleyi üretir ve çalar. Ses motoru AirPods cihazına sabitlenir: bağlantı koparsa macOS sesi hoparlöre taşıyamaz.
public actor AirPodsSpeaker: Speaker {
    private let engine: EmaEngine
    private let synthesis = DispatchQueue(label: "cn.synthesis", qos: .userInitiated)
    private var playback: Playback?
    private var generation = 0
    private var seed: UInt64 = 0

    public init(engine: EmaEngine) { self.engine = engine }

    public func isReady() -> Bool { AudioRoute.current()?.isAirPods == true }

    public func speak(_ line: SpokenLine, character: CNCharacter, speed: Double) async -> Date? {
        await play(line.text, tone: line.tone, character: character, speed: speed, airPodsOnly: true)
    }

    /// Kullanıcı düğmeye basarak dinlemek istediğinde hoparlör de olur.
    public func preview(_ text: String, tone: Tone = .notr, character: CNCharacter, speed: Double) async {
        stop()
        _ = await play(text, tone: tone, character: character, speed: speed, airPodsOnly: false)
    }

    public func stop() {
        generation += 1
        playback?.stop()
        playback = nil
    }

    private func play(_ text: String, tone: Tone, character: CNCharacter, speed: Double, airPodsOnly: Bool) async -> Date? {
        generation += 1
        let mine = generation
        guard let route = AudioRoute.current(), route.isAirPods || !airPodsOnly else { return nil }
        guard let player = try? Playback(device: route.deviceId, rate: Double(engine.sampleRate)) else { return nil }
        playback?.stop()
        playback = player
        seed &+= 1
        let engine = engine, seed = seed, rate = speed * (character.speed[tone] ?? 1)
        let first: Date? = await withCheckedContinuation { done in
            synthesis.async {
                var started: Date?
                try? engine.synthesize(text, speed: rate, pitch: character.pitch, seed: seed) { samples in
                    guard player.append(samples) else { return false }
                    if started == nil { started = Date() }
                    return true
                }
                player.finish()
                done.resume(returning: started)
            }
        }
        if first != nil { await player.waitUntilDone() }
        if mine == generation { player.stop(); playback = nil }
        return first
    }
}

final class Playback: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private let lock = NSLock()
    private var pending = 0
    private var finished = false
    private var stopped = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var observer: NSObjectProtocol?

    init(device: AudioDeviceID, rate: Double) throws {
        format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        var id = device
        if let unit = engine.outputNode.audioUnit {
            AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &id, UInt32(MemoryLayout<AudioDeviceID>.size))
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        try engine.start()
        node.play()
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in self?.stop() }
    }

    func append(_ samples: [Float]) -> Bool {
        guard !samples.isEmpty, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return !lock.withLock { stopped } }
        buffer.frameLength = buffer.frameCapacity
        samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
        let ok = lock.withLock { () -> Bool in
            if stopped { return false }
            pending += 1
            return true
        }
        if ok { node.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in self?.played() } }
        return ok
    }

    func finish() { settle { finished = true } }
    private func played() { settle { pending -= 1 } }

    func stop() {
        let first = lock.withLock { () -> Bool in defer { stopped = true }; return !stopped }
        guard first else { return }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        // Düğüm durdurma, tamamlanma geri çağrılarını tetikler; kilit dışında ve ayrı kuyrukta yapılmalı
        DispatchQueue.global(qos: .userInteractive).async { self.node.stop(); self.engine.stop() }
        settle {}
    }

    func waitUntilDone() async {
        await withCheckedContinuation { c in
            let done = lock.withLock { () -> Bool in
                if isDone { return true }
                waiters.append(c)
                return false
            }
            if done { c.resume() }
        }
    }

    private var isDone: Bool { stopped || (finished && pending <= 0) }
    private func settle(_ change: () -> Void) {
        let ready = lock.withLock { () -> [CheckedContinuation<Void, Never>] in
            change()
            guard isDone else { return [] }
            defer { waiters = [] }
            return waiters
        }
        ready.forEach { $0.resume() }
    }
}
