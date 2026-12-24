import Foundation

public protocol LineWriter: Sendable {
    func write(_ batch: [CNNotification], character: CNCharacter) async throws -> SpokenLine
}

public protocol Speaker: Sendable {
    /// Şu an okunabilir mi? (AirPods bağlı mı)
    func isReady() async -> Bool
    /// Cümleyi seslendirir. Dönüş: ilk sesin çıktığı an; okunamadıysa nil.
    func speak(_ line: SpokenLine, character: CNCharacter, speed: Double) async -> Date?
}

/// Tek bir okumanın kaydı. `metadata` bölümü içerik taşımaz ve loglanabilir; metin sadece arayüze gider.
public struct ReadingRecord: Sendable, Identifiable {
    public struct Metadata: Codable, Sendable {
        public var recId: Int64
        public var app, character, tone, source: String
        public var count: Int
        public var fallback: String?
        public var writeMs, totalMs: Int
        public var spoken: Bool

        public init(recId: Int64, app: String, character: String, tone: String, source: String, count: Int, fallback: String?, writeMs: Int, totalMs: Int, spoken: Bool) {
            self.recId = recId
            self.app = app
            self.character = character
            self.tone = tone
            self.source = source
            self.count = count
            self.fallback = fallback
            self.writeMs = writeMs
            self.totalMs = totalMs
            self.spoken = spoken
        }
    }
    /// Model devredeyken hazır kalıp okunduysa nedeni; kullanıcıya gösterilir.
    public var templateReason: String? {
        guard let f = metadata.fallback else { return nil }
        if f == "sensitive" || f == "media" { return nil }
        if f == "offline" { return "Hazır kalıp: model kapalı" }
        if f.hasPrefix("error") { return "Hazır kalıp: modelden cevap gelmedi" }
        return "Hazır kalıp: modelin cümlesi denetimden geçmedi (\(f.dropFirst("invalid:".count)))"
    }
    public let id = UUID()
    public let date: Date
    public let sender: String
    public let line: SpokenLine
    public let metadata: Metadata

    public init(date: Date, sender: String, line: SpokenLine, metadata: Metadata) {
        self.date = date
        self.sender = sender
        self.line = line
        self.metadata = metadata
    }
}

/// Cümleyi kurar: hassassa yerel şablon, değilse LLM + doğrulama, olmazsa yine şablon.
public struct Composer: Sendable {
    public var writer: (any LineWriter)?
    public init(writer: (any LineWriter)?) { self.writer = writer }

    public func compose(_ batch: [CNNotification], character: CNCharacter, useWriter: Bool) async -> (line: SpokenLine, fallback: String?) {
        let template = TemplateEngine.line(for: batch, character: character)
        guard batch.allSatisfy({ SensitivityClassifier.classify($0) == .normal }) else { return (template, "sensitive") }
        guard useWriter, let writer else { return (template, "offline") }
        if batch.count == 1, MediaDetector.kind(batch[0].body) != nil { return (template, "media") }
        do {
            let line = try await writer.write(batch, character: character)
            let problems = FactValidator.problems(line, for: batch)
            return problems.isEmpty ? (line, nil) : (template, "invalid:" + problems.map(\.rawValue).joined(separator: "+"))
        } catch {
            return (template, "error:\(type(of: error))")
        }
    }
}

