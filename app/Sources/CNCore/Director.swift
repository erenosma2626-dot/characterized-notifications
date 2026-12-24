import Foundation

/// Otomatik modda tek bir okumanın bütün bilgisi. Kim okuyacak, nereden geldi, öncesinde ne vardı: hepsi burada karara bağlanmıştır.
public struct StyleJob: Sendable {
    public enum Kind: String, Sendable { case ordinary, serious, exam, course, summary, plain }
    public enum Story: Equatable, Sendable { case none, ongoing(intro: Bool), afterBreak }
    public enum Chatty: Sendable { case no, onePerson, manyPeople }
    public struct Past: Sendable, Equatable { public var sender, body: String; public var heard: Bool }

    public var batch: [CNNotification]
    public var kind: Kind
    public var character: CNCharacter
    /// Söylenecek gönderen adı ("sş" → "Selin")
    public var sender: String
    /// Söylenebilir grup adı. Gizli gruplarda nil kalır, `inGroup` doğrudur.
    public var place: String?
    public var inGroup = false
    public var notes = ""
    public var past: [Past] = []
    public var lastLines: [String] = []
    public var story = Story.none
    /// Aynı kişinin önceki mesajından bu yana geçen süre
    public var gap: TimeInterval = .infinity
    public var chatty = Chatty.no
    /// `brief`: mesajın yanına kısa tepki. `teaser`: uzun hikâyeyi okumak yerine yorumla haber verme.
    public enum Comment: Sendable { case none, brief, teaser }
    public var comment = Comment.none
    public var keyword: String?
    /// Az önce (başka sohbette bile olsa) kullanılan giriş; aynısı tekrarlanmasın
    public var lastOpening: String?
    var chat = ""
}

/// Otomatik modun durumu: sohbet hafızası, açık ders konuşmaları ve mesaj sayaçları. Yalnızca bellekte durur.
struct Director: Sendable {
    static let memory = 10
    static let maxCollected = 200

    enum Verdict: Equatable { case read, collect, skip }

    private struct Chat { var past: [(id: Int64, sender: String, body: String, at: Date, heard: Bool)] = []; var lines: [String] = [] }
    private struct Counter { var count = 0, last = Date.distantPast, senders: Set<String> = [], told = false, serious = false }
    private struct Talk { var place: String; var keyword: String; var trigger: CNNotification; var messages: [CNNotification] = []; var last: Date }

    let guide: StyleGuide
    private var chats: [String: Chat] = [:]
    private var counters: [String: Counter] = [:]
    private var talks: [String: Talk] = [:]
    private var lastOpening: String?

    init(guide: StyleGuide) { self.guide = guide }

    var nextDeadline: Date? { talks.values.map { $0.last.addingTimeInterval(guide.quiet) }.min() }

    mutating func receive(_ n: CNNotification) -> Verdict {
        guard SensitivityClassifier.classify(n) == .normal else { return guide.courseGroup(n) == nil ? .read : .skip }
        let key = n.conversation
        if let place = guide.courseGroup(n) {
            switch kind(of: n) {
            case .serious, .exam: return .read
            default: break
            }
            if collect(n) { return .collect }
            guard let k = guide.keyword(in: n.body) else { return .skip }
            talks[key] = Talk(place: place, keyword: k, trigger: n, last: n.deliveredAt)
            return .read
        }
        var c = counters[key] ?? Counter()
        if n.deliveredAt.timeIntervalSince(c.last) > guide.quiet { c = Counter() }
        c.count += 1
        c.last = n.deliveredAt
        c.senders.insert(n.sender ?? "")
        c.serious = c.serious || SeriousnessDetector.isSerious(n.body)
        counters[key] = c
        if hasStory(n) {
            var chat = chats[key] ?? Chat()
            if let last = chat.past.last, n.deliveredAt.timeIntervalSince(last.at) >= guide.newTopic { chat = Chat() }
            chat.past.append((n.recId, name(n), TurkishText.collapse(n.body), n.deliveredAt, false))
            chat.past = Array(chat.past.suffix(Self.memory))
            chats[key] = chat
        }
        return .read
    }

    /// Sınav duyurusu sanılıp ders mesajı çıkan bildirim için takip başlatır.
    mutating func receiveAsCourse(_ n: CNNotification) -> Bool {
        guard let place = guide.courseGroup(n), let k = guide.keyword(in: n.body) else { return false }
        talks[n.conversation] = Talk(place: place, keyword: k, trigger: n, last: n.deliveredAt)
        return true
    }

