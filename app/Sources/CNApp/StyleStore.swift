import CNCore
import Foundation

/// Kullanıcının tarz dosyası. Yalnızca bu Mac'te durur; kaydedilince uygulama yeniden okur.
enum StyleStore {
    static let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Kulaktan/tarz.md")

    static func modified() -> Date? { (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date }
    static func load() -> StyleGuide? { (try? String(contentsOf: url, encoding: .utf8)).flatMap(StyleGuide.init(markdown:)) }

    /// Dosyayı kopyalar; tanınmayan dosya eskisinin üzerine yazılmaz.
    static func replace(with source: URL) -> StyleGuide? {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        guard let text = try? String(contentsOf: source, encoding: .utf8), let guide = StyleGuide(markdown: text) else { return nil }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? text.write(to: url, atomically: true, encoding: .utf8)) != nil else { return nil }
        return guide
    }
}
