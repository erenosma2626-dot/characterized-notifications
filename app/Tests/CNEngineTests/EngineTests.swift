import CSQLite
import Foundation
import Testing
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import CNCore
@testable import CNLLM
@testable import CNSpeech
@testable import CNWatcher

private func note(_ body: String, sender: String = "Elif", id: Int64 = 1) -> CNNotification {
    CNNotification(recId: id, appId: "net.whatsapp.whatsapp", sender: sender, body: body)
}

final class Box<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: T
    init(_ v: T) { stored = v }
    var value: T { lock.withLock { stored } }
    func change(_ f: (inout T) -> Void) { lock.withLock { f(&stored) } }
}

@Suite struct Haiku {
    static func reply(_ cumle: String, _ ton: String = "notr") -> Data {
        let inner = String(decoding: try! JSONSerialization.data(withJSONObject: ["cumle": cumle, "ton": ton]), as: UTF8.self)
        return try! JSONSerialization.data(withJSONObject: ["content": [["type": "text", "text": inner]], "stop_reason": "end_turn", "usage": ["input_tokens": 700, "output_tokens": 40]])
    }

    @Test func istekSozlesmesi() throws {
        let r = try AnthropicWriter(key: "gizli").request([note("Selam")], character: .makara)
        let body = try JSONSerialization.jsonObject(with: r.httpBody!) as! [String: Any]
        #expect(body["model"] as? String == "claude-haiku-5-5")
        #expect((body["thinking"] as? [String: Any])?["type"] as? String == "disabled")
        #expect((body["output_config"] as? [String: Any])?["effort"] as? String == "low")
        #expect(body["temperature"] == nil)
        #expect(r.value(forHTTPHeaderField: "x-api-key") == "gizli" && r.timeoutInterval == 5)
        #expect(!String(decoding: r.httpBody!, as: UTF8.self).contains("gizli"))
    }
    @Test func yanitVeMaliyet() async throws {
        let cost = Box(0.0)
        let w = AnthropicWriter(key: "k", transport: { _ in (Self.reply("Elif selam diyor.", "neseli"), 200) }, onUsage: { u in cost.change { $0 = u.cost } })
        let line = try await w.write([note("Selam")], character: .makara)
        #expect(line.text == "Elif selam diyor." && line.tone == .neseli && line.source == .llm)
        #expect(abs(cost.value - 0.00009) < 1e-9)
    }
    @Test func bozukYanitBirKezDahaDenenir() async throws {
        let calls = Box(0)
        let w = AnthropicWriter(key: "k", transport: { _ in calls.change { $0 += 1 }; return (calls.value == 1 ? Data("{}".utf8) : Self.reply("Elif selam diyor."), 200) })
        _ = try await w.write([note("Selam")], character: .makara)
        #expect(calls.value == 2)
    }
    /// Boru hattı atlanıp istemci doğrudan çağrılsa bile kod buluta gitmez.
    @Test func hassasIcerikAgaCikmaz() async {
        let calls = Box(0)
        let w = AnthropicWriter(key: "k", transport: { _ in calls.change { $0 += 1 }; return (Data(), 200) })
        await #expect(throws: LLMError.refused) { try await w.write([note("Doğrulama kodunuz 482915")], character: .makara) }
        #expect(calls.value == 0)
    }
    @Test func hataliYanittaSablonaDuser() async {
        for reply in [Self.reply("Biri bir şey demiş."), Data("çöp".utf8)] {
            let c = Composer(writer: AnthropicWriter(key: "k", transport: { _ in (reply, 200) }))
            let r = await c.compose([note("Saat 15.00'te gel")], character: .makara, useWriter: true)
            #expect(r.line.source == .template && r.fallback != nil)
        }
        let down = Composer(writer: AnthropicWriter(key: "k", transport: { _ in throw URLError(.timedOut) }))
        #expect(await down.compose([note("Selam")], character: .makara, useWriter: true).line.source == .template)
    }
    @Test func izinYoksaBulutKapali() async {
        let calls = Box(0)
        let c = Composer(writer: AnthropicWriter(key: "k", transport: { _ in calls.change { $0 += 1 }; return (Self.reply("Elif selam diyor."), 200) }))
        _ = await c.compose([note("Selam")], character: .makara, useWriter: false)
        #expect(calls.value == 0)
    }
}