public actor Pipeline {
    private var settings: CNSettings
    private var composer: Composer
    private let speaker: any Speaker
    private var filter = NotificationFilter()
    private var inbox = Inbox()
    private var worker: Task<Void, Never>?
    private var style: StyleWriter?
    private var director: Director?
    private var summaries: [StyleJob] = []
    private var timer: Task<Void, Never>?
    private let onRecord: @Sendable (ReadingRecord) -> Void
    private let onSkip: @Sendable (CNNotification, Decision.Reason) -> Void

    public init(settings: CNSettings, composer: Composer, style: StyleWriter? = nil, speaker: any Speaker,
                onSkip: @escaping @Sendable (CNNotification, Decision.Reason) -> Void = { _, _ in },
                onRecord: @escaping @Sendable (ReadingRecord) -> Void = { _ in }) {
        self.settings = settings
        self.composer = composer
        self.speaker = speaker
        self.onSkip = onSkip
        self.onRecord = onRecord
        self.style = style
        director = Self.director(settings, style, old: nil)
    }

    /// Otomatik mod kapanınca hafıza silinir; aynı tarz dosyasıyla sürüyorsa korunur.
    private static func director(_ s: CNSettings, _ style: StyleWriter?, old: Director?) -> Director? {
        guard s.characterId == CNSettings.auto, !s.paused, let style else { return nil }
        return old?.guide == style.guide ? old : Director(guide: style.guide)
    }

    public func update(settings: CNSettings, writer: (any LineWriter)?, style: StyleWriter? = nil) {
        self.settings = settings
        composer.writer = writer
        self.style = style
        director = Self.director(settings, style, old: director)
        if settings.paused { inbox.clear() }
        if director == nil { summaries = [] }
        schedule()
    }

    public func ingest(_ notifications: [CNNotification]) {
        for var n in notifications.sorted(by: CNNotification.earlier) {
            n.body = LaughDetector.clean(n.body)
            switch filter.decide(n, settings: settings) {
            case .read:
                closeQuiet(now: n.deliveredAt)
                switch director?.receive(n) ?? .read {
                case .read: inbox.add(n)
                case .collect: break
                case .skip: onSkip(n, .style)
                }
            case .skip(let reason): onSkip(n, reason)
            }
        }
        wake()
        schedule()
    }

    private func wake() {
        if worker == nil, !inbox.isEmpty || !summaries.isEmpty { worker = Task { await self.drain() } }
    }

    /// Susan ders konuşmalarını özet sırasına alır.
    func closeQuiet(now: Date = Date()) {
        guard let jobs = director?.closeQuiet(now: now), !jobs.isEmpty else { return }
        summaries += jobs
        wake()
    }

    private func schedule() {
        timer?.cancel()
        guard let deadline = director?.nextDeadline else { timer = nil; return }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow) + 0.1))
            guard !Task.isCancelled else { return }
            await self?.closeQuiet()
            await self?.schedule()
        }
    }

    /// Benzetim ve testler için: bekleyen konuşmaları süresi dolmuş gibi kapatır.
    public func finishTalks() { closeQuiet(now: .distantFuture) }

    public func waitUntilIdle() async { while let w = worker { await w.value } }

    private func drain() async {
        while let batch = inbox.next(), let last = batch.last {
            guard await speaker.isReady() else { continue }  // AirPods yok: sessizce geç, hoparlöre asla düşme
            if settings.characterId == CNSettings.auto, let style, let job = director?.job(for: batch, settings: settings) { await perform(job, style); continue }
            let start = Date()
            let character = settings.character(for: last)
            let (line, fallback) = await composer.compose(batch, character: character, useWriter: settings.engine != .templates)
            let composed = Date()
            if settings.paused { break }
            let first = await speaker.speak(line, character: character, speed: settings.speed)
            func ms(_ a: Date, _ b: Date) -> Int { Int(b.timeIntervalSince(a) * 1000) }
            onRecord(ReadingRecord(date: start, sender: TemplateEngine.senderName(last), line: line, metadata: .init(
                recId: last.recId, app: last.appId, character: character.id, tone: line.tone.rawValue, source: line.source.rawValue,
                count: batch.count, fallback: fallback, writeMs: ms(start, composed), totalMs: ms(start, first ?? composed), spoken: first != nil)))
        }
        while !summaries.isEmpty, let style {
            let job = summaries.removeFirst()
            if await speaker.isReady() { await perform(job, style) }
        }
        worker = nil
        wake()  // özet okunurken yeni mesaj gelmiş olabilir
    }

    private func perform(_ first: StyleJob, _ style: StyleWriter) async {
        var job = first
        let start = Date(), n = job.batch[job.batch.count - 1]
        var (line, fallback) = await style.compose(job)
        if line == nil, job.kind == .exam {
            // Duyuru değilmiş: ders konuşması sürüyorsa özete girer, ders kelimesi geçiyorsa ders mesajı gibi okunur
            if director?.collect(n) == true { return schedule() }
            if job.keyword != nil, director?.receiveAsCourse(n) == true {
                job.kind = .course
                job.character = .find("asistan")
                schedule()
                (line, fallback) = await style.compose(job)
            }
        }
        guard let line else {
            let dropped = job.kind == .course ? director?.cancelTalk(n) ?? [] : []
            (job.batch + dropped).forEach { onSkip($0, .style) }
            return
        }
        let composed = Date()
        if settings.paused { return }
        let spokenAt = await speaker.speak(line, character: job.character, speed: settings.speed)
        if spokenAt != nil { director?.spoken(line, job) }
        func ms(_ a: Date, _ b: Date) -> Int { Int(b.timeIntervalSince(a) * 1000) }
        let who = job.kind == .summary ? "\(job.place ?? "Grup") özeti" : job.kind == .plain || job.sender.isEmpty ? TemplateEngine.senderName(n) : job.sender
        onRecord(ReadingRecord(date: start, sender: who, line: line, metadata: .init(
            recId: n.recId, app: n.appId, character: job.character.id, tone: line.tone.rawValue, source: line.source.rawValue,
            count: job.batch.count, fallback: fallback, writeMs: ms(start, composed), totalMs: ms(start, spokenAt ?? composed), spoken: spokenAt != nil)))
    }
}
