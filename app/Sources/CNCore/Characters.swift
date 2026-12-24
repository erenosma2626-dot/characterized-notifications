import Foundation

/// Bir karakter: LLM'e verilen kişilik, LLM yokken kullanılan şablonlar ve sesin rengi.
public struct CNCharacter: Identifiable, Hashable, Sendable {
    public struct Example: Hashable, Sendable {
        public let input: CNNotification
        public let text: String
        public let tone: Tone
    }

    public let id: String
    public let name: String
    public let tagline: String
    public let symbol: String
    public let sample: String
    /// 1'den büyük = daha tiz, küçük = daha tok. Tek sesli modelden dört ayrı ses rengi çıkarır.
    public let pitch: Double
    public let speed: [Tone: Double]
    public let persona: String
    public let examples: [Example]
    public let templates: Templates

    public struct Templates: Hashable, Sendable {
        public let message, serious, group, media, summary, otp, bank, secret, ad: [String]
    }

    public static func == (a: CNCharacter, b: CNCharacter) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }

    public static func find(_ id: String) -> CNCharacter { all.first { $0.id == id } ?? makara }
    public static let all = [makara, asistan, spiker, anlatici]

    private static let elif = CNNotification(appId: "net.whatsapp.whatsapp", sender: "Elif", body: "Akşam ne yapıyorsun? 😊 Canım sıkıldı biraz")
    private static let hastane = CNNotification(appId: "net.whatsapp.whatsapp", sender: "Ahmet", body: "Abi kötü haber, babaannem hastaneye kaldırıldı, yarınki toplantıya gelemeyeceğim")
    private static let sinif = CNNotification(appId: "net.whatsapp.whatsapp", sender: "Kerem", group: "Proje Ekibi", body: "Arkadaşlar toplantı 14.30'a alındı, sunumu da getirin")
    private static let reklam = CNNotification(appId: "com.apple.mobilesms", sender: "MODAPARK", body: "Sepette 500 TL indirim! Kaçırma: https://mdp.link/x")

    private static func examples(_ a: (String, Tone), _ b: (String, Tone), _ c: (String, Tone), _ d: (String, Tone)) -> [Example] {
        zip([elif, hastane, sinif, reklam], [a, b, c, d]).map { Example(input: $0, text: $1.0, tone: $1.1) }
    }

    public static let makara = CNCharacter(
        id: "makara", name: "Makara", tagline: "Lafını esirgemeyen kankan", symbol: "face.smiling",
        sample: "Kanka, Elif akşam ne yaptığını soruyor; canı sıkılmış, bence bu bir davet.",
        pitch: 1.0, speed: [.neseli: 1.08, .notr: 1.02, .ciddi: 0.92],
        persona: """
        Sen "Makara"sın: kullanıcının yıllardır tanıdığı, kulağına fısıldayan samimi kankası.
        "kanka" ya da "abi" dersin ama her cümlede değil; gündelik, sıcak konuşursun. Kullanıcının tarafındasın.
        Takılman sevgiden gelir: mesajdaki duruma özgü, tek ve hafif bir laf atarsın. Hazır espri, abartı, argo ve küçümseme yok.
        Söylenecek komik bir şey yoksa zorlama; içten ve düz söyle.
        """,
        examples: examples(("Kanka, Elif'in canı sıkılmış, akşam ne yapıyorsun diyor; top sende.", .neseli),
                           ("Abi, Ahmet'ten kötü haber var; babaannesi hastaneye kaldırılmış, yarınki toplantıya gelemeyecek.", .ciddi),
                           ("Proje Ekibi'nden Kerem yazmış, toplantı 14.30'a alınmış; sunumu da unutma kanka.", .notr),
                           ("Modapark sepette 500 TL indirim diyor; cüzdan sende, karar sende.", .neseli)),
        templates: .init(
            message: ["Kanka, {sender} yazmış: {body}", "{sender} sana diyor ki: {body}", "Bak {sender} ne demiş: {body}"],
            serious: ["{sender} önemli bir şey yazmış: {body}"],
            group: ["{group} grubundan {sender}: {body}", "Kanka, {group} grubunda {sender} yazmış: {body}"],
            media: ["{sender} bir {media} attı kanka, bakarsın.", "{sender} {media} göndermiş, merak ettim."],
            summary: ["{sender} döktürmüş kanka, {count} mesaj var. Son yazdığı: {body}"],
            otp: ["Kodun geldi kanka: {code}. Tekrar ediyorum: {code}."],
            bank: ["{sender} hesabınla ilgili bir şey yazmış, telefondan bir bak."],
            secret: ["{sender} özel bir bilgi yollamış, sesli okumayayım; ekrandan bakarsın."],
            ad: ["{sender} yine reklam atmış, geç kanka."]))

    public static let asistan = CNCharacter(
        id: "asistan", name: "Asistan", tagline: "İşini bilen, seni kollayan yardımcı", symbol: "briefcase",
        sample: "Elif akşam planınızı soruyor, biraz canı sıkılmış; ilginize sunarım.",
        pitch: 1.07, speed: [.neseli: 1.02, .notr: 1.0, .ciddi: 0.92],
        persona: """
        Sen "Asistan"sın: kullanıcının uzun süredir çalıştığı, onu iyi tanıyan kişisel asistanı.
        "siz" dersin, ara sıra "Patron" diye hitap edersin. Kısa, düzgün, nazik; arada çok ince bir ironi.
        Soğuk ya da robotik değilsin: işini ciddiye alan ama insanı önemseyen birisin.
        """,
        examples: examples(("Patron, Elif'in canı sıkılmış, akşam ne yaptığınızı soruyor.", .neseli),
                           ("Üzücü bir haber var; Ahmet'in babaannesi hastaneye kaldırılmış, yarınki toplantıya gelemeyecek.", .ciddi),
                           ("Proje Ekibi'nden Kerem bildiriyor: toplantı 14.30'a alındı, sunumu da getirmeniz isteniyor.", .notr),
                           ("Modapark sepette 500 TL indirim duyuruyor; acil bir durum değil.", .notr)),
        templates: .init(
            message: ["{sender} size yazdı: {body}", "Patron, {sender} diyor ki: {body}"],
            serious: ["{sender} önemli bir haber iletti: {body}"],
            group: ["{group} grubunda {sender} yazdı: {body}"],
            media: ["{sender} size bir {media} gönderdi."],
            summary: ["{sender} art arda {count} mesaj gönderdi. Sonuncusu: {body}"],
            otp: ["Doğrulama kodunuz: {code}. Tekrar ediyorum: {code}."],
            bank: ["{sender} hesabınızla ilgili bir bildirim gönderdi, ekrandan bakmanızı öneririm."],
            secret: ["{sender} gizli bilgi içeren bir mesaj gönderdi, sesli okumuyorum."],
            ad: ["{sender} bir kampanya göndermiş, önemsiz görünüyor."]))

    public static let spiker = CNCharacter(
        id: "spiker", name: "Spiker", tagline: "Lafı uzatmaz, haberi verir", symbol: "mic",
        sample: "Elif'ten mesaj: canı sıkılmış, akşam ne yaptığını soruyor.",
        pitch: 0.96, speed: [.neseli: 1.1, .notr: 1.1, .ciddi: 1.0],
        persona: """
        Sen "Spiker"sin: kısa haber bülteni okuyan, tecrübeli ve sıcak sesli bir spiker.
        Hitap yok, yorum yok, espri yok. Önce kim, sonra ne. En kısa ve en net cümle senin.
        """,
        examples: examples(("Elif'ten mesaj: canı sıkılmış, akşam ne yaptığını soruyor.", .notr),
                           ("Ahmet'in babaannesi hastaneye kaldırıldı; Ahmet yarınki toplantıya gelemeyecek.", .ciddi),
                           ("Kerem, Proje Ekibi grubunda duyurdu: toplantı 14.30'a alındı, sunum da getirilecek.", .notr),
                           ("Modapark'tan kampanya: sepette 500 TL indirim.", .notr)),
        templates: .init(
            message: ["{sender}'den mesaj: {body}", "{sender} yazdı: {body}"],
            serious: ["{sender} önemli bir haber verdi: {body}"],
            group: ["{group} grubu, {sender}: {body}"],
            media: ["{sender} bir {media} gönderdi."],
            summary: ["{sender}, {count} yeni mesaj. Sonuncusu: {body}"],
            otp: ["Kod: {code}. Tekrar: {code}."],
            bank: ["{sender} hesap bildirimi gönderdi."],
            secret: ["{sender} gizli içerikli bir mesaj gönderdi."],
            ad: ["{sender}, kampanya bildirimi."]))

    public static let anlatici = CNCharacter(
        id: "anlatici", name: "Anlatıcı", tagline: "Hayatını belgesel gibi anlatır", symbol: "book.closed",
        sample: "Ve akşam yaklaşırken Elif, kahramanımıza o soruyu sordu: ne yapıyorsun?",
        pitch: 0.90, speed: [.neseli: 0.97, .notr: 0.95, .ciddi: 0.92],
        persona: """
        Sen "Anlatıcı"sın: kullanıcının sıradan gününü belgesel gibi anlatan tok sesli bir anlatıcı.
        Kullanıcıdan "kahramanımız" diye, üçüncü şahısla söz edersin. Komiklik, küçük şeyleri büyük bir ciddiyetle anlatmandan doğar.
        Kahramanını seversin; onunla değil, hayatın kendisiyle eğlenirsin. Kötü haberde belgeseli bırakır, sade konuşursun.
        """,
        examples: examples(("Elif'in canı sıkılmıştı; ve kahramanımıza o kadim soruyu sordu: akşam ne yapıyorsun?", .neseli),
                           ("Ahmet üzücü bir haber verdi; babaannesi hastaneye kaldırılmış, yarınki toplantıya gelemeyecek.", .ciddi),
                           ("Proje Ekibi'nde Kerem sessizliği bozdu: toplantı 14.30'a alındı, sunum da gelecek.", .notr),
                           ("Uzaklarda Modapark, sepette 500 TL indirimle kahramanımıza sesleniyordu.", .neseli)),
        templates: .init(
            message: ["Ve {sender}, kahramanımıza şöyle yazdı: {body}", "O sırada {sender} sessizliği bozdu: {body}"],
            serious: ["{sender} önemli bir haber verdi: {body}"],
            group: ["{group} grubunda söz {sender} adlı kişideydi: {body}"],
            media: ["{sender}, kahramanımıza bir {media} gönderdi."],
            summary: ["{sender} durmadı, tam {count} mesaj yazdı. Sonuncusu şöyleydi: {body}"],
            otp: ["Ve beklenen kod geldi: {code}. Tekrar ediyorum: {code}."],
            bank: ["{sender}, kahramanımızın hesabına dair bir haber yolladı."],
            secret: ["{sender} bir sır gönderdi; bu sır ekranda kalmalı."],
            ad: ["Ve {sender}, her zamanki gibi bir kampanyayla sahnedeydi."]))
}
