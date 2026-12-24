import Foundation

/// Kullanıcının yazdığı tarz dosyası (md). Kod buradan kuralları çıkarır; metnin ilgili bölümleri modele gider.
public struct StyleGuide: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        public var name: String
        public var character: String?
        public var spokenName: String
        /// Adı asla söylenmeyen ve modele hiç gönderilmeyen grup
        public var secret = false
        public var story = false
        /// Ayar olmayan serbest satırlar; modele gider
        public var notes = ""
    }
    /// Yalnızca belirli konular geçince okunan kalabalık gruplar
    public struct Course: Sendable, Equatable {
        public var groups: [String]
        public var keywords: [String]
    }

    public private(set) var always = ""
    public private(set) var characters: [String: String] = [:]
    public private(set) var story = ""
    public private(set) var summary = ""
    public private(set) var secretGroupRules = ""
    public private(set) var people: [Entry] = []
    public private(set) var groups: [Entry] = []
    public private(set) var course: Course?
    public private(set) var defaultCharacter = "asistan"
    public private(set) var newTopic: TimeInterval = 60 * 60
    public private(set) var longGap: TimeInterval = 15 * 60
    public private(set) var quiet: TimeInterval = 3 * 60
    public private(set) var chattyLimit = 15
    private var dictionary: [[String]] = []

    static let defaultAlways = ["Genel tarzım", "Kelimelerim", "Kim okuyacak", "Cümle girişleri", "Hitaplar", "Yasaklar", "Örnekler"]
    static let settingKeys = ["karakter", "okunacak ad", "hikaye bagi", "grup adi", "uyeler", "bildirimde ", "adin devaminda"]

    private struct Section { var title: String; var intro: [String] = []; var parts: [(title: String, lines: [String])] = []; var all: [String] = [] }

    public init?(markdown: String) {
        var sections: [Section] = []
        for raw in markdown.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("# ") { sections.append(Section(title: String(line.dropFirst(2)))); continue }
            guard !sections.isEmpty else { continue }
            let i = sections.count - 1
            // "Taslak, düzeltmen gerekiyor" gibi yazara notlar modele gitmesin
            if line.hasPrefix("**"), TurkishText.fold(line).contains("duzeltmen gerek") { continue }
            sections[i].all.append(line)
            if line.hasPrefix("## ") { sections[i].parts.append((String(line.dropFirst(3)), [])) }
            else if sections[i].parts.isEmpty { sections[i].intro.append(line) }
            else { sections[i].parts[sections[i].parts.count - 1].lines.append(line) }
        }
        func find(_ title: String) -> Section? { sections.first { TurkishText.fold($0.title) == TurkishText.fold(title) } }
        func text(_ lines: [String]) -> String { lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) }
        func number(_ s: Section?, after key: String) -> Int? {
            s?.all.first { TurkishText.fold($0).contains(key) }.flatMap { l in
                TurkishText.matches(String(TurkishText.fold(l).components(separatedBy: key).last ?? ""), #"\d+"#).first?[0].flatMap(Int.init)
            }
        }

        for p in find("Kişiler")?.parts ?? [] { people.append(Self.entry(p.title, p.lines)) }
        let g = find("Gruplar")
        for p in g?.parts ?? [] {
            let keywords = p.lines.filter { TurkishText.fold($0).contains("geciyorsa") }.flatMap { TurkishText.matches($0, #"["“]([^"”]+)["”]"#).compactMap { $0[1] } }
            if keywords.isEmpty { groups.append(Self.entry(p.title, p.lines)); continue }
            let more = p.lines.first { TurkishText.fold($0).contains("icin ayni kural") }.map {
                $0.replacingOccurrences(of: "için aynı kural.", with: "").replacingOccurrences(of: "için aynı kural", with: "")
                    .replacingOccurrences(of: " ve ", with: ",").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            } ?? []
            course = Course(groups: (course?.groups ?? []) + [p.title] + more, keywords: (course?.keywords ?? []) + keywords)
        }
        guard !people.isEmpty || !groups.isEmpty || course != nil else { return nil }

        let wanted = find("Nasıl okunur")?.all.first { TurkishText.fold($0).contains("her istekte gider") }?.components(separatedBy: ":").last?
            .replacingOccurrences(of: "*", with: "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } ?? Self.defaultAlways
        always = wanted.compactMap(find).map { "# \($0.title)\n\(text($0.all))" }.joined(separator: "\n\n")
        // Gizli grup adları hiçbir metinde kalmaz
        for e in groups where e.secret { always = always.replacingOccurrences(of: e.name, with: "grup", options: .caseInsensitive) }
        secretGroupRules = text(g?.intro ?? [])

        if let c = find("Karakterler") {
            for p in c.parts {
                guard let id = CNCharacter.id(named: p.title) else { continue }
                characters[id] = "# Karakterin: \(p.title)\n" + Self.column(p.title, in: c.intro) + text(p.lines)
            }
        }
        story = find("Hikâye devam ederken").map { "# \($0.title)\n" + text($0.all) } ?? ""
        summary = find("Konuşma özeti").map { "# \($0.title)\n" + text($0.all) } ?? ""

        if let row = find("Kim okuyacak")?.all.first(where: { TurkishText.fold($0).contains("geri kalan herkes") }) {
            defaultCharacter = CNCharacter.all.first { $0.id != "anlatici" && TurkishText.fold(row).contains(TurkishText.fold($0.name)) }?.id ?? defaultCharacter
        }
        let minutes = { (n: Int?, d: TimeInterval) in n.map { TimeInterval($0 * 60) } ?? d }
        newTopic = minutes(number(find("Hikâye devam ederken"), after: "yeni konu sayilsin"), newTopic)
        longGap = minutes(number(find("Hikâye devam ederken"), after: "uzun ara:"), longGap)
        quiet = minutes(number(find("Konuşma özeti"), after: "bitis"), quiet)
        if let m = g?.all.lazy.compactMap({ TurkishText.matches(TurkishText.fold($0), #"(\d+) mesaji gecerse"#).first?[1] }).first, let n = Int(m) { chattyLimit = n }

        for s in sections {
            for p in s.parts where TurkishText.fold(p.title).contains("seslendirme sozlugu") {
                for row in p.lines.compactMap(Self.cells) where row.count == 2 && TurkishText.fold(row[0]) != "yazilan" {
                    let a = row[0].components(separatedBy: ", "), b = row[1].components(separatedBy: ", ")
                    if a.count == b.count { dictionary += zip(a, b).map { [$0, $1] } }
                }
            }
        }
    }

    private static func cells(_ line: String) -> [String]? {
        guard line.hasPrefix("|"), !line.contains("|--") else { return nil }
        return line.split(separator: "|", omittingEmptySubsequences: false).dropFirst().dropLast().map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// Karşılaştırma tablosundan tek karakterin sütunu: "Tempo: Hızlı"
    private static func column(_ name: String, in lines: [String]) -> String {
        let rows = lines.compactMap(cells)
        guard let i = rows.first?.firstIndex(of: name) else { return "" }
        return rows.dropFirst().filter { $0.count > i }.map { "- \($0[0]): \($0[i])\n" }.joined()
    }

    private static func entry(_ name: String, _ lines: [String]) -> Entry {
        var e = Entry(name: name, spokenName: name), notes: [String] = []
        for l in lines where !l.isEmpty {
            let item = l.hasPrefix("- ") ? String(l.dropFirst(2)) : l, folded = TurkishText.fold(item)
            let value = item.components(separatedBy: ":").dropFirst().joined(separator: ":").trimmingCharacters(in: .whitespaces)
            if folded.hasPrefix("karakter:") { e.character = CNCharacter.id(named: value) }
            else if folded.hasPrefix("okunacak ad:") { e.spokenName = value }
            else if folded.hasPrefix("hikaye bagi:") { e.story = TurkishText.fold(value).hasPrefix("acik") }
            else if folded.hasPrefix("grup adi:") { e.secret = TurkishText.fold(value).hasPrefix("okunmaz") }
            else if settingKeys.contains(where: folded.hasPrefix) || folded.contains("mesaji gecerse") || folded.contains("hicbir zaman okunmaz") { continue }
            else { notes.append(l) }
        }
        e.notes = notes.joined(separator: "\n")
        return e
    }

    static func key(_ s: String?) -> String { TurkishText.collapse(TurkishText.fold(TurkishText.stripEmoji(s ?? ""))) }
    private static func matches(_ name: String?, _ entry: String) -> Bool {
        let a = key(name), b = key(entry)
        return !b.isEmpty && (a == b || a.hasPrefix(b + " "))
    }

    public func group(_ n: CNNotification) -> Entry? { n.group.flatMap { g in groups.first { Self.matches(g, $0.name) } } }
    /// Ders grubunun bildirimde görünen adı; duyuru grubunda ad gönderen yerinde de gelebilir.
    public func courseGroup(_ n: CNNotification) -> String? {
        guard let course else { return nil }
        let place = n.group ?? n.sender
        return course.groups.contains { Self.matches(place, $0) } ? place.map { TurkishText.collapse(TurkishText.stripEmoji($0)) } : nil
    }
    /// Kişi kuralları yalnızca özel mesajda ve tanınan gruplarda geçer: ders grubundaki adaş, arkadaşım sayılmaz.
    public func person(_ n: CNNotification) -> Entry? {
        guard n.group == nil || group(n) != nil, courseGroup(n) == nil else { return nil }
        let k = Self.key(n.sender)
        if let exact = people.first(where: { Self.key($0.name) == k }) { return exact }
        // Rehberde soyadıyla, dosyada yalnızca adıyla: "Mert Yılmaz" → "Mert". Dosyada soyadı da yazıyorsa özel mesajda tam eşleşme aranır.
        return people.first { Self.matches(n.sender, n.group == nil ? $0.name : $0.spokenName) }
    }

    /// Tarz dosyası Makara'ya gruplarda kendi yorumunu katma izni veriyor mu?
    public var allowsComments: Bool { TurkishText.fold(characters["makara"] ?? "").contains("gruplarda yorum") }

    public func keyword(in body: String) -> String? {
        // "complex", "komplex" ve "kompleksten" aynı kelimedir
        func norm(_ s: String) -> String { TurkishText.fold(s).replacingOccurrences(of: "x", with: "ks").replacingOccurrences(of: "c", with: "k") }
        let words = TurkishText.words(norm(body))
        return course?.keywords.first { k in words.contains { $0.hasPrefix(norm(k)) } }
    }

    public func containsSecretName(_ text: String) -> Bool {
        let t = " " + TurkishText.words(Self.key(text)).joined(separator: " ") + " "
        return groups.contains { $0.secret && t.contains(" " + TurkishText.words(Self.key($0.name)).joined(separator: " ") + " ") }
    }

    /// TTS'in yanlış okuyacağı kısaltmaları açar: "ztn" → "zaten", "oldugu" → "olduğu".
    public func pronounce(_ text: String) -> String {
        var s = text
        for d in dictionary {
            s = TurkishText.replace(s, #"(?i)(?<![\p{L}\d])"# + NSRegularExpression.escapedPattern(for: d[0]) + #"(?![\p{L}\d])"#) { _ in d[1] }
        }
        return TurkishText.replace(s, #"(?<=\p{L})([dt][ıiuü])g(?=[ıiuü])"#) { "\($0[1]!)ğ" }
    }

    public var description: String {
        let names = course.map { ", \($0.groups.count) ders grubu (\($0.keywords.joined(separator: ", ")))" } ?? ""
        return "\(people.count) kişi, \(groups.count) grup\(names)"
    }

    public static func == (a: StyleGuide, b: StyleGuide) -> Bool {
        a.always == b.always && a.characters == b.characters && a.story == b.story && a.summary == b.summary && a.people == b.people && a.groups == b.groups
            && a.course == b.course && a.defaultCharacter == b.defaultCharacter && a.dictionary == b.dictionary && a.secretGroupRules == b.secretGroupRules
            && [a.newTopic, a.longGap, a.quiet, Double(a.chattyLimit)] == [b.newTopic, b.longGap, b.quiet, Double(b.chattyLimit)]
    }
}

extension CNCharacter {
    static func id(named s: String) -> String? { all.first { TurkishText.fold(s).hasPrefix(TurkishText.fold($0.name)) }?.id }
}
