import Foundation

/// Model ve kütüphaneyi bulur: önce CN_ENGINE_DIR, sonra uygulama paketi, sonra repo içindeki `app/vendor`.
public enum EngineLocator {
    #if os(macOS)
    static let library = "libonnxruntime.dylib"
    #else
    static let library = "libonnxruntime.so"
    #endif

    public static func locate() -> (models: URL, library: URL)? {
        let fm = FileManager.default
        var roots: [URL] = []
        if let p = ProcessInfo.processInfo.environment["CN_ENGINE_DIR"] { roots.append(URL(fileURLWithPath: p)) }
        if let r = Bundle.main.resourceURL { roots.append(r.appendingPathComponent("engine")) }
        roots.append(URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("vendor/engine"))
        roots.append(URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("app/vendor/engine"))
        for root in roots {
            let lib = root.appendingPathComponent(library)
            if fm.fileExists(atPath: lib.path), fm.fileExists(atPath: root.appendingPathComponent("sound.onnx").path) { return (root, lib) }
        }
        return nil
    }

    public static func load() throws -> EmaEngine {
        guard let found = locate() else { throw EngineError("Ses modeli bulunamadı. Önce scripts/fetch_engine.sh çalıştırılmalı.") }
        return try EmaEngine(models: found.models, library: found.library)
    }
}
