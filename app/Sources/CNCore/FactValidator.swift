import Foundation

/// LLM cümlesinin olguları koruduğunu deterministik olarak denetler (FR-14, FR-17).
public enum FactValidator {
    public enum Problem: String, Sendable { case empty, tooLong, emoji, link, symbols, missingSender, missingNumber, inventedNumber, jokeOnSerious }
    public static let maxWords = 25

    public static func problems(_ line: SpokenLine, for batch: [CNNotification]) -> [Problem] {
        var out: [Problem] = []
        let text = TurkishText.collapse(line.text)
        let words = text.split(separator: " ")
        if words.isEmpty { return [.empty] }
        if words.count > maxWords { out.append(.tooLong) }
        if TurkishText.hasEmoji(text) { out.append(.emoji) }
        if !TurkishText.matches(text, TurkishText.urlPattern).isEmpty { out.append(.link) }
        if text.contains(where: { "()[]{}*#•".contains($0) }) { out.append(.symbols) }

        let folded = TurkishText.fold(text)
        if let n = batch.last, let first = n.sender.flatMap({ TurkishText.words(TurkishText.fold($0)).first }), !folded.contains(first) {
            out.append(.missingSender)
        }
        // İki taraf da okunuşa çevrilir: "13.00", "13:00" ve "on üç" aynı şeydir
        let source = batch.flatMap { [$0.body, $0.sender ?? "", $0.group ?? ""] }.joined(separator: " . ") + " . \(batch.count)"
        if batch.count < 3, !missing(batch.map(\.body).joined(separator: " . "), in: text).isEmpty { out.append(.missingNumber) }
        if !missing(text, in: source).isEmpty { out.append(.inventedNumber) }
        if batch.contains(where: { SeriousnessDetector.isSerious($0.body) }), line.tone != .ciddi { out.append(.jokeOnSerious) }
        return out
    }

    /// `a` metnindeki rakamla yazılmış sayılardan `b` metninde (rakamla ya da yazıyla) bulunmayanlar.
    static func missing(_ a: String, in b: String) -> [String] {
        let clean = TurkishText.replace(TurkishText.stripEmoji(a), TurkishText.urlPattern) { _ in " " }
        // "dört" ek alınca yumuşar: dördüncü, dörde
        func soft(_ s: String) -> String { s.replacingOccurrences(of: "dörd", with: "dört") }
        let spoken = " " + soft(TurkishText.words(SpeechNormalizer.normalize(b)).joined(separator: " ")) + " "
        return TurkishText.matches(clean, #"\d+(?:[.:,]\d+)*"#).compactMap { $0[0] }
            .map { soft(TurkishText.words(SpeechNormalizer.normalize($0)).joined(separator: " ")) }
            .filter { $0 != "bir" && !spoken.contains(" " + $0) }
    }
}
