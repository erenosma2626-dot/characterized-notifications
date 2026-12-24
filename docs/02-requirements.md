# 02 — Gereksinimler

Her gereksinimin bir **doğrulama** yöntemi var. Bir gereksinim, o doğrulama çalıştırılıp geçmeden karşılanmış sayılmaz. Test kimlikleri [06-testing-strategy.md](06-testing-strategy.md) ile eşleşir.

## Fonksiyonel gereksinimler (FR)

### Bildirim yakalama

| ID | Gereksinim | Doğrulama |
|---|---|---|
| FR-1 | Uygulama yeni bildirimleri bildirim DB'sinden ≤ 1 sn gecikmeyle algılar (DB'nin `-wal` dosyasında FSEvents/DispatchSource ile değişiklik izlenir; yedek olarak 1 sn yoklama). | E2E-1: `osascript display notification` → algılama zamanı logu |
| FR-2 | DB asla yerinde açılmaz; `db`, `db-wal`, `db-shm` geçici klasöre kopyalanıp kopya **salt okunur** açılır. | UT: dosya erişim sahte nesnesi; kod incelemesi |
| FR-3 | Her kayıt için: uygulama kimliği, başlık, alt başlık, gövde, teslim zamanı, kayıt kimliği (`rec_id`) çıkarılır (binary plist: `req.titl`, `req.subt`, `req.body`, `date`). | UT: sentetik DB fixture |
| FR-4 | WhatsApp grup başlığı `~ Kişi — Grup` ayrıştırılır (gönderen, grup); `~` = rehberde kayıtlı değil. | UT: ayrıştırıcı tablo testleri |
| FR-5 | Aynı içerik birden çok grupta geldiyse (aynı gövde, ≤ 10 sn arayla) bir kez okunur. | UT |
| FR-6 | Uygulama ilk açılışta geçmiş bildirimleri okumaz; sadece başlatıldıktan sonra gelenleri işler. Okunan son `rec_id` diskte saklanır. | UT + E2E |

### Filtreleme ve önceliklendirme

| ID | Gereksinim | Doğrulama |
|---|---|---|
| FR-7 | Uygulama bazında izin listesi (varsayılan: WhatsApp, Mesajlar, Mail, Takvim, Slack/Teams açık; diğerleri kapalı). | UT |
| FR-8 | Kişi ve grup bazında: her zaman oku / asla okuma / özetle. | UT |
| FR-9 | Reklam/kampanya sezgisi (gönderen tamamen büyük harf + link + "indirim/kampanya" vb.) → kısa geçiştirme veya hiç okumama (ayar). | UT: golden set etiketleri |
| FR-10 | Aynı kişiden 30 sn içinde ≥ 3 mesaj → tek bir özet cümlesi ("Ahmet art arda 4 mesaj attı, özetle: …"). | UT + LLM eval |
| FR-11 | Sessiz saatler ve macOS Odak modu açıkken okuma yapılmaz (Odak durumu okunamıyorsa bunu belgeleyip sadece sessiz saatleri uygula). | UT + Mac manuel kontrol scripti |

### Karakter (LLM) katmanı

| ID | Gereksinim | Doğrulama |
|---|---|---|
| FR-12 | 4 karakter ([04-characters.md](04-characters.md)); her biri sistem promptu + örnekler + konuşma hızı + ses ayarı. | Eval-C |
| FR-13 | LLM çıktısı şemalı JSON: `{"cumle": string, "ton": "neseli"|"notr"|"ciddi"}`. Şemaya uymayan yanıtta 1 yeniden deneme, sonra şablon. | UT (fixture) |
| FR-14 | **Olgu koruma:** gönderen adı, sayılar, saatler, tarihler, tutarlar cümlede aynen geçer. LLM çıktısı deterministik bir doğrulayıcıdan geçer; tutmazsa şablona düşülür. | Eval-C: %100 |
| FR-15 | **Hassas içerik buluta gitmez:** OTP/doğrulama kodu, banka, şifre içeren bildirimler yerel kural motoruyla tespit edilir ve **sadece şablonla** okunur (kod rakam rakam). | UT: %100 recall golden set'te |
| FR-16 | Ciddi içerik (hastalık, vefat, kaza, acil, para kaybı) → `ton=ciddi`, espri yok, yavaş konuşma. | Eval-C: %100 |
| FR-17 | Cümle ≤ 25 kelime; emoji, link, parantez, madde işareti yok. | Eval-C: ≥ %98 |
| FR-18 | API'ye erişilemezse (ağ yok, kota, 5 sn zaman aşımı) şablon cümle ile okunur; kullanıcı fark etmeden çalışmaya devam eder. | UT + E2E (ağ kapalı) |
| FR-19 | Kişiye karakter ataması (US-8). | UT |

