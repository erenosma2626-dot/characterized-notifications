# 06 — Test stratejisi

**İlke:** Testleri ajan yazar, ajan çalıştırır, sonucu ajan raporlar. Eren'in tek test görevi **son dinleme kabulü** (§7), çünkü doğallığı ölçen güvenilir bir otomatik metrik yok. Onun dışında "çalışıyor mu?" sorusunun cevabı her zaman bir komut ve onun çıktısıdır.

## 1. Neresi neyi test eder

| Ortam | Çalışan testler | Neden orada |
|---|---|---|
| **Bulut VM** (Linux) | Python eval araçlarının birim testleri, sentetik veri üreteci, golden set doğrulama, (mümkünse) `CNCore`'un Linux'ta derlenebilen saf Swift kısmı: Parser mantığı, Filter, FactValidator, Template | Hızlı geri bildirim; Mac'e bağlı olmadan |
| **Eren'in Mac'i** (bağlı bilgisayar) | Tüm XCTest / Swift Testing paketi, DB okuma (gerçek şema + sentetik fixture), TTS ölçümü, LLM eval (API anahtarı burada), E2E, performans, soak | macOS, Apple Silicon, AirPods, API anahtarı sadece burada |
| **İnsan** (Eren) | Kör dinleme + karakter anketi + 10 dk kullanım kabulü | Doğallık ve "hoşuma gidiyor mu" |

Swift saf mantığı Linux'ta derlenemezse (Foundation farkları) sorun değil: her şey Mac'te `swift test` ile koşar. Bulut VM'de Swift kurmaya zaman harcama; gerekirse atla.

## 2. Test piramidi

| Katman | Kapsam | Araç | Hedef sayı | Süre |
|---|---|---|---|---|
| Birim (UT) | Parser, başlık ayrıştırma, filtre kuralları, hassas içerik tespiti, FactValidator, şablonlar, kuyruk, ayar kodlama | Swift Testing / XCTest; Python için pytest | ≥ 120 test | < 30 sn |
| Sözleşme (CT) | LLM istemcisi: istek gövdesi (model, `thinking`, `output_config`), yanıt ayrıştırma, hata/zaman aşımı | **Kaydedilmiş yanıtlar** (`evals/fixtures/llm/*.json`), `URLProtocol` sahtesi. **API çağrısı yok** | ≥ 15 | < 5 sn |
| Bileşen (Mac) | Watcher (sentetik DB'ye yazıp algılama), TTSEngine (metin → PCM, süre/örnekleme hızı), AudioRouteMonitor (CoreAudio sorgusu) | XCTest, `cn-cli` | ≥ 20 | < 2 dk |
| Eval (DS) | Eval-T (TTS), Eval-C (karakter/LLM) | Python, `evals/` | Golden set'in tamamı | 5–15 dk |
| E2E (Mac) | Gerçek bildirim → uygulama → ses dosyası → ASR → doğrulama | `osascript` + `cn-cli` + ASR | ≥ 8 senaryo | < 5 dk |
| Performans | NFR-1..6 | `cn-cli bench`, `footprint`, `powermetrics` | 6 ölçüm | 15 dk |
| Soak | 8 saat, sentetik bildirim akışı | `cn-cli soak` | 1 | 8 saat (gece) |
| Kabul (insan) | §7 | Eren | 1 oturum | ~20 dk |

## 3. Fixture'lar ve sentetik veri

| Fixture | Nasıl üretilir |
|---|---|
| **Sentetik bildirim DB'si** | M0'da Mac'te gerçek DB'nin **sadece şeması** çıkarılır (`sqlite3 .schema` + plist anahtar adları, içerik değil) → `evals/fixtures/db_schema.sql`. Üreteç (`evals/fixtures/make_db.py`) bu şemayla, golden set'ten binary plist kayıtları üreterek `db`, `db-wal` içeren sahte DB yaratır. |
| **Golden set** | `evals/golden/notifications.jsonl` (≥ 80), `tts_sentences.jsonl` (≥ 40). Elle yazılmış sentetik metin; gerçek kişi/mesaj kopyalanmaz. |
| **Kaydedilmiş LLM yanıtları** | Eval-C ilk kez koşunca istek/yanıt çiftleri `evals/fixtures/llm/` altına kaydedilir (anahtar ve başlıklar ayıklanır). Sonraki birim testleri bunları kullanır. |
| **Ses fixture'ları** | Repoya ses dosyası girmez (`.gitignore`). Testler sesi çalışma anında üretip ölçer. |

## 4. Uçtan uca (E2E) testler — insan olmadan

Anahtar fikir: uygulamanın bir **test modu** var: `CN_TEST_MODE=1` iken ses hoparlöre/AirPods'a değil **dosyaya** yazılır ve her okuma bir JSON satırı olarak loglanır (zaman damgaları dahil). Böylece ajan, AirPods'u kulağına takmadan tüm boru hattını doğrular.

| ID | Senaryo | Adımlar | Geçme ölçütü |
|---|---|---|---|
| E2E-1 | Basit mesaj | `osascript -e 'display notification "Akşam ne yapıyorsun" with title "Elif"'` → uygulama (test modu) | ≤ 4 sn içinde `.wav` oluşur; ASR metninde "Elif" ve "akşam" geçer |
| E2E-2 | Ciddi haber | "Babaannem hastaneye kaldırıldı" | Log: `tone=ciddi`; hakem/sözlük: espri yok |
| E2E-3 | OTP | "Doğrulama kodunuz: 482915" | Log: `source=template`; **ağ logunda API çağrısı yok**; ASR'de "4 8 2 9 1 5" rakamları |
| E2E-4 | Ağ kapalı | API hostu engellenmiş (test bayrağı ile geçersiz host) | Şablonla okunur, çökme yok |
| E2E-5 | İzin listesi dışı uygulama | Script Editor bildirimi, izin listesinde değil | Okuma yok |
| E2E-6 | Art arda 4 mesaj | 4 bildirim 5 sn içinde | Tek özet cümlesi |
| E2E-7 | AirPods yok | Test modunda sahte rota "Mac hoparlörü" | Okuma yok; kuyruk ayara göre |
| E2E-8 | Yeniden başlatma | Uygulamayı kapat/aç | Eski bildirimler tekrar okunmaz (FR-6) |

`osascript` bildirimleri `com.apple.ScriptEditor2` kimliğiyle gelir; test modunda bu kimlik izin listesine eklenir.

**Gerçek AirPods kontrolü (otomatik, kısa):** AirPods bağlıyken `cn-cli route` varsayılan çıkışın AirPods olduğunu raporlar; `cn-cli speak --real` 1 cümleyi gerçekten çalar. Ajan bunu çalıştırır, sonucu loglar; sesin kulağa ulaştığını Eren son kabulde doğrular.

## 5. İzinler (TCC) ve testler

- Bildirim DB'si için **Full Disk Access** gerekir. Testleri çalıştıran süreç (Terminal, Claude Desktop'ın komut çalıştırıcısı veya uygulama) ayrı ayrı izin ister.
- **İlk Mac oturumunda (M0)** ajan hangi sürecin izne ihtiyacı olduğunu tespit eder ve Eren'den **tek seferde** ister: *"Sistem Ayarları → Gizlilik ve Güvenlik → Tam Disk Erişimi → [şu uygulama]'yı aç."*
- Uygulama her yeniden derlendiğinde imza değişirse macOS izni sıfırlayabilir. Önlem: sabit bir imzalama kimliği (ücretsiz Apple Developer hesabıyla "Apple Development" sertifikası veya yerel self-signed sertifika) ve sabit bundle ID (`com.erenosma.characterized-notifications`). M0'da doğrulanır; çözülemezse testler DB'yi okuyan ayrı küçük bir yardımcı araçla (`cn-cli`) yapılır ve izin sadece ona verilir.

