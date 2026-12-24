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