/// Gerçek veritabanının Ekim'de öğrenilen şemasıyla sahte veritabanı.
final class FakeDB {
    let path: String
    private var db: OpaquePointer?
    init() {
        path = FileManager.default.temporaryDirectory.appendingPathComponent("fake-\(UUID().uuidString)").path
        sqlite3_open(path, &db)
        sql("PRAGMA journal_mode=WAL; PRAGMA wal_autocheckpoint=0; CREATE TABLE app(app_id INTEGER PRIMARY KEY, identifier TEXT); CREATE TABLE record(rec_id INTEGER PRIMARY KEY, app_id INTEGER, data BLOB, delivered_date REAL); INSERT INTO app VALUES(1,'net.whatsapp.WhatsApp')")
    }
    deinit { sqlite3_close(db); for s in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: path + s) } }
    func sql(_ s: String) { #expect(sqlite3_exec(db, s, nil, nil, nil) == SQLITE_OK) }
    func add(_ id: Int, title: String, body: String, at: Double = 800_000_000) {
        let plist: [String: Any] = ["date": at, "req": ["titl": title, "body": body]]
        let data = try! PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        sql("INSERT INTO record VALUES(\(id),1,X'\(data.map { String(format: "%02X", $0) }.joined())',800000000)")
    }
}

@Suite struct Veritabani {
    @Test func tersNumaraliYiginSaatineGoreDizilir() throws {
        let f = FakeDB()
        for (id, body) in [(5, "Sen"), (4, "Bozuksun"), (3, "Bu ne")] { f.add(id, title: "Mert", body: body, at: 800_000_000 + Double(10 - id)) }
        let (n, last) = try NotificationDatabase(path: f.path).read(after: 0)
        #expect(n.map(\.body) == ["Sen", "Bozuksun", "Bu ne"] && last == 5)
    }
    @Test func walIcindekiYeniKayitOkunur() throws {
        let f = FakeDB()
        f.add(1, title: "Eski", body: "x")
        f.add(2, title: "~ Ozan — Halı Saha", body: "Kaleci lazım")
        let (n, last) = try NotificationDatabase(path: f.path).read(after: 1)
        #expect(last == 2 && n.count == 1)
        #expect(n[0].sender == "Ozan" && n[0].group == "Halı Saha" && n[0].isUnknownContact && n[0].appName == "WhatsApp")
        #expect(n[0].deliveredAt.timeIntervalSince1970 == 800_000_000 + NotificationDatabase.appleEpoch)
    }
    @Test func bozukKayitAkisiDurdurmaz() throws {
        let f = FakeDB()
        f.sql("INSERT INTO record VALUES(1,1,X'00FF',0)")
        f.add(2, title: "Elif", body: "Selam")
        let (n, last) = try NotificationDatabase(path: f.path).read(after: 0)
        #expect(n.map(\.body) == ["Selam"] && last == 2)
    }
    @Test func izinYok() { #expect(throws: DatabaseError.noAccess) { try NotificationDatabase(path: "/yok/db").lastId() } }

    @Test func izleyiciGecmisiOkumazYeniyiOkur() async {
        let f = FakeDB()
        f.add(1, title: "Eski", body: "geçmiş")
        let w = NotificationWatcher(database: .init(path: f.path))
        func bodies(_ e: [NotificationWatcher.Event]) -> [String] { e.flatMap { if case .notifications(let n) = $0 { n.map(\.body) } else { [String]() } } }
        #expect(bodies(await w.poll()).isEmpty)
        f.add(2, title: "Elif", body: "yeni")
        #expect(bodies(await w.poll()) == ["yeni"])
        #expect(bodies(await w.poll()).isEmpty)
    }
    @Test func semaDegisirseUcuncuHatadaHaberVerir() async {
        let f = FakeDB()
        let w = NotificationWatcher(database: .init(path: f.path), startAfter: 0)
        f.sql("DROP TABLE record")
        var failures = 0
        for _ in 0..<4 { for case .failure in await w.poll() { failures += 1 } }
        #expect(failures == 1)
    }
}

struct SlowSpeaker: Speaker {
    var ready = true
    var log = Box<[SpokenLine]>([])
    func isReady() async -> Bool { ready }
    func speak(_ line: SpokenLine, character: CNCharacter, speed: Double) async -> Date? {
        log.change { $0.append(line) }
        try? await Task.sleep(for: .milliseconds(80))
        return Date()
    }
}

@Suite struct BoruHatti {
    @Test func birikenMesajlarTekCumlede() async throws {
        let s = SlowSpeaker(), p = Pipeline(settings: .init(), composer: .init(writer: nil), speaker: s)
        await p.ingest([note("Alo", id: 1)])
        try await Task.sleep(for: .milliseconds(20))
        for i in 2...4 { await p.ingest([note("mesaj \(i)", id: Int64(i))]) }
        await p.waitUntilIdle()
        #expect(s.log.value.count == 2)
        #expect(s.log.value[1].text.contains("3 mesaj"))
    }
    @Test func airpodsYoksaOkunmaz() async {
        let s = SlowSpeaker(ready: false), p = Pipeline(settings: .init(), composer: .init(writer: nil), speaker: s)
        await p.ingest([note("Alo")])
        await p.waitUntilIdle()
        #expect(s.log.value.isEmpty)
    }
    @Test func kayittaIcerikYok() async throws {
        let seen = Box<[ReadingRecord]>([])
        let p = Pipeline(settings: .init(), composer: .init(writer: nil), speaker: SlowSpeaker(), onRecord: { r in seen.change { $0.append(r) } })
        await p.ingest([note("çok özel bir söz")])
        await p.waitUntilIdle()
        let json = String(decoding: try JSONEncoder().encode(seen.value[0].metadata), as: UTF8.self)
        #expect(!json.contains("özel") && !json.contains("Elif"))
    }
}

@Suite struct Ses {
    @Test func bolme() {
        #expect(EmaEngine.split("tamam.") == ["tamam."])
        #expect(EmaEngine.split("elif yazmış. akşam ne yapıyorsun diyor").count == 1)
        #expect(EmaEngine.split(String(repeating: "uzun kelimeler ", count: 40)).allSatisfy { $0.count <= 171 })
        #expect(EmaEngine.split("... !").isEmpty)
    }
    @Test func perdeOrani() {
        let x = (0..<4800).map { sin(Float($0) * 0.05) }
        #expect(abs(EmaEngine.resample(x, by: 0.9).count - 5333) < 5)
        #expect(EmaEngine.resample(x, by: 1) == x)
    }
    @Test(.enabled(if: EngineLocator.locate() != nil)) func motorKonusur() throws {
        let e = try EngineLocator.load()
        let a = try e.synthesize("Kanka, Elif yazmış; akşam ne yapıyorsun diyor.", seed: 7)
        let seconds = Double(a.count) / 48000
        #expect((1.5...5).contains(seconds))
        #expect((a.map(abs).max() ?? 0) > 0.1)
        #expect(a == (try e.synthesize("Kanka, Elif yazmış; akşam ne yapıyorsun diyor.", seed: 7)))
        // Perde değişince süre değişmemeli
        let low = Double(try e.synthesize("Kanka, Elif yazmış; akşam ne yapıyorsun diyor.", pitch: 0.9, seed: 7).count) / 48000
        #expect(abs(low - seconds) < 0.35)
        for odd in ["", "😂", "日本語", "!!!", String(repeating: "a", count: 900)] { _ = try e.synthesize(odd) }
    }
}

@Suite struct AppleYazici {
    func n(_ body: String, _ sender: String = "Kerem", group: String? = nil) -> CNNotification { CNNotification(appId: "net.whatsapp.whatsapp", sender: sender, group: group, body: body) }

