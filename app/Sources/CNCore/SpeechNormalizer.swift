import Foundation

/// Yazıyı kulağa okunacak hale getirir: "Saat 13.00'te 3.000 TL" → "saat on üçte üç bin lira".
/// EMA'nın kullandığı normalizer-tr bir Rust/Python paketi; uygulamaya gömmek yerine bildirimlerde
/// geçen kalıpları kapsayan bu küçük sürüm yazıldı.
public enum SpeechNormalizer {
    static let ones = ["", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz"]
    static let tens = ["", "on", "yirmi", "otuz", "kırk", "elli", "altmış", "yetmiş", "seksen", "doksan"]
    static let months = ["ocak", "şubat", "mart", "nisan", "mayıs", "haziran", "temmuz", "ağustos", "eylül", "ekim", "kasım", "aralık"]

    public static func number(_ n: Int) -> String {
        if n == 0 { return "sıfır" }
        if n < 0 { return "eksi " + number(-n) }
        var parts: [String] = [], rest = n
        for (value, name) in [(1_000_000_000_000, "trilyon"), (1_000_000_000, "milyar"), (1_000_000, "milyon"), (1000, "bin")] where rest >= value {
            let count = rest / value
            parts.append(value == 1000 && count == 1 ? name : number(count) + " " + name)
            rest %= value
        }
        if rest >= 100 {
            parts.append(rest / 100 == 1 ? "yüz" : ones[rest / 100] + " yüz")
            rest %= 100
        }
        if rest >= 10 { parts.append(tens[rest / 10]) }
        if rest % 10 > 0 { parts.append(ones[rest % 10]) }
        return parts.joined(separator: " ")
    }

    public static func digits(_ s: String) -> String {
        s.compactMap { $0.wholeNumberValue }.map { $0 == 0 ? "sıfır" : ones[$0] }.joined(separator: ", ")
    }

    public static func ordinal(_ n: Int) -> String {
        let word = number(n)
        let endings = ["bir": "birinci", "iki": "ikinci", "üç": "üçüncü", "dört": "dördüncü", "beş": "beşinci", "altı": "altıncı",
                       "yedi": "yedinci", "sekiz": "sekizinci", "dokuz": "dokuzuncu", "on": "onuncu", "yirmi": "yirminci", "otuz": "otuzuncu",
                       "kırk": "kırkıncı", "elli": "ellinci", "altmış": "altmışıncı", "yetmiş": "yetmişinci", "seksen": "sekseninci",
                       "doksan": "doksanıncı", "yüz": "yüzüncü", "bin": "bininci", "milyon": "milyonuncu", "sıfır": "sıfırıncı"]
        var parts = word.split(separator: " ").map(String.init)
        if let last = parts.popLast() { parts.append(endings[last] ?? last) }
        return parts.joined(separator: " ")
    }

    /// "3.000" → 3000, "1.250,50" → (1250, "50")
    static func amount(_ s: String) -> String {
        let halves = s.split(separator: ",", maxSplits: 1).map(String.init)
        var whole = halves[0], fraction = halves.count > 1 ? halves[1] : ""
        // "3.50" gibi: noktadan sonra 3 hane yoksa ondalıktır
        if fraction.isEmpty, let dot = whole.lastIndex(of: "."), whole.distance(from: dot, to: whole.endIndex) != 4 {
            fraction = String(whole[whole.index(after: dot)...])
            whole = String(whole[..<dot])
        }
        whole = whole.replacingOccurrences(of: ".", with: "")
        guard whole.count <= 15, let w = Int(whole) else { return digits(whole) }
        let f = fraction.count <= 6 ? Int(fraction) ?? 0 : 0
        guard f > 0 else { return number(w) }
        if fraction == "5" { return (w == 0 ? "yarım" : number(w) + " buçuk") }
        let zeros = fraction.prefix { $0 == "0" }.map { _ in "sıfır " }.joined()
        return number(w) + " virgül " + zeros + number(f)
    }

    static func money(_ s: String, _ unit: String, _ sub: String) -> String {
        let spoken = amount(s)
        if let r = spoken.range(of: " virgül ") {
            let raw = s.split(whereSeparator: { $0 == "," || $0 == "." }).last.map(String.init) ?? "0"
            if raw.count != 2 { return spoken + " " + unit }
            let cents = Int(raw) ?? 0
            return spoken[..<r.lowerBound] + " \(unit) " + number(cents) + " \(sub)"
        }
        return spoken + " " + unit
    }

    static let units: [(String, String)] = [
        ("dk", "dakika"), ("sn", "saniye"), ("sa", "saat"), ("km", "kilometre"), ("kg", "kilo"), ("gr", "gram"), ("cm", "santim"), ("mt", "metre"),
        ("m²", "metrekare"), ("m2", "metrekare"), ("lt", "litre"), ("ml", "mililitre"), ("°c", "derece"), ("°", "derece"),
    ]
    /// Mesajlaşma dilindeki kısaltmalar yazıldığı gibi değil, söylendiği gibi okunur.
    static let chat: [String: String] = [
        "nbr": "naber", "slm": "selam", "mrb": "merhaba", "mrhb": "merhaba", "tmm": "tamam", "tm": "tamam", "tşk": "teşekkürler", "tsk": "teşekkürler",
        "tşkler": "teşekkürler", "kib": "kendine iyi bak", "aeo": "allaha emanet ol", "bknz": "bakınız", "bkz": "bakınız", "nerdesin": "neredesin",
        "nolur": "ne olur", "nası": "nasıl", "cvp": "cevap", "msj": "mesaj", "tlf": "telefon", "yrn": "yarın", "bgn": "bugün", "gnydn": "günaydın", "syg": "saygılar",
    ]
    static let abbreviations: [(String, String)] = [
        ("vb", "ve benzeri"), ("vs", "vesaire"), ("örn", "örneğin"), ("dr", "doktor"), ("prof", "profesör"), ("doç", "doçent"),
        ("av", "avukat"), ("sn", "sayın"), ("tel", "telefon"), ("no", "numara"), ("cad", "cadde"), ("sok", "sokak"), ("mah", "mahalle"),
    ]
    static let letterNames: [Character: String] = [
        "a": "a", "b": "be", "c": "ce", "ç": "çe", "d": "de", "e": "e", "f": "fe", "g": "ge", "ğ": "yumuşak ge", "h": "he", "ı": "ı",
        "i": "i", "j": "je", "k": "ka", "l": "le", "m": "me", "n": "ne", "o": "o", "ö": "ö", "p": "pe", "q": "kü", "r": "re", "s": "se",
        "ş": "şe", "t": "te", "u": "u", "ü": "ü", "v": "ve", "w": "dabıl yu", "x": "iks", "y": "ye", "z": "ze",
    ]
    /// Tek tek harf olarak okunacak kısaltmalar.
    static let spelledOut: Set<String> = ["ytü", "itü", "pdf", "ytu", "kvkk", "ptt", "tc", "sms", "usb", "hdmi", "gb", "mb", "kpss", "yks", "tyt", "ayt"]
    /// Türkçe harflerle yazınca doğru okunan yabancı kelimeler.
    static let foreign: [(String, String)] = [
        ("whatsapp", "vatsap"), ("zoom", "zum"), ("deadline", "dedlayn"), ("meeting", "miting"), ("mail", "meyl"), ("online", "onlayn"),
        ("offline", "oflayn"), ("youtube", "yutub"), ("teams", "tiims"), ("google", "gugıl"), ("update", "apdeyt"), ("link", "link"),
        ("premium", "premyum"), ("feedback", "fidbek"), ("call", "kol"), ("weekend", "vikend"), ("okay", "okey"), ("ok", "okey"),
        ("file", "fayl"), ("team", "tiim"), ("github", "githab"), ("instagram", "instagram"), ("slack", "slek"), ("project", "procekt"),
    ]

    public static func normalize(_ input: String) -> String {
        typealias T = TurkishText
        var s = T.stripEmoji(input)
        for (a, b) in [("’", "'"), ("‘", "'"), ("“", "\""), ("”", "\""), ("–", "-"), ("—", ", "), ("…", "...")] {
            s = s.replacingOccurrences(of: a, with: b)
        }
        s = T.replace(s, T.urlPattern) { _ in "bir link" }
        s = T.replace(s, #"(?<=^|\s)[:;=]-?[()DdPp3*/|]+(?=\s|$)|<3"#) { _ in "" }
        s = T.lower(s)
        let ek = #"(?:'([a-zçğıöşü]+))?"#
        let num = #"(\d{1,3}(?:\.\d{3})+(?:,\d+)?|\d+(?:[.,]\d+)?)"#
        func join(_ base: String, _ suffix: String?) -> String { base + (suffix ?? "") }

        // Tarih: 24.12.2026 / 24/12/2026
        s = T.replace(s, #"\b(\d{1,2})[./](\d{1,2})[./](\d{4})\b"# + ek) { g in
            guard let d = Int(g[1]!), let m = Int(g[2]!), (1...12).contains(m), (1...31).contains(d) else { return g[0]! }
            return join("\(number(d)) \(months[m - 1]) \(number(Int(g[3]!)!))", g[4])
        }
        // Para ve yüzde
        for (pattern, unit, sub) in [(#"(?:tl\b|₺|lira\b)"#, "lira", "kuruş"), (#"(?:\$|usd\b|dolar\b)"#, "dolar", "sent"), (#"(?:€|eur\b|euro\b)"#, "euro", "sent")] {
            s = T.replace(s, "(?<![\\d.,])" + num + #"\s*"# + pattern + ek) { join(money($0[1]!, unit, sub), $0[2]) }
        }
        for (sign, unit, sub) in [("₺", "lira", "kuruş"), ("\\$", "dolar", "sent"), ("€", "euro", "sent")] {
            s = T.replace(s, sign + #"\s*"# + num + ek) { join(money($0[1]!, unit, sub), $0[2]) }
        }
        s = T.replace(s, "%\\s*" + num + ek) { join("yüzde " + amount($0[1]!), $0[2]) }
        s = T.replace(s, num + "\\s*%" + ek) { join("yüzde " + amount($0[1]!), $0[2]) }
        // Telefon ve uzun numaralar rakam rakam
        s = T.replace(s, #"(\+?\b\d[\d ]{8,}\d\b)"# + ek) { join(digits($0[1]!), $0[2]) }
        // Saat: 13.00, 14:30
        s = T.replace(s, #"(?<![\d.,:])([01]?\d|2[0-3])[.:]([0-5]\d)(?![\d:]|[.,]\d)"# + ek) { g in
            let h = Int(g[1]!)!, m = Int(g[2]!)!
            return join(m == 0 ? number(h) : number(h) + " " + (m < 10 ? "sıfır " : "") + number(m), g[3])
        }
        // Birimler: "2 dk'ya" → "iki dakikaya"
        for (short, long) in units {
            s = T.replace(s, "(?<=\\d)\\s*" + short + "(?![\\p{L}])\\.?" + ek) { join(" " + long, $0[1]) }
        }
        // Sıra: "2. sınıf"
        s = T.replace(s, #"\b(\d{1,4})\.(?=\s+[a-zçğıöşü])"#) { ordinal(Int($0[1]!)!) }
        // Aralık: "10-12"
        s = T.replace(s, #"\b(\d{1,4})\s*-\s*(\d{1,4})\b"#) { number(Int($0[1]!)!) + " " + number(Int($0[2]!)!) }
        // Baştaki sıfırlı sayılar kimlik gibidir
        s = T.replace(s, #"\b0\d+\b"#) { digits($0[0]!) }
        s = T.replace(s, #"(?<![a-zçğıöşü])"# + num + ek) { join(amount($0[1]!), $0[2]) }
        s = T.replace(s, #"\d+"#) { " " + ($0[0]!.count > 9 ? digits($0[0]!) : number(Int($0[0]!)!)) + " " }

        for (short, long) in abbreviations {
            s = T.replace(s, "(?<![\\p{L}])\(short)\\.(?=\\s|,|$)") { _ in long }
        }
        s = T.replace(s, #"[\p{L}]+(?:'[\p{L}]+)?"#) { g in
            let token = g[0]!, parts = token.split(separator: "'", maxSplits: 1).map(String.init)
            let suffix = parts.count > 1 ? parts[1] : ""
            let ascii = parts[0].replacingOccurrences(of: "ı", with: "i")
            if let said = chat[parts[0]] { return said + suffix }
            if spelledOut.contains(parts[0]) || spelledOut.contains(ascii) {
                return (spelledOut.contains(parts[0]) ? parts[0] : ascii).compactMap { letterNames[$0] }.joined(separator: " ") + suffix
            }
            if let hit = foreign.first(where: { $0.0 == ascii }) { return hit.1 + suffix }
            return token
        }
        for (a, b) in [("&", " ve "), ("+", " artı "), ("@", " et "), ("#", " "), ("/", " "), ("_", " "), ("*", " "), ("(", ", "), (")", ", "), ("[", " "), ("]", " ")] {
            s = s.replacingOccurrences(of: a, with: b)
        }
        s = T.replace(s, #"\s+([,.!?;:])"#) { $0[1]! }
        s = T.replace(s, #"([!?])[!?]+"#) { $0[1]! }
        s = T.replace(s, #",\s*(?=[,.!?])"#) { _ in "" }
        s = T.replace(s, #"^[\s,.]+|[\s,]+$"#) { _ in "" }
        return T.collapse(s)
    }
}
