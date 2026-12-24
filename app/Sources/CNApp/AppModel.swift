import OSLog
import AppKit
import CNAudio
import CNCore
import CNLLM
import CNSpeech
import CNWatcher
import Observation
import ServiceManagement
import UserNotifications

@MainActor @Observable final class AppModel {
    enum Status { case loading, noEngine, noAccess, paused, noAirPods, speaking, ready }

    var settings: CNSettings { didSet { if settings != oldValue { settingsChanged() } } }
    var history: [ReadingRecord] = []
    var hasAccess = false
    var route: AudioRoute?
    var speaking = false
    var problem: String?
    var engineReady = false
    var hasKey = false
    private static let log = Logger(subsystem: bundleId, category: "okuma")
    var style: StyleGuide?
    var styleProblem: String?
    /// Tarz kuralları yüzünden okunmayanlar; diske yazılmaz
    var skipped: [CNNotification] = []
    @ObservationIgnored private var styleDate: Date?
    var onboarded: Bool { didSet { UserDefaults.standard.set(onboarded, forKey: "onboarded") } }

    static let bundleId = "com.erenosma.characterized-notifications"
    @ObservationIgnored private var speaker: AirPodsSpeaker?
    @ObservationIgnored private var pipeline: Pipeline?
    @ObservationIgnored private var watcher: Task<Void, Never>?
    @ObservationIgnored private var monitor: AudioRouteMonitor?
    @ObservationIgnored private var apiKey: String?
    @ObservationIgnored let isPreview: Bool

    init(preview: Bool = false) {
        isPreview = preview
        let saved = preview ? nil : UserDefaults.standard.data(forKey: "settings").flatMap { try? JSONDecoder().decode(CNSettings.self, from: $0) }
        settings = saved ?? CNSettings()
        onboarded = preview ? false : UserDefaults.standard.bool(forKey: "onboarded")
        if !preview {
            style = StyleStore.load()
            styleDate = StyleStore.modified()
            start()
        }
    }

    var isAuto: Bool { settings.characterId == CNSettings.auto && style != nil }

    func importStyle(_ url: URL) {
        guard let guide = StyleStore.replace(with: url) else { styleProblem = "Bu dosyada \"Kişiler\" ya da \"Gruplar\" bölümü bulamadım."; return }
        style = guide
        styleDate = StyleStore.modified()
        styleProblem = nil
        settings.characterId = CNSettings.auto
        settingsChanged()
    }
    func editStyle() { NSWorkspace.shared.open(StyleStore.url) }

    /// Dosya düzenlendiyse bir sonraki bildirimden önce yeni hali geçerli olur.
    private func refreshStyle() async {
        let date = StyleStore.modified()
        guard date != styleDate else { return }
        styleDate = date
        // Yarım kaydedilmiş ya da bozulmuş dosya çalışan ayarı silmesin
        guard let guide = StyleStore.load() else { styleProblem = "Tarz dosyası okunamadı, önceki hali kullanılıyor."; return }
        style = guide
        styleProblem = nil
        await pipeline?.update(settings: effective, writer: writer, style: styleWriter)
    }
    private func ingest(_ n: [CNNotification]) async {
        await refreshStyle()
        if n.count > 1 {  // içeriksiz: toplu gelen mesajların kayıt numarası ve saat farkı
            let order = n.map { "\($0.recId - n[0].recId):\(Int($0.deliveredAt.timeIntervalSince(n[0].deliveredAt) * 1000))" }.joined(separator: " ")
            Self.log.notice("toplu \(n.count) mesaj, kayıt:ms \(order, privacy: .public)")
        }
        await pipeline?.ingest(n)
    }
    private func addSkipped(_ n: CNNotification) {
        skipped.insert(n, at: 0)
        skipped = Array(skipped.filter { $0.deliveredAt > Date().addingTimeInterval(-86400) }.prefix(30))
    }

    var character: CNCharacter { CNCharacter.find(settings.characterId) }
    var airPodsConnected: Bool { route?.isAirPods == true }

    var status: Status {
        if problem != nil { return .noEngine }
        if !engineReady { return .loading }
        if !hasAccess { return .noAccess }
        if settings.paused { return .paused }
        if speaking { return .speaking }
        return airPodsConnected ? .ready : .noAirPods
    }

    private func start() {
        route = AudioRoute.current()
        monitor = AudioRouteMonitor { [weak self] route in Task { @MainActor in self?.routeChanged(route) } }
        hasKey = UserDefaults.standard.bool(forKey: "hasKey")  // yalnızca "var/yok"; anahtarın kendisi Keychain'de
        loadKeyIfNeeded()
        Task {
            do {
                let engine = try await Task.detached(priority: .userInitiated) {
                    let e = try EngineLocator.load()
                    _ = try e.synthesize("Merhaba.")
                    return e
                }.value
                let speaker = AirPodsSpeaker(engine: engine)
                self.speaker = speaker
                pipeline = Pipeline(settings: effective, composer: Composer(writer: writer), style: styleWriter, speaker: Tracker(inner: speaker, model: self),
                                    onSkip: { [weak self] n, reason in if reason == .style { Task { @MainActor in self?.addSkipped(n) } } },
                                    onRecord: { [weak self] record in Task { @MainActor in self?.add(record) } })
                engineReady = true
                watch()
            } catch { problem = "\(error)" }
        }
    }