    @Test func mesajAynenOkunur() async throws {
        let w = AppleWriter { _, _ in "→ Kanka, Kerem haber veriyor: 😊" }
        let x = n("Toplantı 14.30'a alındı", group: "Proje Ekibi")
        let r = await Composer(writer: w).compose([x], character: .makara, useWriter: true)
        #expect(r.line.text == "Kanka, Kerem haber veriyor, Proje Ekibi grubunda: Toplantı 14.30'a alındı.")
        #expect(r.fallback == nil && r.line.source == .llm)
    }
    @Test(arguments: ["", "Kerem saat 15.30 diyor", "Mesaj var", "Kerem sana şunu sormak istiyor acaba bugün akşam müsait misin diye"])
    func bozukGirisKalibaDuser(_ intro: String) async {
        let r = await Composer(writer: AppleWriter { _, _ in intro }).compose([n("Toplantı 14.30'a alındı")], character: .makara, useWriter: true)
        #expect(r.line.source == .template && r.fallback != nil)
    }
    @Test func hassasVeCiddiModeleGitmez() async {
        let w = AppleWriter { _, _ in Issue.record("model çağrılmamalıydı"); return "" }
        for x in [n("Doğrulama kodunuz: 482915"), n("Babaannem hastaneye kaldırıldı"), n("Sepette 500 TL indirim! https://mdp.link/x", "MODAPARK")] {
            await #expect(throws: LLMError.refused) { try await w.write([x], character: .makara) }
        }
    }
    @Test func yavasModelBeklenmez() async {
        let w = AppleWriter(timeout: 0.05) { _, _ in try await Task.sleep(for: .seconds(5)); return "Kerem yazmış" }
        let start = Date()
        let r = await Composer(writer: w).compose([n("Selam")], character: .makara, useWriter: true)
        #expect(r.line.source == .template && Date().timeIntervalSince(start) < 2)
    }
}

private func sampleGuide() throws -> StyleGuide {
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../evals/golden/ornek-tarz.md")
    return try #require(StyleGuide(markdown: String(contentsOf: file, encoding: .utf8)))
}

final class FakeModel: StyleModel, @unchecked Sendable {
    let prompts = Box<[StylePrompt]>([])
    let answer: @Sendable (StylePrompt) -> StyleReply
    init(_ answer: @escaping @Sendable (StylePrompt) -> StyleReply) { self.answer = answer }
    func complete(_ p: StylePrompt) async throws -> StyleReply { prompts.change { $0.append(p) }; return answer(p) }
}

@Suite struct Otomatik {
    struct InstantSpeaker: Speaker {
        let log = Box<[SpokenLine]>([])
        func isReady() async -> Bool { true }
        func speak(_ line: SpokenLine, character: CNCharacter, speed: Double) async -> Date? { log.change { $0.append(line) }; return Date() }
    }
    final class Bench {
        let speaker = InstantSpeaker(), skipped = Box<[String]>([]), pipeline: Pipeline, base = Date()
        var id: Int64 = 0
        var lines: [SpokenLine] { speaker.log.value }
        init(_ model: (any StyleModel)? = nil) throws {
            var s = CNSettings()
            s.characterId = CNSettings.auto
            let skipped = skipped
            pipeline = Pipeline(settings: s, composer: .init(writer: nil), style: StyleWriter(guide: try sampleGuide(), model: model), speaker: speaker, onSkip: { n, _ in skipped.change { $0.append(n.body) } })
        }
        func send(_ who: String?, _ body: String, _ group: String? = nil, at minute: Double = 0) async {
            id += 1
            await pipeline.ingest([CNNotification(recId: id, appId: "net.whatsapp.whatsapp", sender: who, group: group, body: body, deliveredAt: base.addingTimeInterval(minute * 60))])
            await pipeline.waitUntilIdle()
        }
        func finish() async { await pipeline.finishTalks(); await pipeline.waitUntilIdle() }
    }

