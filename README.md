# characterized-notifications

Mac'e gelen bildirimleri, seçilen bir karakterin ağzından yorumlayıp açık kaynak Türkçe TTS ile AirPods'a okuyan kişisel, keyfi bir proje.

- **Örnek (makara karakter):** sevgiliden romantik mesaj → "Senin kızın sana yürüme saati gelmiş."
- **Örnek (corporate karakter):** kötü haber → "Patron, sana kötü bir haberim var. Y kişisi, X olmuş diyor."

Ticari değil; sadece kendi Mac'imde (M4, 16 GB) çalışması hedefleniyor.

## Akış (hedef)

1. macOS bildirim veritabanından yeni bildirim okunur.
2. Uygulama / kişi filtresi uygulanır (her şey okunmaz).
3. Ciddiyet ve duygu sınıflandırılır; ağır haberde karakter tonu düşürülür.
4. LLM, karakterin üslubuyla bir giriş cümlesi yazar.
5. Gönderen, sayılar ve kodlar LLM'e dokundurulmadan şablona eklenir.
6. Türkçe TTS sesi üretir, varsayılan ses çıkışına (AirPods) çalınır.

## Adımlar

| # | Adım | Script | Durum |
|---|------|--------|-------|
| 1 | Bildirim veritabanını okuma (geç/kal kapısı) | `steps/01_notif_test.py` | ✅ Geçti (28.10.2026) |
| 2 | Türkçe TTS'i yerelde çalıştırıp AirPods'tan duymak | `steps/02_tts_test.py` | ✅ Çalıştı; Pocket yeterince doğal bulunmadı |
| 2b | TTS kıyaslaması: 6 model, ölçüm + kör dinleme | `steps/03_tts_compare/` | ✅ **EMA Lightning seçildi** (28.10.2026) |
| 3 | Tek karakterin LLM yorumu (Claude Haiku 5.5) | `steps/04_llm_character.py` | ⏳ Test ediliyor |
| 4 | Ciddiyet sınıflandırma + olgusal alanları koruma | — | |
| 5 | 3–4 karakter + kişiye göre karakter ataması | — | |

## TTS kararı

İki kör dinleme turu (M4, 16 GB, CPU), 1–5 doğallık puanı:

| Model | Doğallık | 5 sn cümle üretimi | RAM tepe | Durum |
|---|---|---|---|---|
| **EMA Lightning** | **4.25** | 0.2 sn | 1260 MB | ✅ Seçildi |
| Antalia-2 Mini | 3.25 | 0.2 sn | 437 MB | Yedek / ikinci (erkek) ses adayı |
| Ahenk Cep | 2.75 | 0.2 sn | 386 MB | Duygu stilleri doğallığı düşürüyor |
| Pocket TTS TR | 2.75 | 0.6 sn | 1139 MB | Elendi |
| Qwen3 TTS Tiny TR | 1.50 | 3.6 sn | 3742 MB | Elendi |
| FreyaTTS-small | 1.00 | 2.4 sn | 2744 MB | Elendi |

Sonuç: Duygu TTS'ten değil, LLM'in yazdığı metinden + konuşma hızından verilecek. Karakterler için ikinci ses gerekirse Antalia-2 Mini.

## Kurulum

### Bildirim veritabanı izni

Sistem Ayarları → Gizlilik ve Güvenlik → Tam Disk Erişimi → **Terminal**'i aç, sonra Terminal'i Cmd+Q ile kapatıp yeniden aç.

Veritabanının yeri (macOS Sequoia ve sonrası):

```
~/Library/Group Containers/group.com.apple.usernoted/db2/db
```

Scriptler veritabanını doğrudan açmaz; önce geçici bir kopyasını alır (`-wal` ve `-shm` yan dosyalarıyla birlikte), orijinale dokunmaz.

### Sanal ortam (bir kerelik)

```
cd characterized-notifications
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

Her yeni Terminal'de önce `source .venv/bin/activate`.

### Çalıştırma

```
python steps/01_notif_test.py   # bildirim veritabanı
python steps/02_tts_test.py     # TTS + AirPods
python steps/04_llm_character.py              # Adım 3: örnek bildirimler → Makara → EMA → AirPods
python steps/04_llm_character.py --no-voice   # sadece metin
python steps/04_llm_character.py --real 5     # son 5 GERÇEK bildirim (içerikleri Anthropic'e gider)
```

Adım 3 için repo köküne `.env` dosyası (repoya girmez):

```
ANTHROPIC_API_KEY=sk-ant-...
```

### TTS kıyaslaması (Adım 2b)

Her model kendi sanal ortamına (`.venvs/`) kurulur; Adım 2'nin `.venv`'i aktif olmasın (`deactivate`).

```
python3 steps/03_tts_compare/run_compare.py                  # 7 modelin hepsi
python3 steps/03_tts_compare/run_compare.py pocket qwen_tiny # sadece seçilenler
python3 steps/03_tts_compare/blind_test.py                   # kör dinleme + sonuç tablosu
```

Modeller: `pocket`, `qwen_tiny`, `freya`, `antalia_mini`, `ema`, `ahenk_cep`, `qwen_06` (referans, yavaş). `ema` ve `ahenk_cep` Python 3.11+ ister. Hata veren model atlanır; ayrıntı `outputs/03/<model>/log.txt`'de.

## Gizlilik

Bildirimlerde gerçek mesajlar var. Bildirim dökümleri, üretilen ses dosyaları ve model ağırlıkları `.gitignore` ile repo dışında tutulur. Repo private.
