# 07 — Yol haritası

Her kilometre taşı: bir dal, bir PR, bir `docs/journal/Mx.md`. Bir taş, **"Bitti" tanımındaki her madde komut çıktısıyla gösterilmeden** kapanmaz.

```mermaid
flowchart LR
    M0[M0 Ortam] --> M1[M1 Model seçimi]
    M1 --> M2[M2 Başsız motor]
    M2 --> M3[M3 Karakterler]
    M2 --> M4[M4 Menü çubuğu UI]
    M3 --> M5[M5 AirPods özellikleri]
    M4 --> M5
    M5 --> M6[M6 Sağlamlaştırma]
    M6 --> M7[M7 Kabul v1.0]
```

## M0 — Ortam ve keşif

**Amaç:** Ajanın Mac'te derleyip test edebildiğini kanıtlamak; repoyu yeni yapıya geçirmek.

| İş | Ayrıntı |
|---|---|
| Mac envanteri | `sw_vers`, `xcode-select -p`, `xcodebuild -version`, `swift --version`, Python sürümleri, boş disk, AirPods modeli (`system_profiler SPBluetoothDataType`) → `docs/journal/M0.md` |
| Xcode | Tam Xcode yoksa: sadece Command Line Tools ile SwiftPM + `swift test` yeterli mi kontrol et. SwiftUI uygulama paketi (`.app`) için Xcode gerekiyorsa Eren'den App Store'dan Xcode kurmasını iste (tek seferlik, ~10 GB) |
| Repo yeniden düzeni | `steps/`, `lib/` → `prototype/`; `app/`, `evals/` iskeleti; `.gitignore` güncel (kök kurallar `/` ile) |
| Bildirim DB şeması | Gerçek DB'den **sadece şema** → `evals/fixtures/db_schema.sql` + plist anahtar listesi |
| TCC | Hangi sürecin FDA'ya ihtiyacı var → Eren'den tek istek |
| İmzalama | Sabit bundle ID + imza kimliği; yeniden derlemede FDA korunuyor mu testi |
| Merhaba dünya | Boş `MenuBarExtra` uygulaması derlenip açılıyor; `cn-cli --version` çalışıyor |
| Kontrol scripti | `scripts/check.sh` |

**Bitti:** Mac'te `swift build` + `swift test` yeşil; boş menü çubuğu uygulaması açılıyor (ekran görüntüsü); sentetik DB üreteci çalışıyor; FDA ile gerçek DB'den kayıt **sayısı** okunabiliyor (içerik değil).

**Eren'in işi:** Claude Desktop bağlantısı, FDA onayı, (gerekirse) Xcode kurulumu.

## M1 — Model taraması ve seçimi

**Amaç:** Güncel en iyi Türkçe TTS'i ve LLM yapılandırmasını veriyle seçmek. Protokol: [05-model-selection.md](05-model-selection.md).

| İş | Ayrıntı |
|---|---|
| Aday taraması | A1 kaynaklarının tamamı → `evals/tts/candidates.md` |
| Golden set | `notifications.jsonl` (≥ 80), `tts_sentences.jsonl` (≥ 40) |
| Eval-T düzeneği | Prototipten `evals/tts/`; ASR ile CER, UTMOS, RTF, RAM, CPU-sn, boyut |
| Çalışma zamanı denemesi (spike) | Kısa listedeki ilk 2 TTS için Core ML veya ONNX'e dönüştürme denemesi, en fazla 1 gün ([ADR-0005](adr/0005-tts-runtime.md)) |
| Eval-C ilk tur | Haiku ile tek karakter (Makara), golden set, maliyet logu |
| K-1 | Eren'in kör dinlemesi |

**Bitti:** `evals/results/tts_<tarih>.csv` + `summary.md`; ADR-0001, 0002, 0005 "Kabul edildi" durumunda; seçilen TTS'in Mac'te çalışma zamanı belli.

## M2 — Başsız motor (headless engine)

**Amaç:** Arayüzsüz, komut satırından uçtan uca çalışan çekirdek.

