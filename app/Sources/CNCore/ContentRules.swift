import Foundation

/// Buluta gitmeden önce çalışan yerel kurallar (ADR-0006). Şüphede hassas sayılır.
public enum SensitivityClassifier {
    static let codeWords = ["kod", "code", "sifre", "otp", "dogrulama", "giris", "onay", "verif", "pin", "parola", "password", "passcode", "login"]
    static let secretWords = ["sifre", "parola", "password", "passcode", "cvv", "iban"]
    static let banks = ["garanti", "is bankasi", "isbank", "akbank", "yapi kredi", "ykb", "ziraat", "qnb", "enpara", "papara", "halkbank",
                        "vakifbank", "denizbank", "teb", "ing", "kuveyt turk", "albaraka", "finansbank", "odeabank", "fibabanka", "sekerbank",
                        "turkiye finans", "hsbc", "burgan", "ininal", "paycell", "tosla", "midas", "maximum", "bonus", "worldcard", "bankkart"]
    static let moneyWords = ["hesab", "harcama", "odeme", "kart", "havale", "eft", "fast", "bakiye", "borc", "ekstre", "limit", "iban", "transfer", "provizyon"]

    public static func classify(_ n: CNNotification) -> Sensitivity {
        let body = TurkishText.fold(n.body), sender = TurkishText.fold(n.sender ?? "")
        if code(in: n.body) != nil, codeWords.contains(where: body.contains) { return .otp }
        let senderWords = " " + TurkishText.words(sender).joined(separator: " ") + " "
        if n.group == nil, banks.contains(where: { senderWords.contains(" \($0) ") }) || senderWords.contains("bank") { return .banking }
        let hasMoney = !TurkishText.matches(body, #"\d\s*(?:tl\b|₺|lira|usd|eur|\$|€)"#).isEmpty
        if hasMoney, moneyWords.contains(where: body.contains), !looksLikeAd(n) { return .banking }
        if secretWords.contains(where: body.contains) { return .secret }
        if !TurkishText.matches(body, #"\btr\d{2}[ \d]{12,}|\b\d{4}[ -]\d{4}[ -]\d{4}[ -]\d{4}\b|\b\d{16}\b"#).isEmpty { return .banking }
        return .normal
    }

    /// Mesajdaki doğrulama kodu: 4–8 rakam ("482 915", "G-482915" dahil).
    public static func code(in body: String) -> String? {
        let candidates = TurkishText.matches(body, #"(?<![\d.,:/])(\d{3}[ -]\d{3,4}|\d{4,8})(?![\d:/]|[.,]\d)"#).compactMap { $0[1] }
        let codes = candidates.map { $0.filter(\.isNumber) }
        return codes.first { $0.count >= 5 } ?? codes.first
    }

    static func looksLikeAd(_ n: CNNotification) -> Bool { AdDetector.isAd(n) }
}

public enum AdDetector {
    static let words = ["indirim", "kampanya", "firsat", "kupon", "hediye ceki", "sepette", "bedava", "ucretsiz kargo", "premium", "son gun", "kacirma", "cekilis", "tiklayin", "b0", "mersis", "ret yaz"]

    public static func isAd(_ n: CNNotification) -> Bool {
        guard n.group == nil else { return false }
        let body = TurkishText.fold(n.body), sender = n.sender ?? ""
        let letters = sender.filter(\.isLetter)
        let shouting = letters.count >= 3 && !letters.contains(where: \.isLowercase)
        let hits = words.filter(body.contains).count
        let link = !TurkishText.matches(n.body, TurkishText.urlPattern).isEmpty
        return (shouting && hits >= 1) || (link && hits >= 1) || hits >= 3
    }
}

/// Ciddi haber sözlüğü. LLM kapalıyken tonu bu belirler; açıkken de ikinci emniyet olarak kullanılır.
public enum SeriousnessDetector {
    static let stems = ["hastane", "vefat", "kaybettik", "oldu haberi", "cenaze", "bassagligi", "basiniz sagolsun", "kaza ", "kaza gecir", "kazasi", "ambulans", "acil", "hemen ara",
                        "ameliyat", "yogun bakim", "kanser", "deprem", "yangin", "dolandir", "calindi", "intihar", "kalp krizi", "felc", "isten cikar",
                        "ayrilalim", "ayrilmak ist", "bitti aramiz", "kotu haber", "fenalas", "bayildi", "mekani cennet", "rahmetli", "hayatini kaybet", "tahlil sonuc"]

    /// `crowd`: kalabalık ders grubunda "acil not lazım" acil haber sayılmaz.
    public static func isSerious(_ body: String, crowd: Bool = false) -> Bool {
        let b = TurkishText.fold(body) + " "
        // "öldü" sadeleşince "oldu" ile karışır, o yüzden harfleriyle aranır. "öldüm, öldük" lafın gelişi; "şarjım öldü" de haber değil.
        let own = body.lowercased(with: Locale(identifier: "tr_TR"))
        if own.range(of: #"(?<!\p{L})(öldü|ölmüş|öldüler|ölmüşler)(?!\p{L})"#, options: .regularExpression) != nil,
           own.range(of: #"(?<!\p{L})(şarj|pil|telefon|batarya|bilgisayar|laptop|kulaklı|internet)"#, options: .regularExpression) == nil { return true }
        return stems.contains { !(crowd && $0 == "acil") && b.contains($0) }
    }
}

/// "Şfnslcösllc", "sjsjsj", "ahahaha": klavyeye basarak gülme. Harf harf okunmasın diye gülme simgesine çevrilir.
public enum LaughDetector {
    public static func clean(_ body: String) -> String {
        TurkishText.replace(body, #"\S+"#) { m in m[0].map { isLaugh($0) ? "😂" : $0 } ?? "" }
    }
    static func isLaugh(_ word: String) -> Bool {
        let w = TurkishText.fold(word).trimmingCharacters(in: .punctuationCharacters)
        guard w.count >= 4, w.allSatisfy(\.isLetter) else { return false }
        if w.range(of: #"^h?(ah){2,}a?$|^(ha){2,}h?$|^(he){2,}h?$|^(ja){2,}j?$|^r?andom+$"#, options: .regularExpression) != nil { return true }
        // Yan yana 5 ünsüz ve neredeyse hiç sesli yok ("kontrplak" ve "Schwarz" gülme değil)
        let vowels = w.filter { "aeiou".contains($0) }.count
        return w.count >= 6 && vowels * 5 < w.count && w.range(of: "[bcdfghjklmnpqrstvwxyz]{5}", options: .regularExpression) != nil
    }
}

public enum MediaDetector {
    /// Bildirim sadece bir medya mesajıysa Türkçe adını döndürür.
    public static func kind(_ body: String) -> String? {
        let b = TurkishText.collapse(TurkishText.fold(TurkishText.stripEmoji(body)))
        guard b.count <= 40 else { return nil }
        let table: [(String, String)] = [("photo", "fotoğraf"), ("fotograf", "fotoğraf"), ("sticker", "çıkartma"), ("cikartma", "çıkartma"),
                                         ("video", "video"), ("voice message", "ses kaydı"), ("sesli mesaj", "ses kaydı"), ("audio", "ses kaydı"),
                                         ("gif", "gif"), ("document", "belge"), ("belge", "belge"), ("location", "konum"), ("konum", "konum")]
        guard b.hasPrefix("sent ") || b.hasPrefix("voice message") || b.split(separator: " ").count <= 2 || b.hasSuffix("gonderdi") else { return nil }
        return table.first { b.contains($0.0) }?.1
    }
}
