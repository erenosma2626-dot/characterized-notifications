import Foundation

public enum Decision: Equatable, Sendable {
    public enum Reason: String, Sendable { case paused, appNotAllowed, blocked, groupsOff, ad, duplicate, quietHours, empty, style }
    case read
    case skip(Reason)
}

/// Hangi bildirimin okunacağına karar verir. Tek durumu, tekrarları yakalamak için son gövdelerdir.
public struct NotificationFilter: Sendable {
    private var recent: [(body: String, at: Date)] = []
    public init() {}

    public mutating func decide(_ n: CNNotification, settings s: CNSettings, now: Date = Date(), calendar: Calendar = .current) -> Decision {
        if s.paused { return .skip(.paused) }
        if !s.allowedApps.contains(n.appId.lowercased()) { return .skip(.appNotAllowed) }
        let body = TurkishText.collapse(n.body)
        if body.isEmpty { return .skip(.empty) }
        let person = s.rule(for: n.sender), group = s.rule(for: n.group)
        if person == .never || group == .never { return .skip(.blocked) }
        let always = person == .always || group == .always
        if s.quietHoursEnabled, Self.isQuiet(now, start: s.quietStart, end: s.quietEnd, calendar: calendar) { return .skip(.quietHours) }
        if n.group != nil, !s.readGroups, !always { return .skip(.groupsOff) }
        if s.ads == .skip, !always, SensitivityClassifier.classify(n) == .normal, AdDetector.isAd(n) { return .skip(.ad) }

        recent.removeAll { abs($0.at.timeIntervalSince(n.deliveredAt)) > 10 }
        // Kısa mesajlar ("tamam") farklı kişilerden aynı anda gelebilir; yalnızca grup mesajları ve uzun metinler tekrar sayılır
        let key = "\(TurkishText.fold(n.sender ?? ""))|\(body)"
        if recent.contains(where: { $0.body == key }) { return .skip(.duplicate) }
        recent.append((key, n.deliveredAt))
        return .read
    }

    public static func isQuiet(_ date: Date, start: Int, end: Int, calendar: Calendar) -> Bool {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return start <= end ? (start..<end).contains(m) : m >= start || m < end
    }
}

/// Okunmayı bekleyen bildirimler. Aynı sohbetten gelenler tek seferde alınır; böylece ilk mesaj beklemeden okunur,
/// o sırada birikenler tek cümlede özetlenir.
public struct Inbox: Sendable {
    public static let limit = 5
    private(set) var conversations: [[CNNotification]] = []
    public init() {}
    public var isEmpty: Bool { conversations.isEmpty }
    public var count: Int { conversations.count }

    public mutating func add(_ n: CNNotification) {
        let alone = SensitivityClassifier.classify(n) != .normal
        if !alone, let i = conversations.firstIndex(where: { $0[0].conversation == n.conversation && $0[0].sender == n.sender && SensitivityClassifier.classify($0[0]) == .normal }) {
            conversations[i].append(n)
            conversations[i].sort(by: CNNotification.earlier)
        } else {
            conversations.append([n])
        }
        while conversations.count > Self.limit {
            conversations.remove(at: conversations.firstIndex { !Self.urgent($0) } ?? 0)
        }
    }

    public mutating func next() -> [CNNotification]? {
        guard !conversations.isEmpty else { return nil }
        return conversations.remove(at: conversations.firstIndex(where: Self.urgent) ?? 0)
    }

    public mutating func clear() { conversations = [] }

    static func urgent(_ b: [CNNotification]) -> Bool {
        b.contains { SeriousnessDetector.isSerious($0.body) || SensitivityClassifier.classify($0) == .otp }
    }
}
