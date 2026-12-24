import Foundation

/// Ekrana düşen tek bir bildirim (veritabanından ya da testten).
public struct CNNotification: Codable, Hashable, Sendable {
    public var recId: Int64
    public var appId: String
    public var appName: String
    public var sender: String?
    public var group: String?
    /// WhatsApp başlığındaki "~": kişi rehberde kayıtlı değil.
    public var isUnknownContact: Bool
    public var body: String
    public var deliveredAt: Date

    /// Yazılış sırası. macOS toplu gelen mesajlara ters kayıt numarası verebilir; o yüzden önce saate bakılır.
    public static func earlier(_ a: CNNotification, _ b: CNNotification) -> Bool { (a.deliveredAt, a.recId) < (b.deliveredAt, b.recId) }

    public init(recId: Int64 = 0, appId: String, appName: String? = nil, sender: String?, group: String? = nil,
                isUnknownContact: Bool = false, body: String, deliveredAt: Date = Date()) {
        self.recId = recId
        self.appId = appId
        self.appName = appName ?? AppCatalog.name(for: appId)
        self.sender = sender
        self.group = group
        self.isUnknownContact = isUnknownContact
        self.body = body
        self.deliveredAt = deliveredAt
    }

    /// Aynı sohbetten gelen bildirimleri bir araya getirmek için anahtar.
    public var conversation: String { "\(appId)|\(group ?? sender ?? "")" }
}

public enum Tone: String, Codable, Sendable, CaseIterable { case neseli, notr, ciddi }

public enum Sensitivity: String, Codable, Sendable { case normal, otp, banking, secret }

public struct SpokenLine: Codable, Hashable, Sendable {
    public enum Source: String, Codable, Sendable { case llm, template }
    public var text: String
    public var tone: Tone
    public var source: Source
    public var character: String

    public init(text: String, tone: Tone, source: Source, character: String) {
        self.text = text
        self.tone = tone
        self.source = source
        self.character = character
    }
}

public enum AppCatalog {
    public static let names: [String: String] = [
        "net.whatsapp.whatsapp": "WhatsApp",
        "com.apple.mobilesms": "Mesajlar",
        "com.apple.mail": "Mail",
        "com.apple.ical": "Takvim",
        "com.apple.reminders": "Anımsatıcılar",
        "com.tinyspeck.slackmacgap": "Slack",
        "com.microsoft.teams2": "Teams",
        "com.apple.scripteditor2": "Test",
    ]

    public static func name(for id: String) -> String {
        names[id.lowercased()] ?? id.split(separator: ".").last.map(String.init) ?? id
    }
}
