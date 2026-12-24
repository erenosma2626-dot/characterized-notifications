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
    private let onRecord: @Sendable (ReadingRecord) -> Void
    private let onSkip: @Sendable (CNNotification, Decision.Reason) -> Void

    public init(settings: CNSettings, composer: Composer, speaker: any Speaker,
                onSkip: @escaping @Sendable (CNNotification, Decision.Reason) -> Void = { _, _ in },
                onRecord: @escaping @Sendable (ReadingRecord) -> Void = { _ in }) {
        self.settings = settings
        self.composer = composer
        self.speaker = speaker
        self.onSkip = onSkip
        self.onRecord = onRecord
    }

    public func update(settings: CNSettings, writer: (any LineWriter)?) {
        self.settings = settings
        composer.writer = writer
        if settings.paused { inbox.clear() }
    }

    public func ingest(_ notifications: [CNNotification]) {
        for n in notifications {
            switch filter.decide(n, settings: settings) {
            case .read: inbox.add(n)
            case .skip(let reason): onSkip(n, reason)
            }
        }
        if worker == nil, !inbox.isEmpty { worker = Task { await self.drain() } }
    }

    public func waitUntilIdle() async { while let w = worker { await w.value } }

    private func drain() async {
        while let batch = inbox.next(), let last = batch.last {
            guard await speaker.isReady() else { continue }  // AirPods yok: sessizce geç, hoparlöre asla düşme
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
        worker = nil
    }
}