| İş | Ayrıntı |
|---|---|
| `CNCore` | Model, Parser, Filter, Sensitivity, FactValidator, Template — saf, %100 birim testli |
| `CNWatcher` | FSEvents + kopyala-oku + `rec_id` takibi |
| `CNLLM` | Anthropic istemcisi; sözleşme testleri fixture'la |
| `CNSpeech` | TTSEngine (M1'in seçimi), SpeechQueue, AudioOutput, AudioRouteMonitor |
| `cn-cli` | `watch`, `speak`, `route`, `bench`, `soak` alt komutları |
| Test modu | `CN_TEST_MODE=1` → sesi dosyaya yaz, JSON log |

**Bitti:** E2E-1, E2E-3, E2E-4, E2E-5, E2E-8 Mac'te yeşil; NFR-1 ilk ölçüm (p50/p95) raporlandı.

## M3 — Karakter sistemi

| İş | Ayrıntı |
|---|---|
| 4 karakter | [04-characters.md](04-characters.md); JSON dosyaları, şablonlar |
| Prompt mühendisliği | Eval-C döngüsü: ölç → düzelt → tekrar ölç (her tur ≤ $0.20) |
| Ses ataması | Karakter başına ses/hız |
| Kişiye karakter ataması | FR-19 |
| Art arda mesaj özeti | FR-10 |
| K-2 | Eren'in karakter anketi |

**Bitti:** Eval-C tüm eşikler geçti (olgu %100, ciddi→şakasız %100, biçim ≥ %98, uygunluk ≥ 4.0); E2E-2, E2E-6 yeşil; toplam API harcaması logda.

## M4 — Menü çubuğu uygulaması

[08-ui-design.md](08-ui-design.md).

| İş | Ayrıntı |
|---|---|
| MenuBarExtra | Simge durumları, açılır pencere (son okunanlar, duraklat, karakter) |
| Ayarlar | Karakterler, uygulama/kişi kuralları, sessiz saatler, hız, API anahtarı (Keychain) |
| İlk açılış sihirbazı | FR-27 |
| Giriş öğesi | FR-29 |
| Paketleme | `.app` derleme scripti, ikon, boyut ölçümü (NFR-3) |

**Bitti:** Sihirbaz baştan sona çalışıyor (ekran görüntüleri PR'da, açık + koyu mod); ayarlar kalıcı; `.app` boyutu raporlandı.

## M5 — AirPods'a özel özellikler

| İş | Ayrıntı |
|---|---|
| Rota izleme | FR-21, FR-22: sadece AirPods; çıkarınca ≤ 300 ms durma |
| Müzik ile birlikte çalışma | FR-23: ducking davranışı denenip belgelenir |
| Baş hareketleri (opsiyonel) | FR-26: `CMHeadphoneMotionManager` ile evet/hayır; yanlış pozitif oranı ölçülür |
| Odak modu | FR-11 |

**Bitti:** E2E-7 yeşil; rota değişimi testi (gerçek AirPods'la ajan `cn-cli route --watch` çıktısını raporlar; Eren AirPods'u bir kez çıkarıp takar); baş hareketi yapıldıysa ölçümü.

## M6 — Sağlamlaştırma

| İş | Ayrıntı |
|---|---|
| Performans | NFR-1..6 tam ölçüm, gerekirse optimizasyon |
| Soak | 8 saat (gece), NFR-8 |
| Gizlilik denetimi | [09-privacy-security.md](09-privacy-security.md) kontrol listesi, log taraması |
| Hata durumları | [03-architecture.md](03-architecture.md) "Hata davranışları" tablosunun her satırı test edildi |

**Bitti:** Tüm NFR'ler ölçülmüş ve geçmiş (veya geçemeyenler gerekçesiyle ADR'de); soak raporu.

## M7 — Kabul ve v1.0

| İş | Ayrıntı |
|---|---|
| K-3 | Eren bir gün kullanır, geri bildirim |
| Düzeltmeler | Geri bildirimden çıkan ≤ 5 küçük iş |
| Sürüm | `v1.0` etiketi, README kullanım kılavuzu, `docs/journal/M7.md` |

**Bitti:** Eren "kullanırım" diyor; `v1.0` etiketi.

## Tahmini efor

| Taş | Ajan oturum süresi (kaba) | API maliyeti |
|---|---|---|
| M0 | 1–2 saat | $0 |
| M1 | 3–5 saat | ≤ $0.30 |
| M2 | 4–6 saat | ≤ $0.05 |
| M3 | 2–4 saat | ≤ $0.50 |
| M4 | 3–5 saat | $0 |
| M5 | 2–3 saat | $0 |
| M6 | 2–3 saat + gece soak | ≤ $0.10 |
| M7 | 1 saat | — |

Bunlar kaba tahminlerdir; ölçüm değil.