    private func watch() {
        watcher = Task.detached(priority: .utility) { [weak self] in
            await NotificationWatcher().run { [weak self] event in
                switch event {
                case .access(let ok): await self?.setAccess(ok)
                case .notifications(let n): await self?.ingest(n)
                case .failure: await self?.setProblem("Bildirimler okunamıyor. macOS güncellemesi veritabanının biçimini değiştirmiş olabilir.")
                }
            }
        }
    }

    private func setAccess(_ ok: Bool) { hasAccess = ok }
    private func setProblem(_ s: String) { problem = s }
    fileprivate func setSpeaking(_ on: Bool) { speaking = on }

    private func routeChanged(_ new: AudioRoute?) {
        route = new
        if new?.isAirPods != true { Task { await speaker?.stop() } }
    }

    private var writer: (any LineWriter)? {
        switch settings.engine {
        case .templates: nil
        case .apple: AppleWriter.system()
        case .claude: apiKey.map { AnthropicWriter(key: $0) }
        }
    }
    /// Uzun tarz rehberini yalnızca bulut modeli kaldırıyor; diğer seçeneklerde otomatik mod senin tarzında hazır kalıplarla konuşur.
    private var styleWriter: StyleWriter? {
        style.map { StyleWriter(guide: $0, model: settings.engine == .claude ? apiKey.map { AnthropicWriter(key: $0) } : nil) }
    }
    var appleAvailability: AppleWriter.Availability { isPreview ? .ready : AppleWriter.availability }

    private func loadKeyIfNeeded() {
        guard settings.engine == .claude, apiKey == nil else { return }
        apiKey = Keychain.read()
        rememberKey()
    }
    private func rememberKey() {
        hasKey = apiKey != nil
        UserDefaults.standard.set(hasKey, forKey: "hasKey")
    }
    /// Uygulamanın kendi deneme bildirimi her zaman okunur.
    private var effective: CNSettings { var s = settings; s.allowedApps.insert(Self.bundleId); return s }

    private func settingsChanged() {
        guard !isPreview else { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: "settings")
        loadKeyIfNeeded()
        if settings.paused { Task { await speaker?.stop() } }
        let s = effective, w = writer, st = styleWriter
        Task { await pipeline?.update(settings: s, writer: w, style: st) }
    }

    func saveKey(_ key: String) {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Keychain.write(k) else { return }
        apiKey = k.isEmpty ? nil : k
        rememberKey()
        if hasKey { settings.engine = .claude } else if settings.engine == .claude { settings.engine = .templates }
        settingsChanged()  // anahtar değişti ama ayar aynı kaldıysa da yeni anahtar kullanılsın
    }

    private func add(_ r: ReadingRecord) {
        // Yalnızca süre ve neden; mesaj, kişi ve cümle günlüğe yazılmaz
        let m = r.metadata
        Self.log.notice("okuma \(m.character, privacy: .public) \(m.source, privacy: .public) \(m.writeMs) ms, neden: \(m.fallback ?? "-", privacy: .public)")
        guard r.metadata.spoken else { return }
        history.insert(r, at: 0)
        history = Array(history.filter { $0.date > Date().addingTimeInterval(-86400) }.prefix(10))
    }

    func preview(_ c: CNCharacter) {
        let speed = settings.speed
        Task { await speaker?.preview(c.sample, tone: .neseli, character: c, speed: speed) }
    }
    func replay(_ r: ReadingRecord) {
        let speed = settings.speed
        Task { await speaker?.preview(r.line.text, tone: r.line.tone, character: .find(r.line.character), speed: speed) }
    }

    func openFullDiskAccess() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }

    func sendTestNotification() {
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = "Elif"
            content.body = "Akşam ne yapıyorsun?"
            try? await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }

    var launchAtLogin: Bool {
        get { !isPreview && SMAppService.mainApp.status == .enabled }
        set { if newValue { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() } }
    }
}

/// Okuma sürerken menü simgesini canlandırmak için araya giren ince katman.
private struct Tracker: Speaker {
    let inner: AirPodsSpeaker
    weak var model: AppModel?
    func isReady() async -> Bool { await inner.isReady() }
    func speak(_ line: SpokenLine, character: CNCharacter, speed: Double) async -> Date? {
        await model?.setSpeaking(true)
        let r = await inner.speak(line, character: character, speed: speed)
        await model?.setSpeaking(false)
        return r
    }
}
