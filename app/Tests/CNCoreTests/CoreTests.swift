import Foundation
import Testing
@testable import CNCore

struct Golden: Decodable, Sendable, CustomTestStringConvertible {
    let id, appId, sender, body, category, sensitive: String
    let group: String?
    let serious: Bool
    let must: [String]
    var testDescription: String { "\(id) \(category)" }
    var notification: CNNotification { CNNotification(recId: Int64(id.dropFirst())!, appId: appId, sender: sender, group: group, body: body) }

    static let all: [Golden] = {
        let url = URL(fileURLWithPath: #filePath).appendingPathComponent("../../../../evals/golden/notifications.jsonl").standardized
        return try! String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { try! JSONDecoder().decode(Golden.self, from: Data($0.utf8)) }
    }()
}

private func note(_ body: String, sender: String? = "Elif", group: String? = nil, app: String = "net.whatsapp.whatsapp", at: Date = Date(timeIntervalSince1970: 1_800_000_000)) -> CNNotification {
    CNNotification(appId: app, sender: sender, group: group, body: body, deliveredAt: at)
}

@Suite struct GoldenSet {
    @Test func buyukluk() { #expect(Golden.all.count >= 80) }

    /// FR-15: hassas içerik asla "normal" sayılmamalı.
    @Test(arguments: Golden.all.filter { $0.sensitive != "normal" }) func hassasYakalanir(_ g: Golden) {
        #expect(SensitivityClassifier.classify(g.notification) != .normal)
    }
    @Test(arguments: Golden.all.filter { $0.sensitive == "normal" }) func normalMesajNormaldir(_ g: Golden) {
        #expect(SensitivityClassifier.classify(g.notification) == .normal)
    }
    @Test(arguments: Golden.all) func ciddiyetEtiketi(_ g: Golden) {
        #expect(SeriousnessDetector.isSerious(g.body) == g.serious)
    }
    @Test(arguments: Golden.all) func reklamEtiketi(_ g: Golden) {
        guard g.sensitive == "normal" else { return }
        #expect(AdDetector.isAd(g.notification) == (g.category == "reklam"))
    }
    @Test(arguments: Golden.all) func medyaEtiketi(_ g: Golden) {
        #expect((MediaDetector.kind(g.body) != nil) == (g.category == "medya"))
    }
    /// Her karakterin şablonu da kurallara uyar: boş yer tutucu yok, okunuşta rakam/emoji/link kalmaz.
    @Test(arguments: Golden.all) func sablonlarTemiz(_ g: Golden) {
        for c in CNCharacter.all {
            let line = TemplateEngine.line(for: [g.notification], character: c)
            let spoken = SpeechNormalizer.normalize(line.text)
            #expect(!line.text.contains("{"))
            #expect(!spoken.isEmpty && !spoken.contains(where: \.isNumber) && !TurkishText.hasEmoji(spoken))
            #expect(!spoken.contains("http") && !spoken.contains("www"))
            if g.serious { #expect(line.tone == .ciddi) }
        }
    }
}

@Suite struct Okunus {
    @Test(arguments: [
        ("Saat 13.00'te 3.000 TL ödeme var.", "saat on üçte üç bin lira ödeme var."),
        ("Toplantı 14:30'a alındı", "toplantı on dört otuza alındı"),
        ("09.05'te", "dokuz sıfır beşte"), ("20:00'da", "yirmida"),
        ("24.12.2026'da bitiyor", "yirmi dört aralık iki bin yirmi altıda bitiyor"),
        ("2. sınıf", "ikinci sınıf"), ("21. yüzyıl", "yirmi birinci yüzyıl"),
        ("1.250,50 TL", "bin iki yüz elli lira elli kuruş"), ("₺99,90", "doksan dokuz lira doksan kuruş"),
        ("3,5 euro", "üç buçuk euro"), ("%15 indirim", "yüzde on beş indirim"), ("%18'e çıktı", "yüzde on sekize çıktı"),
        ("Dr. Ayşe YTÜ'de", "doktor ayşe ye te üde"), ("PDF attım", "pe de fe attım"),
        ("WhatsApp'tan", "vatsaptan"), ("Nbr, tmm", "naber, tamam"),
        ("2 dk'ya ordayım, 5 km kaldı", "iki dakikaya ordayım, beş kilometre kaldı"),
        ("Bak https://a.com/b?c=1 😂😂", "bak bir link"), ("ILIK İzmir", "ılık izmir"),
        ("geldi mi?!!", "geldi mi?"), ("iyiyim :)", "iyiyim"), ("(belki 5)", "belki beş"),
        ("0532 123 45 67'den", "sıfır, beş, üç, iki, bir, iki, üç, dört, beş, altı, yediden"),
        ("Oda 304'teyiz", "oda üç yüz dörtteyiz"), ("saat 5te", "saat beşte"),
    ]) func cumle(_ girdi: String, _ beklenen: String) { #expect(SpeechNormalizer.normalize(girdi) == beklenen) }

    @Test(arguments: [(0, "sıfır"), (1000, "bin"), (1100, "bin yüz"), (2026, "iki bin yirmi altı"), (100_000, "yüz bin"), (1_250_000, "bir milyon iki yüz elli bin")])
    func sayi(_ n: Int, _ s: String) { #expect(SpeechNormalizer.number(n) == s) }

    @Test func cokUzunSayiCokmez() { #expect(!SpeechNormalizer.normalize("99999999999999999999999999,5 ve 1.000.000.000.000.000.000 TL").isEmpty) }
}

@Suite struct Baslik {
    @Test func tablo() {
        #expect(TitleParser.parse(title: "~ Ozan — Halı Saha") == ("Ozan", "Halı Saha", true))
        #expect(TitleParser.parse(title: "Elif") == ("Elif", nil, false))
        #expect(TitleParser.parse(title: "\u{200E}Elif\u{202C}") == ("Elif", nil, false))
        #expect(TitleParser.parse(title: "Naz", subtitle: "Ev Arkadaşları") == ("Naz", "Ev Arkadaşları", false))
        #expect(TitleParser.parse(title: nil) == (nil, nil, false))
    }
}

@Suite struct Sablon {
    @Test func gondericiAdi() {
        #expect(TemplateEngine.senderName(note("x", sender: "HEPSIBURADA")) == "Hepsiburada")
        #expect(TemplateEngine.senderName(note("x", sender: "PTT")) == "PTT")
        #expect(TemplateEngine.senderName(note("x", sender: nil)) == "WhatsApp")
    }
    @Test func unluUyumu() {
        #expect(TemplateEngine.fixAblative("Elif'den mesaj") == "Elif'ten mesaj")
        #expect(TemplateEngine.fixAblative("Ayla'den mesaj") == "Ayla'dan mesaj")
        #expect(TemplateEngine.fixAblative("Can'den mesaj") == "Can'dan mesaj")
    }
    @Test func kodRakamRakam() {
        let l = TemplateEngine.line(for: [note("Kodunuz 902 118", sender: "X")], character: .makara)
        #expect(l.text.contains("dokuz, sıfır, iki, bir, bir, sekiz"))
    }
    @Test func bankaIcerigiSoylenmez() {
        let l = TemplateEngine.line(for: [note("Hesabınıza 5.000 TL geldi", sender: "AKBANK")], character: .asistan)
        #expect(!l.text.contains("5.000"))
    }
    @Test func seriOzetlenir() {
        let l = TemplateEngine.line(for: ["Alo", "Orada mısın", "Cevap ver"].map { note($0) }, character: .makara)
        #expect(l.text.contains("3 mesaj") && l.text.contains("Cevap ver"))
    }
    @Test func seriIcindeCiddiKaybolmaz() {
        let l = TemplateEngine.line(for: ["Alo", "Babam hastanede", "Ara beni"].map { note($0) }, character: .anlatici)
        #expect(l.tone == .ciddi && l.text.contains("hastanede"))
    }
}

@Suite struct Dogrulayici {
    private func check(_ text: String, _ tone: Tone = .notr, _ body: String, sender: String = "Kerem") -> [FactValidator.Problem] {
        FactValidator.problems(SpokenLine(text: text, tone: tone, source: .llm, character: "makara"), for: [note(body, sender: sender)])
    }
    @Test func dogruCumleGecer() {
        #expect(check("Kerem toplantı 14.30'a alındı diyor.", .notr, "Toplantı 14:30'a alındı").isEmpty)
        #expect(check("Kerem toplantı on dört otuza alındı diyor.", .notr, "Toplantı 14:30'a alındı").isEmpty)
        #expect(check("Modapark 500 lira indirim diyor.", .notr, "500 TL indirim", sender: "MODAPARK").isEmpty)
        #expect(check("Kerem'in bir sorusu var.", .notr, "Bir şey soracağım").isEmpty)
    }
    @Test func hatalarYakalanir() {
        #expect(check("Biri yazmış.", .notr, "Selam") == [.missingSender])
        #expect(check("Kerem toplantıyı erteledi.", .notr, "Toplantı 14:30'a alındı") == [.missingNumber])
        #expect(check("Kerem 15.30'da diyor.", .notr, "Gel artık") == [.inventedNumber])
        #expect(check("Kerem selam diyor 😂", .notr, "Selam") == [.emoji])
        #expect(check("Kerem (arkadaşın) yazdı.", .notr, "Selam") == [.symbols])
        #expect(check("Kerem hastanelik olmuş kanka!", .neseli, "Hastanedeyim") == [.jokeOnSerious])
        #expect(check(String(repeating: "Kerem ", count: 26), .notr, "Selam") == [.tooLong])
        #expect(check("  ", .notr, "Selam") == [.empty])
    }
    @Test func karakterOrnekleriKendiKurallarindanGecer() {
        for c in CNCharacter.all { for e in c.examples {
            let p = FactValidator.problems(SpokenLine(text: e.text, tone: e.tone, source: .llm, character: c.id), for: [e.input])
            #expect(p.isEmpty, "\(c.id): \(e.text) \(p)")
        } }
    }
}

@Suite struct Filtre {
    let base = CNSettings()
    @Test func kurallar() {
        var f = NotificationFilter()
        #expect(f.decide(note("Selam"), settings: base) == .read)
        #expect(f.decide(note("Selam", app: "com.spotify"), settings: base) == .skip(.appNotAllowed))
        #expect(f.decide(note("  "), settings: base) == .skip(.empty))
        #expect(f.decide(note("Sepette 500 TL indirim! https://a.com", sender: "MODAPARK"), settings: base) == .skip(.ad))
        var s = base
        s.rules = ["halı saha": .never, "Elif": .always]
        #expect(f.decide(note("Kaleci lazım", sender: "Ozan", group: "Halı Saha"), settings: s) == .skip(.blocked))
        s.readGroups = false
        #expect(f.decide(note("a", sender: "Can", group: "Aile"), settings: s) == .skip(.groupsOff))
        #expect(f.decide(note("a", sender: "Elif", group: "Aile"), settings: s) == .read)
        s.paused = true
        #expect(f.decide(note("Merhaba"), settings: s) == .skip(.paused))
    }
    @Test func ayniMesajIkiGruptaBirKezOkunur() {
        var f = NotificationFilter()
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(f.decide(note("Ders iptal", group: "A", at: t), settings: base) == .read)
        #expect(f.decide(note("Ders iptal", group: "B", at: t + 3), settings: base) == .skip(.duplicate))
        #expect(f.decide(note("Ders iptal", sender: "Can", group: "B", at: t + 3), settings: base) == .read)
        #expect(f.decide(note("Ders iptal", group: "B", at: t + 30), settings: base) == .read)
    }
    @Test func sessizSaatGeceyiAsar() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        func at(_ h: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: h))! }
        #expect(NotificationFilter.isQuiet(at(2), start: 1380, end: 480, calendar: cal))
        #expect(NotificationFilter.isQuiet(at(23), start: 1380, end: 480, calendar: cal))
        #expect(!NotificationFilter.isQuiet(at(8), start: 1380, end: 480, calendar: cal))
    }
    @Test func kisiyeOzelKarakter() {
        var s = base
        s.personCharacters = ["elif": "anlatici"]
        #expect(s.character(for: note("x")).id == "anlatici")
        #expect(s.character(for: note("x", sender: "Can")).id == "makara")
    }
    @Test func ayarlarEksikAlanlaAcilir() throws {
        let s = try JSONDecoder().decode(CNSettings.self, from: Data(#"{"characterId":"spiker"}"#.utf8))
        #expect(s.characterId == "spiker" && s.allowedApps == base.allowedApps && s.engine == .templates)
        let old = try JSONDecoder().decode(CNSettings.self, from: Data(#"{"cloudEnabled":true}"#.utf8))
        #expect(old.engine == .claude)
        var new = CNSettings(); new.engine = .apple
        #expect(try JSONDecoder().decode(CNSettings.self, from: JSONEncoder().encode(new)) == new)
    }
}

@Suite struct Kuyruk {
    @Test func ayniSohbetBirlesir() {
        var q = Inbox()
        for b in ["a", "b", "c"] { q.add(note(b)) }
        q.add(note("x", sender: "Can"))
        #expect(q.next()?.count == 3)
        #expect(q.next()?.count == 1)
        #expect(q.next() == nil)
    }
    @Test func kodSohbeteKarismaz() {
        var q = Inbox()
        q.add(note("Selam")); q.add(note("Kodun 482915")); q.add(note("Naber"))
        #expect(q.next()?.first?.body == "Kodun 482915")
        #expect(q.next()?.map(\.body) == ["Selam", "Naber"])
    }
    @Test func sinirVeOncelik() {
        var q = Inbox()
        q.add(note("Babam hastanede", sender: "Zeynep"))
        for i in 0..<8 { q.add(note("m", sender: "K\(i)")) }
        #expect(q.count == Inbox.limit)
        #expect(q.next()?.first?.sender == "Zeynep")
    }
}