    @Test func dosyaOkunur() throws {
        let g = try sampleGuide()
        #expect(g.people.map(\.spokenName) == ["Mert", "Zeynep"] && g.people[0].notes.contains("yarış") && g.people[1].notes.isEmpty)
        #expect(g.groups.count == 1 && g.groups[0].secret && g.groups[0].story)
        #expect(g.course?.groups == ["Kimya Bölümü", "Kimya 1. Sınıf", "Kimya 2. Sınıf", "Duyurular"] && g.course?.keywords == ["organik", "kompleks"])
        #expect(g.quiet == 180 && g.newTopic == 3600 && g.longGap == 900 && g.chattyLimit == 15 && g.defaultCharacter == "asistan")
        #expect(!g.always.contains("Kaynak") && !g.always.contains("Düzeltmen") && !g.always.lowercased().contains("gizli tayfa"))
        #expect(g.characters["makara"]?.contains("Tempo: Hızlı") == true && g.characters["makara"]?.contains("Sakin") == false)
        #expect(StyleGuide(markdown: "alakasız bir metin") == nil)
    }
    @Test func seslendirme() throws {
        #expect(try sampleGuide().pronounce("Ztn bi dk, ne oldugunu anladıgım gün") == "zaten bi dakika, ne olduğunu anladığım gün")
    }
    @Test(arguments: [("organikten soru var", true), ("Complex yapı", true), ("kompleksin notu", true), ("inorganik değil", false), ("yarın kim geliyor", false)])
    func dersKelimesi(_ body: String, _ hit: Bool) throws { #expect(try (sampleGuide().keyword(in: body) != nil) == hit) }
    @Test(arguments: [("Organik vizesi 5 Ocak 10.00'a alındı", true), ("Final notları açıklandı", true), ("Sınavda ne çıkar", false), ("vize ne zaman", false), ("bütün gün buradayım", false), ("Vize tarihi açıklandı, sorusu olan var mı?", true)])
    func duyuruAyrimi(_ body: String, _ yes: Bool) { #expect(ExamDetector.mayBeAnnouncement(body) == yes) }

    @Test func kisiyeGoreKarakter() async throws {
        let b = try Bench()
        await b.send("Mert", "naber")
        await b.send("qx", "geldim")
        await b.send("Tanımadık Biri", "selam")
        await b.send("Mert", "babam hastanede")
        #expect(b.lines.map(\.character) == ["makara", "makara", "asistan", "makara"])
        #expect(b.lines[1].text.hasPrefix("Zeynep diyo ki") && !b.lines[1].text.contains("qx"))
        #expect(b.lines[3].tone == .ciddi && b.lines[3].text.hasPrefix("Mert yazmış"))
    }
    @Test func adasArkadasSayilmaz() async throws {
        let b = try Bench()
        await b.send("Mert", "organik notu olan var mı", "Kimya 2. Sınıf")
        #expect(b.lines.map(\.character) == ["asistan"])
    }
    @Test func gizliGrupAdiHicbirYerde() async throws {
        let m = FakeModel { _ in .init(read: true, text: "Mert gizli tayfa grubuna yazmış", tone: .notr) }
        let b = try Bench(m)
        await b.send("Mert", "yarın kim geliyor", "gizli tayfa 🏴‍☠️🔥")
        let p = m.prompts.value[0]
        #expect(!(p.shared + p.specific + p.user).lowercased().contains("gizli tayfa"))
        // Model adı bir şekilde söylese bile okunmaz
        #expect(b.lines[0].source == .template && !b.lines[0].text.contains("tayfa") && b.lines[0].text.contains("gruba"))
    }
    @Test func dersKonusmasiOzetlenir() async throws {
        let m = FakeModel { p in .init(read: true, text: p.user.contains("özeti") ? "organik konuşması bitti, not Drive'a yüklenmiş" : "2. sınıf grubunda organik notu soruyolar", tone: .notr) }
        let b = try Bench(m)
        await b.send("Ali Kaya", "yarın derse gelen var mı", "Kimya 2. Sınıf", at: 0)
        await b.send("Ali Kaya", "organik notu olan var mı", "Kimya 2. Sınıf", at: 1)
        for i in 0..<14 { await b.send("Ece Su", "mesaj no \(i)", "Kimya 2. Sınıf", at: 2 + Double(i) * 2) }
        #expect(b.lines.count == 1 && b.skipped.value == ["yarın derse gelen var mı"])
        await b.finish()
        #expect(b.lines.count == 2 && b.lines[1].character == "asistan")
        // 10 mesajlık hafızadan ayrı: konuşmanın başı da özete gider, soyadı gitmez
        let last = try #require(m.prompts.value.last).user
        #expect(last.contains("mesaj no 0") && last.contains("mesaj no 13") && last.contains("organik notu olan") && !last.contains("Kaya"))
    }
    @Test func ucDakikaSonraKendiliginden() async throws {
        let b = try Bench()
        // İkisi birlikte verilir: ilki tek başına kalırsa süresi zaten dolmuş sayılır ve konuşma haklı olarak kapanır
        await b.pipeline.ingest([("Ali", "organik notu olan var mı", -3.5), ("Ece", "bende var", -2.99)].enumerated().map { i, m in
            CNNotification(recId: Int64(i + 1), appId: "net.whatsapp.whatsapp", sender: m.0, group: "Kimya 2. Sınıf", body: m.1, deliveredAt: b.base.addingTimeInterval(m.2 * 60)) })
        await b.pipeline.waitUntilIdle()
        #expect(b.lines.count == 1)
        try await Task.sleep(for: .milliseconds(1500))
        await b.pipeline.waitUntilIdle()
        #expect(b.lines.count == 2 && b.lines[1].text.contains("bende var"))
    }
    @Test func sinavDuyurusuBeklemez() async throws {
        let b = try Bench()
        await b.send("Ali", "organik notu olan var mı", "Kimya 2. Sınıf", at: 0)
        await b.send("Ece", "bende var", "Kimya 2. Sınıf", at: 1)
        await b.send("Hoca", "Organik vizesi 5 Ocak 10.00'a alındı", "Kimya 2. Sınıf", at: 1.5)
        #expect(b.lines.map(\.character) == ["asistan", "spiker"])
        await b.send("Hoca", "Final notları açıklandı", "Duyurular", at: 2)
        #expect(b.lines.last?.character == "spiker")
        await b.finish()
        #expect(b.lines.count == 4 && b.lines.last?.text.contains("bende var") == true)
    }
    @Test func modelOkumaDerseListeyeDuser() async throws {
        let b = try Bench(FakeModel { _ in .init(read: false, text: "", tone: .notr) })
        await b.send("Ali", "bu kompleks bi durum", "Kimya 2. Sınıf", at: 0)
        await b.send("Ece", "bence de", "Kimya 2. Sınıf", at: 1)
        await b.finish()
        #expect(b.lines.isEmpty && b.skipped.value.count == 2)
        // Sıradan mesajda model "okuma" dese bile okunur
        await b.send("Mert", "naber", at: 2)
        #expect(b.lines.count == 1)
    }
    @Test func hikayeDevamEder() async throws {
        let m = FakeModel { p in .init(read: true, text: p.user.contains("bağla.") ? "işte sonra olay büyümüş" : "hoca özür dilemiş", tone: .notr) }
        let b = try Bench(m)
        await b.send("Mert", "Dün hocayla tartıştık", at: 0)
        await b.send("Başkası", "araya giren", at: 1)
        await b.send("Mert", "olay büyüdü", at: 2)
        await b.send("Mert", "özür diledi", at: 3)
        await b.send("Mert", "ev sahibi aradı", at: 40)
        await b.send("Mert", "yeni gün", at: 140)
        let u = m.prompts.value.map(\.user)
        #expect(!u[0].contains("Devam:") && u[2].contains("Dün hocayla") && !u[2].contains("araya giren"))
        #expect(u[2].contains("bağla.") && u[3].contains("işte sonra\" deme"))
        #expect(u[4].contains("ara verip") && !u[5].contains("Devam:") && !u[5].contains("tartıştık"))
        // Yeni başlayan konuda ad atlanırsa kod ekler, devam ederken eklemez
        #expect(b.lines[0].text.hasPrefix("Mert yazmış, ") && b.lines[2].text == "işte sonra olay büyümüş")
    }
    @Test func cokKonusulduBirKere() async throws {
        let m = FakeModel { _ in .init(read: true, text: "Mert gruba bi şey diyo", tone: .notr) }
        let b = try Bench(m)
        for i in 0..<20 { await b.send(i % 2 == 0 ? "Mert" : "Zeynep", "laf", "gizli tayfa 🔥", at: Double(i) * 0.5) }
        #expect(m.prompts.value.indices.filter { m.prompts.value[$0].user.contains("Çok konuşuldu") } == [15])
        await b.send("Mert", "laf", "gizli tayfa 🔥", at: 60)
        #expect(m.prompts.value.last?.user.contains("Çok konuşuldu") == false)
    }
    @Test func kodHafizayaGirmez() async throws {
        let m = FakeModel { _ in .init(read: true, text: "Mert selam diyo", tone: .notr) }
        let b = try Bench(m)
        await b.send("Mert", "Doğrulama kodunuz: 482915", at: 0)
        await b.send("Mert", "selam", at: 1)
        #expect(m.prompts.value.count == 1 && !m.prompts.value[0].user.contains("482915"))
    }
    @Test(arguments: [("oha Mert hastanedeymiş", Tone.ciddi), ("Mert hastanedeymiş", .notr), ("Mert hastanedeymiş offff", .ciddi)])
    func ciddiHaberdeSakaOkunmaz(_ text: String, _ tone: Tone) async throws {
        let b = try Bench(FakeModel { _ in .init(read: true, text: text, tone: tone) })
        await b.send("Mert", "hastanedeyim")
        #expect(b.lines[0].source == .template && b.lines[0].tone == .ciddi)
    }
    @Test func istekGovdesi() throws {
        let r = try AnthropicWriter.styleRequest(.init(shared: "ortak", specific: "özel", user: "mesaj"), key: "gizli", endpoint: URL(string: "https://api.anthropic.com/v1/messages")!)
        let body = String(decoding: r.httpBody!, as: UTF8.self)
        #expect(body.contains("ephemeral") && body.contains("okuma") && !body.contains("gizli"))
    }
    @Test(arguments: [("Mert gruba diyo ki 8'de buluşalım", "Mert diyo ki 8'de buluşalım"), ("Mert diyo ki 8'de buluşalım", "Mert diyo ki 8'de buluşalım")])
    func ozelMesajGrupSanilmaz(_ said: String, _ heard: String) async throws {
        let b = try Bench(FakeModel { _ in .init(read: true, text: said, tone: .notr) })
        await b.send("Mert", "8'de buluşalım")
        #expect(b.lines[0].text == heard)
    }
    @Test func kisilerKarisirsaKalipOkunur() async throws {
        let b = try Bench(FakeModel { _ in .init(read: true, text: "Mert başkana çıkmış, bana hak vermiş", tone: .notr) })
        await b.send("Mert", "Başkana çıktım, bana hak verdi")
        #expect(b.lines[0].source == .template && b.lines[0].text == "Mert diyo ki: Başkana çıktım, bana hak verdi.")
    }
    @Test(arguments: [("dedem öldü", true), ("Ahmet'in babası ölmüş", true), ("gülmekten öldüm", false), ("şu oldu", false), ("sonra güzel olmuş", false), ("telefonumun şarjı öldü", false)])
    func olumHaberi(_ body: String, _ serious: Bool) { #expect(SeriousnessDetector.isSerious(body) == serious) }
    @Test(arguments: [("4. Çocuğu olmuş", "Mert diyo ki 4. çocuğu olmuş"), ("4 kişiyiz", "Mert diyo ki dört kişiyiz"), ("saat 4'e gel", "Mert diyo ki saat dörde gel")])
    func dortDorduncuSayilir(_ body: String, _ said: String) async throws {
        let b = try Bench(FakeModel { _ in .init(read: true, text: said, tone: .notr) })
        await b.send("Mert", body)
        #expect(b.lines[0].source == .llm)
    }
    @Test func sayiHalaDenetlenir() async throws {
        let b = try Bench(FakeModel { _ in .init(read: true, text: "Mert diyo ki 5. çocuğu olmuş", tone: .notr) })
        await b.send("Mert", "4. çocuğu olmuş")
        #expect(b.lines[0].source == .template)
    }
    @Test func soyadliRehberAdiTaninir() async throws {
        let b = try Bench()
        await b.send("Mert Yılmaz", "naber")
        await b.send("Mert Yılmaz", "yarın kim geliyor", "gizli tayfa 🔥")
        await b.send("Mertcan", "selam")
        await b.send("Mert Yılmaz", "organik notu olan var mı", "Kimya 2. Sınıf")
        #expect(b.lines.map(\.character) == ["makara", "makara", "asistan", "asistan"])
        #expect(!b.lines.contains { $0.text.contains("Yılmaz") })
    }
    static let story = "Dedem gençken 4. Dükkanı açtığı gün kapıyı kilitleyip anahtarı denize düşürmüş sonra camdan girmiş"
    @Test func uzunHikayeYorumlaHaberVerilir() async throws {
        let said = "ya Mert çok garip bi şey anlatmış bi bak istersen"
        let m = FakeModel { _ in .init(read: true, text: said, tone: .neseli) }
        let b = try Bench(m)
        await b.send("Mert", Self.story, "gizli tayfa 🔥")
        #expect(b.lines[0].text == said && b.lines[0].source == .llm)
        // Özelde ve hemen ardından gelen hikâyede geçiştirme izni yok: sayı kaybolunca kalıp okunur
        await b.send("Mert", Self.story, "gizli tayfa 🔥", at: 1)
        await b.send("Mert", Self.story, at: 2)
        #expect(b.lines[1].source == .template && b.lines[2].source == .template)
        #expect(m.prompts.value.map { $0.user.contains("Yorum serbest") } == [true, true, false])
    }
    @Test(arguments: ["Dedem gençken dükkanı kapatmış neyse siz yarın saat 8.30 gibi bize geliyor musunuz hep beraber", "Arabayla kaza yaptık hastanedeyiz ama iyiyiz merak etmeyin sonra anlatırım size hepsini tek tek", "Eren bana geçen hafta aldığın 2 kitabı geri getirmen gerekiyor hoca çok kızmış bana bu yüzden"])
    func onemliMesajGecistirilmez(_ body: String) async throws {
        let m = FakeModel { _ in .init(read: true, text: "Mert gruba bi şey diyo", tone: .notr) }
        let b = try Bench(m)
        await b.send("Mert", body, "gizli tayfa 🔥")
        #expect(!m.prompts.value[0].user.contains("Baştan okuma"))
    }
    @Test(arguments: [("Şfnslcösllc", true), ("sjsjsjsj", true), ("ahahahah", true), ("hahaha", true), ("KDJFKSJF", true), ("random", true), ("Bozuksun", false), ("dahaha", false), ("Schwarz", false), ("tmm", false), ("kontrplak", false), ("sürprizler", false), ("Hah", false)])
    func rastgeleHarfGulmektir(_ word: String, _ laugh: Bool) { #expect(LaughDetector.isLaugh(word) == laugh) }
    @Test func parcaliMesajSirasiylaModeleGider() async throws {
        let m = FakeModel { _ in .init(read: true, text: "Mert gruba diyo ki sen bozuksun", tone: .notr) }
        let b = try Bench(m), t = Date()
        let texts = ["Sen", "Bozuksun", "Şfnslcösllc", "Ali gelince dicek ki", "Bu neee"]
        await b.pipeline.ingest(texts.enumerated().reversed().map { i, x in CNNotification(recId: Int64(10 - i), appId: "net.whatsapp.whatsapp", sender: "Mert", group: "gizli tayfa 🔥", body: x, deliveredAt: t.addingTimeInterval(Double(i))) })
        await b.pipeline.waitUntilIdle()
        #expect(m.prompts.value.count == 1 && m.prompts.value[0].user.contains("Sen\nBozuksun\n😂\nAli gelince dicek ki\nBu neee"))
    }
    @Test func yalnizGulme() async throws {
        let b = try Bench()
        await b.send("Mert", "sjsjsjsjs", "gizli tayfa 🔥")
        #expect(b.lines[0].text == "Mert gruba gülmüş")
    }
}