    /// Açık bir ders konuşması varsa mesajı ona ekler.
    mutating func collect(_ n: CNNotification) -> Bool {
        guard var t = talks[n.conversation], n.recId != t.trigger.recId || n != t.trigger else { return false }
        t.messages = Array((t.messages + [n]).suffix(Self.maxCollected))
        t.last = max(t.last, n.deliveredAt)
        talks[n.conversation] = t
        return true
    }

    /// Model "bu ders konusu değil" dediyse takip de biter. Biriken mesajlar döner.
    mutating func cancelTalk(_ n: CNNotification) -> [CNNotification] { talks.removeValue(forKey: n.conversation)?.messages ?? [] }

    /// Süresi dolan konuşmaları kapatır; ardından yazan olmadıysa özet de yoktur.
    mutating func closeQuiet(now: Date) -> [StyleJob] {
        let done = talks.filter { now.timeIntervalSince($0.value.last) >= guide.quiet }.sorted { $0.value.last < $1.value.last }
        return done.compactMap { key, t in
            talks[key] = nil
            guard !t.messages.isEmpty else { return nil }
            var j = StyleJob(batch: t.messages, kind: .summary, character: .find("asistan"), sender: "", place: t.place, inGroup: true)
            j.keyword = t.keyword
            j.past = [.init(sender: firstName(t.trigger), body: t.trigger.body, heard: true)]
            return j
        }
    }

    mutating func job(for batch: [CNNotification], settings: CNSettings) -> StyleJob {
        let n = batch[batch.count - 1], kind = batch.map(kind).max { Self.rank($0) < Self.rank($1) } ?? .ordinary
        let course = guide.courseGroup(n), group = guide.group(n), person = guide.person(n)
        var j = StyleJob(batch: batch, kind: kind, character: character(n, kind: kind, settings: settings), sender: name(n))
        j.inGroup = n.group != nil || course != nil
        j.place = course ?? (group?.secret == true ? nil : n.group.map { TurkishText.collapse(TurkishText.stripEmoji($0)) })
        j.notes = [person?.notes, group?.notes].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
        j.keyword = course == nil ? nil : guide.keyword(in: n.body)
        j.lastOpening = lastOpening
        j.chat = n.conversation
        if course != nil || kind == .plain { return j }

        if let chat = chats[n.conversation] {
            let ids = Set(batch.map(\.recId)), old = chat.past.filter { !ids.contains($0.id) && $0.at <= n.deliveredAt }
            j.past = old.map { .init(sender: $0.sender, body: $0.body, heard: $0.heard) }
            j.lastLines = chat.lines
            if let mine = old.last(where: { $0.sender == j.sender }) {
                let gap = batch[0].deliveredAt.timeIntervalSince(mine.at)
                j.gap = gap
                // "işte sonra" üst üste iki kez gelmesin
                j.story = gap >= guide.longGap ? .afterBreak : .ongoing(intro: !(chat.lines.last.map { TurkishText.fold($0).contains("iste sonra") } ?? false))
            }
        }
        if let c = counters[n.conversation], j.character.id == "makara", kind != .serious, c.count > guide.chattyLimit, !c.told, !c.serious {
            j.chatty = c.senders.count > 1 ? .manyPeople : .onePerson
        }
        if guide.allowsComments, group != nil, j.character.id == "makara", kind == .ordinary, j.chatty == .no, counters[n.conversation]?.serious != true {
            let words = batch.reduce(0) { $0 + $1.body.split(separator: " ").count }
            let justTeased = j.lastLines.last.map(StyleWriter.isTeaser) ?? false
            j.comment = words >= 10 && !justTeased && !batch.contains { AttentionDetector.needsEren($0.body) } ? .teaser : .brief
        }
        return j
    }

    mutating func spoken(_ line: SpokenLine, _ j: StyleJob) {
        lastOpening = TurkishText.collapse(line.text).split(separator: " ").prefix(2).joined(separator: " ")
        if j.chatty != .no { counters[j.chat]?.told = true }
        guard var c = chats[j.chat] else { return }
        let ids = Set(j.batch.map(\.recId))
        for i in c.past.indices where ids.contains(c.past[i].id) { c.past[i].heard = true }
        c.lines = Array((c.lines + [line.text]).suffix(3))
        chats[j.chat] = c
    }

