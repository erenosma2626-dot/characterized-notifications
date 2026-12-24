# 09 — Gizlilik ve güvenlik

Uygulama, Eren'in **tüm bildirimlerini** okuyabilen bir süreç. Bu yüzden gizlilik bir özellik değil, temel gereksinim.

## Veri akışı: ne Mac'ten çıkar

| Veri | Mac'ten çıkar mı | Nereye | Koşul |
|---|---|---|---|
| Normal bildirim (uygulama adı, gönderen, gövde) | **Evet** | Anthropic API (Haiku) | API anahtarı varsa ve uygulama/kişi izin listesindeyse |
| OTP / doğrulama kodu, banka, şifre, kart bildirimi | **Hayır** | — | Yerel kural motoru (FR-15) LLM'den **önce** ayıklar |
| İzin listesi dışındaki bildirimler | Hayır | — | Hiç işlenmez |
| Ses | Hayır | — | TTS tamamen yerel |
| Ayarlar, geçmiş, loglar | Hayır | — | Yerel |
| Model ağırlıkları | (İndirme) | Hugging Face'ten Mac'e | Bir kez |

Anthropic API'ye giden veriler Anthropic'in API veri politikasına tabidir. Eren bunu bilerek kabul etti; ayarlarda "Sadece şablon modu" seçeneği her zaman var.

## Hassas içerik tespiti (FR-15)

LLM'e gitmeden önce yerel, deterministik kurallar:

| Kural | Örnek tetikleyiciler |
|---|---|
| Kod deseni | 4–8 haneli sayı + ("kod", "code", "şifre", "OTP", "doğrulama", "giriş") |
| Banka göndereni | Gönderen adı bilinen banka listesinde (Garanti BBVA, İş Bankası, Akbank, Yapı Kredi, Ziraat, QNB, Enpara, Papara, …) |
| Para hareketi | "TL" + ("hesabınıza", "harcama", "ödeme", "kartınızdan") |
| Şifre/parola | "şifre", "parola", "password" |

Hata yönü: **şüphede şablon**. Yanlış pozitif (normal mesajın şablonla okunması) kabul edilebilir; yanlış negatif (kodun buluta gitmesi) kabul edilemez. Golden set'teki hassas kayıtlarda **recall %100** zorunlu.

## Anahtar yönetimi

| Yer | Kural |
|---|---|
| Uygulama | API anahtarı **Keychain**'de (`kSecClassGenericPassword`, servis: bundle ID) |
| Geliştirme/eval | Repo kökünde `.env` (gitignore'da). Scriptler anahtarı **asla yazdırmaz**; teşhis çıktısında `<gizli>` |
| Bulut VM | Anahtar yok; Console anahtarları zaten engelli |
| Git | `.env`, `*.key`, `*.pem` gitignore'da; commit öncesi `git diff --cached` kontrolü |

## Loglama

| Log | İçerik |
|---|---|
| Varsayılan | Zaman, uygulama kimliği, karar (okundu/atlandı + neden), karakter, ton, kaynak (llm/template), gecikmeler, token sayısı, maliyet |
| **Asla** (varsayılan) | Bildirim gövdesi, gönderen adı, LLM cümlesi |
| Debug modu (varsayılan kapalı, 24 saat sonra kendiliğinden kapanır) | Gövde ve cümle dahil; sadece yerel |

"Son okunanlar" listesi (UI) karakter cümlesini 24 saat saklar, sonra siler.

## Repo kuralları

- Gerçek bildirim içeriği, gerçek kişi adı, telefon numarası **commit edilmez**. Golden set tamamen uydurma.
- Ekim 2026 testlerinde görülen gerçek grup ve kişi adları (sınıf grupları vb.) fixture'larda **kullanılmaz**.
- `outputs/`, `dumps/`, ses dosyaları, veritabanı kopyaları gitignore'da.

## İzinler

| İzin | Neden | Ne zaman istenir |
|---|---|---|
| Full Disk Access | Bildirim DB'si | Sihirbaz adım 2 |
| Hareket (`NSMotionUsageDescription`) | AirPods baş hareketleri (opsiyonel) | Özellik açılınca |
| Bildirim gönderme | Sadece "deneme bildirimi" için | Sihirbaz adım 6 |
| Mikrofon | **İstenmez** | — |

## Denetim kontrol listesi (M6)

- [ ] `grep` ile log dosyalarında örnek gövde metni yok
- [ ] Ağ trafiği (test modunda istek logu): OTP E2E'sinde API çağrısı 0
- [ ] Keychain dışında anahtar kopyası yok (UserDefaults, plist, log)
- [ ] `git log -p` taramasında anahtar/kişisel veri yok
