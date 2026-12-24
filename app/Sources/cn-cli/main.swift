import CNCore
import CNLLM
import CNSpeech
import CNWatcher
import Foundation

// Arayüzsüz test ve teşhis aracı. Ses hoparlöre değil dosyaya yazılır.
let args = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? { args.firstIndex(of: "--" + name).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
func fail(_ s: String) -> Never { FileHandle.standardError.write(Data((s + "\n").utf8)); exit(1) }

struct FileSpeaker: Speaker {
    let engine: EmaEngine?
    let folder: URL
    func isReady() async -> Bool { true }
    func speak(_ line: SpokenLine, character: CNCharacter, speed: Double) async -> Date? {
        guard let engine else { return Date() }
        guard let audio = try? engine.synthesize(line.text, speed: speed * (character.speed[line.tone] ?? 1), pitch: character.pitch) else { return nil }
        let ready = Date()
        try? Wav.data(audio, rate: engine.sampleRate).write(to: folder.appendingPathComponent("\(Int(ready.timeIntervalSince1970 * 1000)).wav"))
        return ready
    }
}

final class Meter: @unchecked Sendable {
    private let lock = NSLock()
    private var total = 0.0
    var cost: Double { lock.withLock { total } }
    func add(_ u: AnthropicWriter.Usage) { lock.withLock { total += u.cost } }
}

func printRecord(_ r: ReadingRecord) {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys]
    print(String(decoding: (try? e.encode(r.metadata)) ?? Data(), as: UTF8.self))
    if args.contains("--show-text") { print("  " + r.line.text) }
}

