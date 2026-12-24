import AppKit
import CNAudio
import CNCore
import SwiftUI

/// Ekranları PNG olarak çizer. Ekran Kaydı izni gerekmeden tasarımı gözden geçirmek için.
@MainActor enum Snapshots {
    static func render(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        icon(folder.appendingPathComponent("AppIcon.iconset"))
        for dark in [false, true] {
            let suffix = dark ? "koyu" : "acik"
            save(MenuView(model: sample()), "menu-\(suffix)", dark, folder)
            let waiting = sample()
            waiting.hasAccess = false
            waiting.history = []
            save(MenuView(model: waiting), "menu-izin-\(suffix)", dark, folder)
            if let sampleStyle = CommandLine.arguments.last.flatMap({ try? String(contentsOfFile: $0, encoding: .utf8) }).flatMap(StyleGuide.init(markdown:)) {
                let auto = sample()
                auto.style = sampleStyle
                auto.settings.characterId = CNSettings.auto
                auto.skipped = [("Ali", "Yarın derse gelen var mı"), ("Ece", "Kantinde kim var")].map { CNNotification(appId: "net.whatsapp.whatsapp", sender: $0.0, group: "Kimya 2. Sınıf", body: $0.1) }
                save(MenuView(model: auto, showSkipped: true), "menu-otomatik-\(suffix)", dark, folder)
                save(CharactersTab(model: auto).frame(width: 560, height: 700), "ayar-otomatik-\(suffix)", dark, folder)
            }
            for step in 0...5 { save(OnboardingView(model: sample(), step: step), "sihirbaz-\(step + 1)-\(suffix)", dark, folder) }
            save(CharactersTab(model: sample()).frame(width: 560, height: 560), "ayar-karakterler-\(suffix)", dark, folder)
            save(RulesTab(model: sample()).frame(width: 560, height: 760), "ayar-kurallar-\(suffix)", dark, folder)
            save(CloudTab(model: sample()).frame(width: 560, height: 600), "ayar-gizlilik-\(suffix)", dark, folder)
        }
    }

    private static func icon(_ folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let px = CGFloat(size * scale)
                let view = ZStack {
                    RoundedRectangle(cornerRadius: px * 0.185, style: .continuous)
                        .fill(LinearGradient(colors: [Color(red: 1, green: 0.66, blue: 0.3), Color(red: 0.93, green: 0.38, blue: 0.27)], startPoint: .top, endPoint: .bottom))
                        .padding(px * 0.1)
                    Image(systemName: "ear.and.waveform").font(.system(size: px * 0.42, weight: .medium)).foregroundStyle(.white)
                }
                .frame(width: px, height: px)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 1
                guard let image = renderer.cgImage else { continue }
                let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name))
            }
        }
    }

    private static func sample() -> AppModel {
        let m = AppModel(preview: true)
        m.engineReady = true
        m.hasAccess = true
        m.route = AudioRoute(deviceId: 0, name: "AirPods Pro", isAirPods: true)
        m.settings.engine = .apple
        m.settings.rules = ["Halı Saha": .never]
        m.settings.personCharacters = ["Elif": "anlatici"]
        let lines = [("Elif", "makara", "Kanka, Elif'in canı sıkılmış, akşam ne yapıyorsun diyor; top sende."), ("Kerem", "asistan", "Kerem toplantının 14.30'a alındığını bildiriyor."), ("Zeynep", "makara", "Zeynep bir fotoğraf attı kanka, bakarsın.")]
        m.history = lines.enumerated().map { i, l in
            ReadingRecord(date: Date(timeIntervalSince1970: 1_798_110_000 - Double(i) * 700), sender: l.0, line: SpokenLine(text: l.2, tone: .notr, source: .llm, character: l.1),
                          metadata: .init(recId: 0, app: "net.whatsapp.whatsapp", character: l.1, tone: "notr", source: "llm", count: 1, fallback: nil, writeMs: 0, totalMs: 0, spoken: true))
        }
        return m
    }

    private static func save(_ view: some View, _ name: String, _ dark: Bool, _ folder: URL) {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = host.appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
    }
}
