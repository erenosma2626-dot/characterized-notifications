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
    func add(_ id: Int, title: String, body: String) {
        let plist: [String: Any] = ["date": 800_000_000.0, "req": ["titl": title, "body": body]]
        let data = try! PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        sql("INSERT INTO record VALUES(\(id),1,X'\(data.map { String(format: "%02X", $0) }.joined())',800000000)")
    }
}

@Suite struct Veritabani {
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
