import CNCore
import COrt
import Foundation

/// EMA Lightning'in Swift sürümü: metin → harf süreleri → kare planı → gizli ses → 48 kHz dalga.
/// Aşamalar ve sabitler özgün `ema_lightning/engine.py` ile aynıdır.
public final class EmaEngine: @unchecked Sendable {
    struct Config: Decodable { let vocab: [String]; let steps, latentDim, hop, sampleRate: Int }

    private let text, sound, decoder: OrtSession
    private let config: Config
    private let ids: [Character: Int64]
    private let lock = NSLock()
    public var sampleRate: Int { config.sampleRate }

    public init(models: URL, library: URL, threads: Int = 4) throws {
        try EngineError.check(cort_load(library.path))
        config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: models.appendingPathComponent("vocab.json")))
        ids = Dictionary(uniqueKeysWithValues: config.vocab.enumerated().filter { $0.element.count == 1 }.map { (Character($0.element), Int64($0.offset)) })
        text = try OrtSession(path: models.appendingPathComponent("text.onnx").path, threads: threads)
        sound = try OrtSession(path: models.appendingPathComponent("sound.onnx").path, threads: threads)
        decoder = try OrtSession(path: models.appendingPathComponent("decoder.onnx").path, threads: threads)
    }

    /// Metni parça parça üretir; her cümle hazır olunca `onChunk` çağrılır. `false` dönerse durur.
    public func synthesize(_ input: String, speed: Double = 1, pitch: Double = 1, seed: UInt64 = 0, onChunk: ([Float]) -> Bool) throws {
        lock.lock()
        defer { lock.unlock() }
        let pieces = Self.split(alphabet(SpeechNormalizer.normalize(input)))
        for (i, piece) in pieces.enumerated() {
            // Perde: önce ters oranda yavaş/hızlı üret, sonra yeniden örnekle. Süre değişmez, ses rengi değişir.
            var audio = try render(piece, speed: min(max(speed / pitch, 0.25), 4), seed: seed &+ UInt64(i))
            audio = Self.resample(audio, by: pitch)
            if i < pieces.count - 1 { audio += [Float](repeating: 0, count: sampleRate * 18 / 100) }
            if !onChunk(audio) { return }
        }
    }

    public func synthesize(_ input: String, speed: Double = 1, pitch: Double = 1, seed: UInt64 = 0) throws -> [Float] {
        var out: [Float] = []
        try synthesize(input, speed: speed, pitch: pitch, seed: seed) { out += $0; return true }
        return out
    }

    /// Modelin alfabesinde olmayan harfleri en yakınına indirger, kalanları boşluk yapar.
    func alphabet(_ s: String) -> String {
        var out = ""
        for ch in s {
            if ids[ch] != nil { out.append(ch); continue }
            let plain = String(ch).decomposedStringWithCompatibilityMapping.unicodeScalars.filter { !(0x300...0x36F).contains($0.value) }
            let kept = plain.map(Character.init)
            out += !kept.isEmpty && kept.allSatisfy({ ids[$0] != nil }) ? String(kept) : " "
        }
        return TurkishText.collapse(out)
    }

    /// Cümle sonlarından böler: ilk cümle daha erken hazır olur. Çok kısa parçalar komşusuyla kalır.
    static func split(_ s: String, minLetters: Int = 24, maxLetters: Int = 170) -> [String] {
        var out: [String] = [], current = ""
        for word in s.split(separator: " ") {
            if !current.isEmpty, current.count + word.count > maxLetters { out.append(current); current = "" }
            current += (current.isEmpty ? "" : " ") + word
            if let last = word.last, ".!?".contains(last), current.count >= minLetters { out.append(current); current = "" }
        }
        if !current.isEmpty {
            if current.count < minLetters, let last = out.popLast(), last.count + current.count < maxLetters { out.append(last + " " + current) }
            else { out.append(current) }
        }
        return out.filter { $0.contains(where: \.isLetter) }.map { p in
            let t = p.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-"))
            return ".!?".contains(t.last ?? " ") ? t : t + "."
        }
    }

    private func render(_ piece: String, speed: Double, seed: UInt64) throws -> [Float] {
        let chars = Array(piece), L = chars.count
        var word = [Int](repeating: 0, count: L), start = [Int](repeating: 0, count: L), w = 0, s = 0
        for i in 0..<L {
            if i > 0, chars[i] != " ", chars[i - 1] == " " { w += 1; s = i }
            word[i] = w
            start[i] = s
        }
        let encoded = try text.run([("ids", .int(chars.map { ids[$0] ?? 1 }), [1, L])], outputs: ["h", "dur"])
        let dur = encoded[1].values.map { $0 / Float(speed) }
        var perWord = [Float](repeating: 0, count: w + 1)
        for i in 0..<L { perWord[word[i]] += dur[i] }
        var frameWord: [Int64] = [], framePos: [Float] = []
        for (index, d) in perWord.enumerated() {
            let n = Int(min(max(d.rounded(.toNearestOrEven), 1), 250))
            for k in 0..<n { frameWord.append(Int64(index)); framePos.append(Float(Double(k) / Double(n))) }
        }
        let T = frameWord.count, D = config.latentDim
        var rng = Gaussian(seed: seed)
        let latents = try sound.run([
            ("h", .float(encoded[0].values), encoded[0].shape), ("dur", .float(dur), [1, L]),
            ("cw", .int(word.map(Int64.init)), [1, L]), ("wstart", .int(start.map(Int64.init)), [1, L]),
            ("fw", .int(frameWord), [1, T]), ("fp", .float(framePos), [1, T]),
            ("noise", .float((0..<config.steps * T * D).map { _ in rng.next() }), [1, config.steps, T, D]),
        ], outputs: ["latents"])[0].values
        var z = [Float](repeating: 0, count: T * D)
        for t in 0..<T { for d in 0..<D { z[d * T + t] = latents[t * D + d] } }
        return try decoder.run([("z", .float(z), [1, D, T])], outputs: ["audio"])[0].values
    }

    static func resample(_ x: [Float], by ratio: Double) -> [Float] {
        guard abs(ratio - 1) > 0.001, x.count > 4 else { return x }
        return (0..<Int(Double(x.count - 3) / ratio)).map { i in
            let p = Double(i) * ratio, k = Int(p), f = Float(p - Double(k))
            let a = x[max(k - 1, 0)], b = x[k], c = x[k + 1], d = x[k + 2]
            return b + 0.5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))
        }
    }
}

/// Tohumlu normal dağılım: aynı tohum her zaman aynı sesi verir.
struct Gaussian {
    private var state: UInt64
    private var spare: Float?
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    private mutating func uniform() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return (Double((z ^ (z >> 31)) >> 11) + 0.5) / 9007199254740992.0
    }
    mutating func next() -> Float {
        if let s = spare { spare = nil; return s }
        let r = (-2 * log(uniform())).squareRoot(), a = 2 * Double.pi * uniform()
        spare = Float(r * sin(a))
        return Float(r * cos(a))
    }
}

public enum Wav {
    public static func data(_ samples: [Float], rate: Int) -> Data {
        var d = Data()
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); put(36 + bytes); d.append(contentsOf: Array("WAVEfmt ".utf8))
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(UInt32(rate)); put(UInt32(rate * 2)); put(UInt16(2)); put(UInt16(16))
        d.append(contentsOf: Array("data".utf8)); put(bytes)
        for s in samples { put(Int16(max(-1, min(1, s)) * 32767)) }
        return d
    }
}
