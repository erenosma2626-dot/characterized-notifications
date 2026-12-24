import Foundation

/// Türkçe'ye özgü küçük metin araçları. Swift'in `lowercased()`'ı "I" → "i" yapar; Türkçede "ı" olmalı.
public enum TurkishText {
    public static func lower(_ s: String) -> String {
        s.replacingOccurrences(of: "İ", with: "i").replacingOccurrences(of: "I", with: "ı").lowercased()
    }

    /// Karşılaştırma için: küçük harf + Türkçe harfler ASCII'ye. "ŞİFRE", "şifre" ve "sifre" aynı olur.
    public static func fold(_ s: String) -> String {
        let map: [Character: Character] = ["ı": "i", "ş": "s", "ğ": "g", "ü": "u", "ö": "o", "ç": "c", "â": "a", "î": "i", "û": "u"]
        return String(lower(s).map { map[$0] ?? $0 })
    }

    public static func words(_ s: String) -> [String] {
        s.split { !($0.isLetter || $0.isNumber) }.map(String.init)
    }

    /// Emoji ve benzeri simgeleri atar; harf, rakam ve noktalama kalır.
    public static func stripEmoji(_ s: String) -> String {
        let kept = s.unicodeScalars.filter { u in
            if u.value < 0x80 { return true }
            if u.properties.isEmojiPresentation || u.properties.isEmojiModifier { return false }
            switch u.value {
            case 0x200B...0x200F, 0x202A...0x202E, 0x2066...0x2069, 0xFE00...0xFE0F, 0x20E3: return false
            case 0x2190...0x21FF, 0x2300...0x2BFF, 0x1F000...0x1FAFF, 0xE0000...0xE007F: return false
            default: return true
            }
        }
        var out = String.UnicodeScalarView()
        out.append(contentsOf: kept)
        return String(out)
    }

    public static func hasEmoji(_ s: String) -> Bool { stripEmoji(s) != s }

    public static func collapse(_ s: String) -> String {
        s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    public static let urlPattern = #"(?i)\b(?:https?://|www\.)\S+|\b[a-z0-9-]+\.(?:com|net|org|link|io|co|me|ly|app|tr)(?:/\S*)?\b"#

    public static func replace(_ s: String, _ pattern: String, _ transform: ([String?]) -> String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return s }
        let ns = s as NSString
        var out = "", last = 0
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let groups = (0..<m.numberOfRanges).map { i -> String? in
                let r = m.range(at: i)
                return r.location == NSNotFound ? nil : ns.substring(with: r)
            }
            out += transform(groups)
            last = m.range.location + m.range.length
        }
        return out + ns.substring(from: last)
    }

    public static func matches(_ s: String, _ pattern: String) -> [[String?]] {
        var found: [[String?]] = []
        _ = replace(s, pattern) { found.append($0); return "" }
        return found
    }
}
