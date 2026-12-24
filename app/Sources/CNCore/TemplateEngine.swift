import Foundation

/// LLM olmadan cümle kurar: hassas içerik, çevrimdışı kullanım ve doğrulamadan geçemeyen yanıtlar için.
public enum TemplateEngine {
    static let maxBodyWords = 22

    public static func line(for batch: [CNNotification], character: CNCharacter) -> SpokenLine {
        guard let n = batch.last else { return SpokenLine(text: "", tone: .notr, source: .template, character: character.id) }
        let t = character.templates
        let sensitivity = SensitivityClassifier.classify(n)
        let serious = batch.contains { SeriousnessDetector.isSerious($0.body) }
        var tone: Tone = serious ? .ciddi : .notr
        let options: [String]
        switch sensitivity {
        case .otp: options = t.otp
        case .banking: options = t.bank
        case .secret: options = t.secret
        case .normal:
            if serious { options = t.serious }
            else if batch.count >= 3 { options = t.summary }
            else if MediaDetector.kind(n.body) != nil { options = t.media }
            else if AdDetector.isAd(n) { options = t.ad }
            else if n.group != nil { options = t.group }
            else { options = t.message }
        }
        if sensitivity != .normal { tone = .notr }
        let shown = serious ? batch.first { SeriousnessDetector.isSerious($0.body) } ?? n : n
        let body = batch.count == 2 && !serious ? batch.map { sentence($0.body) }.joined(separator: " ") : shown.body
        var text = options[Int(UInt64(bitPattern: n.recId) % UInt64(options.count))]
        for (key, value) in ["{sender}": senderName(shown), "{group}": n.group ?? "", "{media}": MediaDetector.kind(n.body) ?? "mesaj",
                             "{count}": "\(batch.count)", "{code}": SpeechNormalizer.digits(SensitivityClassifier.code(in: n.body) ?? ""),
                             "{body}": short(body)] {
            text = text.replacingOccurrences(of: key, with: value)
        }
        text = fixAblative(text)
        return SpokenLine(text: TurkishText.collapse(text), tone: tone, source: .template, character: character.id)
    }

    /// Büyük harfle bağıran gönderenleri düzeltir: "HEPSIBURADA" → "Hepsiburada".
    public static func senderName(_ n: CNNotification) -> String {
        guard let s = n.sender, !s.isEmpty else { return n.appName }
        let letters = s.filter(\.isLetter)
        guard letters.count > 4, !letters.contains(where: \.isLowercase) else { return s }
        // Bu adlar genelde Türkçe karaktersiz yazılır; "I" burada "i" demektir
        return s.split(separator: " ").map { $0.prefix(1) + $0.dropFirst().lowercased().replacingOccurrences(of: "i̇", with: "i") }.joined(separator: " ")
    }

    static func sentence(_ s: String) -> String {
        let t = TurkishText.collapse(TurkishText.stripEmoji(s))
        return t.isEmpty || ".!?…".contains(t.last!) ? t : t + "."
    }

    static func short(_ body: String) -> String {
        let words = TurkishText.stripEmoji(body).split(whereSeparator: \.isWhitespace)
        if words.isEmpty { return "bir emoji." }
        guard words.count > maxBodyWords else { return sentence(words.joined(separator: " ")) }
        let cut = words.prefix(maxBodyWords).joined(separator: " ").trimmingCharacters(in: .punctuationCharacters)
        return cut + "... Devamı ekranda."
    }

    /// "Elif'den" → "Elif'ten", "Ayla'den" → "Ayla'dan": ünlü ve ünsüz uyumu.
    static func fixAblative(_ s: String) -> String {
        TurkishText.replace(s, #"([\p{L}\d]+)'den mesaj"#) { g in
            let word = TurkishText.lower(g[1]!)
            let vowel = word.last { "aeıioöuü".contains($0) } ?? "e"
            let hard = word.last.map { "fstkçşhp".contains($0) } ?? false
            return "\(g[1]!)'\(hard ? "t" : "d")\("aıou".contains(vowel) ? "a" : "e")n mesaj"
        }
    }
}
