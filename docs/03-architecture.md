# 03 — Mimari

## Genel bakış

```mermaid
flowchart LR
    DB[("macOS bildirim DB'si<br/>usernoted/db2/db")] -->|FSEvents + kopyala-oku| W[NotificationWatcher]
    W --> P[Parser<br/>plist → Notification]
    P --> F[Filter & Router<br/>izin listesi, kişi, reklam,<br/>dedupe, özetleme, sessiz saat]
    F -->|hassas: OTP/banka| T[TemplateEngine<br/>yerel, deterministik]
    F -->|normal| L[CharacterLLM<br/>Claude Haiku 5.5]
    L --> V[FactValidator<br/>isim/sayı/kod kontrolü]
    V -->|geçti| Q[SpeechQueue]
    V -->|kaldı| T
    T --> Q
    Q --> S[TTSEngine<br/>yerel model]
    S --> O[AudioOutput<br/>sadece AirPods]
    R[AudioRouteMonitor<br/>CoreAudio] -.durdur/başlat.-> O
    H[HeadGesture<br/>CMHeadphoneMotionManager] -.geç/tekrar.-> Q
    UI[Menü çubuğu UI<br/>SwiftUI MenuBarExtra] <--> Store[(Ayarlar + geçmiş<br/>UserDefaults / Keychain)]
    UI -.-> F & L & Q
```

## Bileşenler

| Bileşen | Sorumluluk | Teknoloji (öneri) | Bağımlı olduğu karar |
|---|---|---|---|
| **NotificationWatcher** | `db-wal` değişikliğini izler; DB üçlüsünü geçici klasöre kopyalar; son okunan `rec_id`'den yenilerini çeker | Swift, `DispatchSource.makeFileSystemObjectSource` + 1 sn yedek yoklama, SQLite3 C API (veya GRDB) | [ADR-0004](adr/0004-notification-source.md) |
| **Parser** | Binary plist'i çözer, `Notification` modeline çevirir; WhatsApp başlık ayrıştırma | Swift `PropertyListSerialization` | — |
| **Filter & Router** | Uygulama/kişi/grup kuralları, reklam sezgisi, dedupe, art arda mesaj özetleme, sessiz saat/Odak, **hassas içerik tespiti** | Saf Swift (test edilebilir, I/O yok) | [ADR-0006](adr/0006-sensitive-content.md) |
| **CharacterLLM** | Bildirimi karakter promptuyla LLM'e gönderir; şemalı JSON alır; 5 sn zaman aşımı | Swift `URLSession` → Anthropic Messages API; `thinking: disabled`, `effort: low`, `output_config.format` JSON şeması | [ADR-0002](adr/0002-llm.md) |
| **FactValidator** | LLM cümlesinde gönderen adı, sayı/saat/tutar/kod var mı; uzunluk, emoji, link yok mu | Saf Swift; regex + Türkçe normalizasyon | — |
| **TemplateEngine** | API yok / hassas içerik / doğrulama başarısız → karakterin şablon cümlesi | Saf Swift | — |
| **SpeechQueue** | Tek seferde tek okuma, kuyruk ≤ 5, öncelik (ciddi önde), iptal | Swift actor | — |
| **TTSEngine** | Metin → PCM; Türkçe metin normalizasyonu (sayı → yazı, kısaltmalar) | **Açık karar:** Core ML / ONNX Runtime uygulama içinde **veya** Python yardımcı süreç | [ADR-0001](adr/0001-tts.md), [ADR-0005](adr/0005-tts-runtime.md) |
| **AudioOutput** | `AVAudioEngine` ile çalma; okuma sırasında sadece AirPods çıkışı | AVFoundation | — |
| **AudioRouteMonitor** | Varsayılan çıkış cihazını izler (CoreAudio `kAudioHardwarePropertyDefaultOutputDevice`, taşıma türü Bluetooth + ad/üretici AirPods); değişince okumayı durdurur | CoreAudio | — |
| **HeadGesture** (opsiyonel) | AirPods Pro hareket verisinden "evet/hayır" baş hareketi | CoreMotion `CMHeadphoneMotionManager` (macOS 14+), `NSMotionUsageDescription` | — |
| **UI** | Menü çubuğu simgesi + açılır pencere, ayarlar penceresi, ilk açılış sihirbazı | SwiftUI `MenuBarExtra(.window)`, `Settings` sahnesi | [ADR-0003](adr/0003-app-platform.md) |
| **Store** | Ayarlar (UserDefaults), API anahtarı (Keychain), son 50 okuma (yerel JSON, sadece meta + karakter cümlesi) | — | [09-privacy-security.md](09-privacy-security.md) |

