import Foundation

public struct CNSettings: Codable, Equatable, Sendable {
    public enum Rule: String, Codable, Sendable, CaseIterable { case always, never }
    public enum AdPolicy: String, Codable, Sendable, CaseIterable { case skip, brief }

    public var characterId = "makara"
    public var personCharacters: [String: String] = [:]
    public var allowedApps: Set<String> = ["net.whatsapp.whatsapp", "com.apple.mobilesms", "com.apple.mail", "com.apple.ical",
                                           "com.tinyspeck.slackmacgap", "com.microsoft.teams2"]
    /// Kişi veya grup adı → kural
    public var rules: [String: Rule] = [:]
    public var readGroups = true
    public var ads = AdPolicy.skip
    public var quietHoursEnabled = false
    public var quietStart = 23 * 60
    public var quietEnd = 8 * 60
    public var paused = false
    public var speed = 1.0
    /// Bildirimlerin Anthropic API'sine gitmesine kullanıcı açıkça izin vermeden bulut kapalıdır.
    public var cloudEnabled = false

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), d = CNSettings()
        func get<T: Decodable>(_ k: CodingKeys, _ fallback: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? fallback }
        characterId = get(.characterId, d.characterId)
        personCharacters = get(.personCharacters, d.personCharacters)
        allowedApps = get(.allowedApps, d.allowedApps)
        rules = get(.rules, d.rules)
        readGroups = get(.readGroups, d.readGroups)
        ads = get(.ads, d.ads)
        quietHoursEnabled = get(.quietHoursEnabled, d.quietHoursEnabled)
        quietStart = get(.quietStart, d.quietStart)
        quietEnd = get(.quietEnd, d.quietEnd)
        paused = get(.paused, d.paused)
        speed = get(.speed, d.speed)
        cloudEnabled = get(.cloudEnabled, d.cloudEnabled)
    }

    public func character(for n: CNNotification) -> CNCharacter {
        let key = TurkishText.fold(n.sender ?? "")
        let hit = personCharacters.first { TurkishText.fold($0.key) == key && !key.isEmpty }?.value
        return CNCharacter.find(hit ?? characterId)
    }

    func rule(for name: String?) -> Rule? {
        guard let name, !name.isEmpty else { return nil }
        let key = TurkishText.fold(name)
        return rules.first { TurkishText.fold($0.key) == key }?.value
    }
}
