import Foundation

/// WhatsApp grup başlığı "~ Kişi — Grup" biçimindedir.
public enum TitleParser {
    public static func parse(title: String?, subtitle: String? = nil) -> (sender: String?, group: String?, unknown: Bool) {
        let t = TurkishText.collapse(clean(title)), sub = TurkishText.collapse(clean(subtitle))
        let unknown = t.hasPrefix("~")
        var name = unknown ? String(t.drop { $0 == "~" || $0 == " " }) : t
        var group: String? = sub.isEmpty ? nil : sub
        if group == nil, let r = name.range(of: " — ") {
            group = String(name[r.upperBound...])
            name = String(name[..<r.lowerBound])
        }
        return (name.isEmpty ? nil : name, group, unknown)
    }

    private static func clean(_ s: String?) -> String {
        String(String.UnicodeScalarView((s ?? "").unicodeScalars.filter { !(0x200B...0x200F ~= $0.value || 0x202A...0x202E ~= $0.value || 0x2066...0x2069 ~= $0.value) }))
    }
}