### Ses (TTS) ve çıkış

| ID | Gereksinim | Doğrulama |
|---|---|---|
| FR-20 | TTS tamamen yerel çalışır; model uygulama ilk açılışta (veya paketle) bir kez indirilir. | E2E (ağ kapalı) |
| FR-21 | Okuma **sadece** varsayılan çıkış AirPods (Bluetooth, AirPods ailesi) iken yapılır. Mac hoparlörüne asla. | Mac-UT: CoreAudio sahte cihaz listesi + E2E |
| FR-22 | AirPods çıkarılınca/bağlantı kopunca o anki okuma ≤ 300 ms içinde durur, kuyruk bekletilir (ayar: at / beklet). | Mac test scripti |
| FR-23 | Müzik çalarken: okuma sırasında müziğin sesi kısılır (ducking) ya da en azından üstüne konuşulur; davranış belgelenir. | Manuel kabul (§7) |
| FR-24 | Okuma kuyruğu: aynı anda tek okuma; kuyruk ≤ 5; eskisi atılır. | UT |
| FR-25 | Menü çubuğundan: duraklat/devam, son 10 okunanı gör, tekrar dinle. | UI testi + ekran görüntüsü |
| FR-26 | (Güzel olur) AirPods Pro baş hareketi: baş sallama (hayır) = geç, başla onay = tekrar. `CMHeadphoneMotionManager` (macOS 14+). | Mac manuel kabul |

### Kurulum ve ayarlar

| ID | Gereksinim | Doğrulama |
|---|---|---|
| FR-27 | İlk açılış sihirbazı: hoş geldin → FDA izni (Sistem Ayarları'na derin bağlantı + izin verilince otomatik algılama) → AirPods kontrolü → karakter seçimi (her karakterden örnek dinleme) → deneme bildirimi. | UI testi + E2E |
| FR-28 | API anahtarı Keychain'de saklanır; ayarlardan girilir/değiştirilir. Yoksa uygulama şablon modunda çalışır. | UT |
| FR-29 | Girişte otomatik başlatma (Login Item) ayarı. | Mac kontrol |
| FR-30 | Yerel log: sadece meta veri (zaman, uygulama, gecikme, karakter, ton); bildirim içeriği loglanmaz (debug modu hariç, varsayılan kapalı). | UT + kod incelemesi |

## Fonksiyonel olmayan gereksinimler (NFR)

| ID | Gereksinim | Eşik | Doğrulama |
|---|---|---|---|
| NFR-1 | Uçtan uca gecikme (DB'ye yazılma → ilk ses örneği) | p50 ≤ 2.5 sn, p95 ≤ 4 sn (çevrimiçi, Haiku) | Perf-1: 50 sentetik bildirim |
| NFR-2 | TTS üretim hızı | 5 sn'lik cümle ≤ 0.5 sn (M4 CPU/ANE) | Perf-2 |
| NFR-3 | Uygulama boyutu (.app, model dahil) | ≤ 150 MB; hedef ≤ 60 MB | `du -sh` |
| NFR-4 | RAM | Boşta ≤ 250 MB; okuma sırasında tepe ≤ 800 MB | Perf-3 (`footprint`/`vmmap`) |
| NFR-5 | CPU (boşta) | Ortalama ≤ %1 (yoklama/izleme döngüsü) | Perf-4: 10 dk boşta ölçüm |
| NFR-6 | Pil | 100 okuma/gün ≤ %1 batarya (53.8 Wh) | Perf-5: `powermetrics` ile enerji ölçümü (sudo gerekirse Eren'e tek seferlik sor) |
| NFR-7 | Maliyet | ≤ $0.0002 / bildirim; geliştirme toplamı ≤ $1 | `evals/cost_log.csv` |
| NFR-8 | Kararlılık | 8 saat soak testi: çökme 0, RAM büyümesi ≤ %10 | Soak-1 |
| NFR-9 | Gizlilik | [09-privacy-security.md](09-privacy-security.md) kurallarının tamamı | Kod incelemesi + UT |
| NFR-10 | Doğallık | Eren'in kör dinlemesinde seçilen TTS ≥ 4.0/5 ve EMA Lightning'den kötü değil | Kabul-1 |
| NFR-11 | Anlaşılırlık | TTS CER ≤ %3 (ASR geri çeviri, Türkçe zor cümle seti) | Eval-T |
| NFR-12 | Platform | macOS 15+ (Apple Silicon), tek mimari arm64 | Derleme ayarı |
| NFR-13 | Estetik | Yerel macOS görünümü, karanlık/açık mod, SF Symbols; [08-ui-design.md](08-ui-design.md) kontrol listesi | Ekran görüntüleri PR'da |