    // MARK: kararlar

    func kind(of n: CNNotification) -> StyleJob.Kind {
        if SensitivityClassifier.classify(n) != .normal { return .plain }
        let course = guide.courseGroup(n) != nil
        if SeriousnessDetector.isSerious(n.body, crowd: course) { return .serious }
        guard course else { return .ordinary }
        return ExamDetector.mayBeAnnouncement(n.body) ? .exam : .course
    }

    private static func rank(_ k: StyleJob.Kind) -> Int { [.plain: 4, .serious: 3, .exam: 2][k] ?? 0 }

    private func character(_ n: CNNotification, kind: StyleJob.Kind, settings: CNSettings) -> CNCharacter {
        if kind == .plain { return .find("spiker") }
        if guide.courseGroup(n) != nil { return .find(kind == .exam ? "spiker" : "asistan") }
        let chosen = settings.personCharacters.first { StyleGuide.key($0.key) == StyleGuide.key(n.group) || StyleGuide.key($0.key) == StyleGuide.key(n.sender) }?.value
        return .find(chosen ?? guide.group(n)?.character ?? guide.person(n)?.character ?? guide.defaultCharacter)
    }

    private func hasStory(_ n: CNNotification) -> Bool {
        if n.group != nil { return guide.group(n)?.story ?? false }
        return guide.person(n)?.story ?? true
    }

    func name(_ n: CNNotification) -> String {
        if let p = guide.person(n) { return p.spokenName }
        return guide.courseGroup(n) == nil ? TurkishText.collapse(TurkishText.stripEmoji(TemplateEngine.senderName(n))) : firstName(n)
    }
    /// Ders grubundaki kişilerin soyadı modele gitmez.
    private func firstName(_ n: CNNotification) -> String {
        n.group == nil ? "" : TurkishText.words(n.sender ?? "").first ?? ""
    }
}

/// Soru, plan, saat ya da istek içeren mesaj "bi bak istersen" diye geçiştirilmez; içeriği söylenir.
enum AttentionDetector {
    private static let words: Set<String> = ["mi", "mu", "misin", "musun", "misiniz", "musunuz", "miyiz", "muyuz", "nerde", "nerede", "hangi", "kac", "kim", "eren",
                                             "yarin", "aksam", "haftaya", "pazartesi", "sali", "carsamba", "persembe", "cuma", "cumartesi", "pazar", "lazim", "gelin", "gelsene", "gelir", "atar", "atsana", "atin",
                                             "bulusalim", "bulusuyoruz", "iptal", "ertelendi", "acil"]
    static func needsEren(_ body: String) -> Bool {
        body.contains("?") || !words.isDisjoint(with: TurkishText.words(TurkishText.fold(body)))
            || !TurkishText.matches(body, #"\d{1,2}[.:]\d{2}|\d['’][dt]?[eaiı]"#).isEmpty || !TurkishText.matches(body, TurkishText.urlPattern).isEmpty
    }
}

public enum ExamDetector {
    private static let stems = ["sinav", "vize", "final", "quiz", "kuiz", "butunleme", "midterm"]
    private static let exact: Set<String> = ["but", "bute", "butte", "butler"]
    private static let questions: Set<String> = ["mi", "mu", "misin", "musun", "miyiz", "muyuz", "misiniz", "musunuz", "nasil", "nasi", "nerde", "nerede", "hangi", "kac", "neler", "ne", "kim"]
    private static let announcing = ["aciklandi", "iptal", "ertelen", "alindi", "degisti", "duyuru", "ilan edil", "yapilacak", "olacaktir"]

    public static func mentionsExam(_ body: String) -> Bool {
        let b = TurkishText.fold(body), w = TurkishText.words(b)
        return w.contains { x in stems.contains(where: x.hasPrefix) || exact.contains(x) }
            || (b.contains("not") && b.contains("aciklandi"))
    }

    /// Sınavdan söz ediyor ve düpedüz bir öğrenci sorusu değil. Son kararı model verir; model yoksa okunur (emin değilsen ilet).
    public static func mayBeAnnouncement(_ body: String) -> Bool {
        guard mentionsExam(body) else { return false }
        let b = TurkishText.fold(body)
        if announcing.contains(where: b.contains) { return true }
        return !b.contains("?") && !TurkishText.words(b).contains(where: questions.contains)
    }
}