## 6. Eval'ların çalıştırılması ve raporlanması

```
# Mac'te, repo kökünde
python3 evals/tts/run_compare.py --models <kısa liste>      # Eval-T otomatik
python3 evals/llm/run_eval.py --characters all --judge sonnet  # Eval-C
python3 evals/report.py                                      # evals/results/summary.md üretir
```

Her eval koşusu: tarih, git commit, model sürümleri, donanım, maliyet → `evals/results/`. PR açıklamasına özet tablo eklenir.

## 7. İnsan kabulü (Eren, tek oturum, ~20 dakika)

| # | Ne | Süre | Nasıl |
|---|---|---|---|
| K-1 | TTS kör dinleme (M1) | ~10 dk | `python3 evals/tts/blind_test.py` |
| K-2 | Karakter anketi (M3) | ~5 dk | 12 kör örnek, 1–5 puan: `python3 evals/llm/human_survey.py` |
| K-3 | Gerçek kullanım (M7) | 1 gün | AirPods takılı normal bir çalışma günü; sonra 5 soruluk geri bildirim (`docs/journal/acceptance.md`) |

Ajan bu üçünü önceden hazırlar, Eren'e tek bir mesajla, kopyalanabilir komutlarla sunar.

## 8. Sürekli doğrulama

- `make check` (veya `./scripts/check.sh`): birim + sözleşme testleri + lint (SwiftFormat/SwiftLint, ruff). Her commit öncesi ajan çalıştırır.
- `make e2e`: Mac'te E2E paketi. Her kilometre taşı sonunda.
- GitHub Actions **zorunlu değil**: Mac CI özel repoda dakika havuzunu hızla tüketir (macOS dakikası ~10× pahalı). Mac'e bağlı oturum bu ihtiyacı karşılar. İstenirse sadece Linux'ta Python testleri için ücretsiz/az maliyetli bir iş eklenebilir.