## Repo yerleşimi (hedef)

```
characterized-notifications/
├── CLAUDE.md                  # ajan talimatı
├── README.md
├── app/                       # Swift paketi + Xcode projesi (macOS uygulaması)
│   ├── Package.swift          # çekirdek modüller SwiftPM ile (test edilebilir)
│   ├── Sources/
│   │   ├── CNCore/            # Notification modeli, Parser, Filter, FactValidator, Template (saf, I/O yok)
│   │   ├── CNWatcher/         # DB izleme ve okuma
│   │   ├── CNLLM/             # Anthropic istemcisi, karakter promptları
│   │   ├── CNSpeech/          # TTSEngine, SpeechQueue, AudioOutput, AudioRouteMonitor
│   │   ├── CNApp/             # SwiftUI uygulaması (MenuBarExtra)
│   │   └── cn-cli/            # başsız komut satırı aracı: uçtan uca test ve teşhis için
│   ├── Tests/                 # XCTest / Swift Testing
│   └── Resources/characters/  # karakter tanımları (JSON), örnek sesler
├── engine/                    # (yalnızca ADR-0005 sidecar seçerse) Python TTS yardımcı süreci
├── evals/                     # veri bilimi tarafı: golden set, eval scriptleri, sonuçlar
│   ├── golden/                # sentetik bildirimler + beklenen etiketler (JSONL)
│   ├── tts/                   # TTS kıyas düzeneği (Ekim prototipinin gelişmiş hali)
│   ├── llm/                   # karakter eval'ı, hakem promptları
│   ├── fixtures/              # kaydedilmiş LLM yanıtları, sentetik DB üreteci
│   ├── results/               # sayısal sonuçlar (CSV/JSON; ses dosyaları değil)
│   └── cost_log.csv
├── docs/
└── prototype/                 # Ekim 2026 Python prototipi (salt referans)
```

**Neden `cn-cli`?** Arayüz olmadan tüm boru hattını Mac'te komut satırından çalıştırıp ölçebilmek için: `cn-cli speak --character makara --notification fixture.json --out out.wav`, `cn-cli watch --dry-run`, `cn-cli bench`. Ajanın testleri kendisinin yapabilmesinin anahtarı bu araçtır.

## Veri modeli

```swift
struct CNNotification: Codable, Hashable {
    let recId: Int64
    let appId: String          // "net.whatsapp.whatsapp"
    let appName: String        // "WhatsApp"
    let sender: String?        // "Abdulkadir"
    let group: String?         // "Matematik 2. Sınıf"
    let isUnknownContact: Bool // başlıktaki "~"
    let body: String
    let deliveredAt: Date
}

enum Sensitivity { case normal, otp, banking, secret }
enum Tone: String, Codable { case neseli, notr, ciddi }

struct SpokenLine: Codable {
    let text: String           // ≤ 25 kelime
    let tone: Tone
    let source: Source         // .llm, .template, .summary
    let character: String
}
```

## Ana akış zaman bütçesi (NFR-1: p50 ≤ 2.5 sn)

| Adım | Hedef |
|---|---|
| DB yazımı → algılama | ≤ 300 ms (FSEvents) |
| Kopyala + oku + ayrıştır | ≤ 50 ms |
| Filtre | ≤ 5 ms |
| LLM (Haiku, düşünme kapalı) | ≤ 1.2 sn p50 |
| Doğrulama | ≤ 5 ms |
| TTS (ilk ses parçası) | ≤ 300 ms |
| **Toplam** | **≈ 1.9 sn p50** |

## Hata davranışları

| Durum | Davranış |
|---|---|
| FDA izni yok | Menü simgesi uyarı durumuna geçer; tıklayınca izin ekranı |
| API anahtarı yok / geçersiz | Şablon modu; menüde küçük not |
| Ağ yok / API zaman aşımı (5 sn) | O bildirim şablonla okunur |
| TTS modeli yok/bozuk | Yedek: `AVSpeechSynthesizer` Türkçe sistem sesi (FR-20 ihlali sayılmaz; uyarı gösterilir) |
| AirPods bağlı değil | Okuma yok; kuyruk ayara göre atılır/bekletilir |
| DB şeması değişmiş (macOS güncellemesi) | Ayrıştırma hatası sayacı; 3 ardışık hatada uyarı + teşhis logu |