switch args.first {
case "--version": print("cn-cli 1.0")

case "say":
    guard let text = option("text") else { fail("say --text \"...\" [--character makara] [--tone notr] [--out a.wav]") }
    let c = CNCharacter.find(option("character") ?? "makara"), tone = Tone(rawValue: option("tone") ?? "notr") ?? .notr
    let engine = try EngineLocator.load()
    let audio = try engine.synthesize(text, speed: c.speed[tone] ?? 1, pitch: c.pitch)
    let out = option("out") ?? "out.wav"
    try Wav.data(audio, rate: engine.sampleRate).write(to: URL(fileURLWithPath: out))
    print("\(out): \(Double(audio.count) / Double(engine.sampleRate)) sn")

case "normalize": print(SpeechNormalizer.normalize(option("text") ?? ""))

case "template":
    let n = CNNotification(recId: Int64(option("id") ?? "0") ?? 0, appId: "net.whatsapp.whatsapp", sender: option("sender"), group: option("group"), body: option("body") ?? "")
    for c in CNCharacter.all { let l = TemplateEngine.line(for: [n], character: c); print("\(c.name) [\(l.tone.rawValue)]: \(l.text)") }

case "bench":
    let t0 = Date(), engine = try EngineLocator.load()
    print("yükleme: \(Int(Date().timeIntervalSince(t0) * 1000)) ms")
    var ms: [Double] = [], seconds = 0.0
    let lines = CNCharacter.all.map(\.sample)
    _ = try engine.synthesize("Isınma cümlesi.")
    for i in 0..<20 {
        let a = Date(), audio = try engine.synthesize(lines[i % lines.count], seed: UInt64(i))
        ms.append(Date().timeIntervalSince(a) * 1000)
        seconds += Double(audio.count) / Double(engine.sampleRate)
    }
    ms.sort()
    print("20 cümle, \(String(format: "%.1f", seconds)) sn ses | p50 \(Int(ms[10])) ms | p95 \(Int(ms[18])) ms | gerçek zamanın \(String(format: "%.0f", seconds * 1000 / ms.reduce(0, +))) katı")

case "eval":
    // Modeli uydurma mesajlarla dener: `--engine apple` bedava ve yerel; yoksa gerçek Haiku çağrısı yapar (ANTHROPIC_API_KEY ortam değişkeninden).
    guard let file = option("golden") else { fail("eval --golden dosya.jsonl [--engine apple] [--every 4] [--character makara]") }
    struct Item: Decodable { let id, appId, sender, body, category, sensitive: String; let group: String?; let serious: Bool }
    let items = try String(contentsOfFile: file, encoding: .utf8).split(separator: "\n").map { try JSONDecoder().decode(Item.self, from: Data($0.utf8)) }
        .filter { $0.sensitive == "normal" && $0.category != "medya" }
    let usage = Meter()
    let writer: any LineWriter
    if option("engine") == "apple" {
        guard let w = AppleWriter.system() else { fail("Apple modeli kullanılamıyor: \(AppleWriter.availability)") }
        writer = w
    } else {
        guard let key = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"] else { fail("ANTHROPIC_API_KEY gerekli") }
        writer = AnthropicWriter(key: key, onUsage: { usage.add($0) })
    }
    let step = Int(option("every") ?? "1") ?? 1
    var times: [Double] = [], bad = 0, failed = 0, total = 0
    for c in CNCharacter.all where option("character") == nil || option("character") == c.id {
        for (i, item) in items.enumerated() where i % step == 0 {
            let n = CNNotification(appId: item.appId, sender: item.sender, group: item.group, body: item.body)
            total += 1
            let t = Date()
            do {
                let line = try await writer.write([n], character: c)
                times.append(Date().timeIntervalSince(t))
                let problems = FactValidator.problems(line, for: [n]).map(\.rawValue)
                bad += problems.isEmpty ? 0 : 1
                print("\(item.id)\t\(c.id)\t\(line.tone.rawValue)\t\(problems.joined(separator: "+"))\t\(item.body)\t\(line.text)")
            } catch { failed += 1; print("\(item.id)\t\(c.id)\tHATA\t\(error)") }
            if usage.cost > 0.15 { fail("Tek koşu bütçesi (0.15 $) doldu, durduruldu.") }
        }
    }
    times.sort()
    if !times.isEmpty {
        print("# \(total) cümle | doğrulamadan geçmeyen \(bad) | hata \(failed) | p50 \(Int(times[times.count / 2] * 1000)) ms | p95 \(Int(times[times.count * 95 / 100] * 1000)) ms | $\(String(format: "%.5f", usage.cost)) (cümle başına $\(String(format: "%.6f", usage.cost / Double(times.count))))")
    }

case "count":
    do { print("kayıt sayısı: \(try NotificationDatabase(path: option("db") ?? NotificationDatabase.systemPath).count())") }
    catch DatabaseError.noAccess { fail("Bildirim veritabanına erişim yok (Tam Disk Erişimi gerekli).") }

case "watch":
    let folder = URL(fileURLWithPath: option("out") ?? "cn-out")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var s = CNSettings()
    s.characterId = option("character") ?? "makara"
    s.allowedApps.insert("com.apple.scripteditor2")
    let pipeline = Pipeline(settings: s, composer: Composer(writer: nil), speaker: FileSpeaker(engine: args.contains("--no-voice") ? nil : try EngineLocator.load(), folder: folder),
                            onSkip: { print("atlandı: \($0.recId) \($1.rawValue)") }, onRecord: printRecord)
    let watcher = NotificationWatcher(database: .init(path: option("db") ?? NotificationDatabase.systemPath), startAfter: option("after").flatMap(Int64.init))
    let task = Task { await watcher.run { event in
        switch event {
        case .access(let ok): print("erişim: \(ok)")
        case .failure(let m): print("hata: \(m)")
        case .notifications(let n): await pipeline.ingest(n)
        }
    } }
    try await Task.sleep(for: .seconds(Double(option("seconds") ?? "30") ?? 30))
    task.cancel()
    await pipeline.waitUntilIdle()

default: print("komutlar: say, normalize, template, bench, count, watch, --version")
}
