# 11 — Ortam kurulumu (Eren için)

Bulut oturumunu başlatmadan önce **bir kez** yapılacaklar. Toplam ~10 dakika.

## Neden bu adımlar gerekli

Bulut oturumu Anthropic'in **Linux** sanal makinesinde çalışır. Orada Mac uygulaması derlenemez, AirPods yoktur, bildirim veritabanı yoktur. Ajanın testleri **kendisinin** yapabilmesi için oturumun Claude Desktop üzerinden **senin Mac'inde komut çalıştırabilmesi** gerekir. Aşağıdaki adımlar bunu açar.

| Ne | Nerede çalışır |
|---|---|
| Araştırma, kod yazma, dökümantasyon | Bulut |
| Derleme, testler, model ölçümü, ses üretimi, Haiku çağrıları | **Senin Mac'in** (ajan uzaktan çalıştırır) |

## 1. Mac'te repo (Terminal)

```
cd ~/characterized-notifications
git pull
```

- **Tek klon kuralı:** Ekim'de iki ayrı klasör vardı. Başka bir `characterized-notifications` kopyası varsa sil; sadece `~/characterized-notifications` kalsın.
- **API anahtarı:** repo kökünde `.env` dosyası oluştur (şu an bu klasörde yok):
  ```
  ANTHROPIC_API_KEY=sk-ant-...
  ```
  VS Code'da kaydettiğinden emin ol (`Cmd+S`). Bu dosya `.gitignore`'da; repoya girmez. Anahtarı **sohbete yapıştırma** ve bulut ortamının değişkenlerine **koyma** (Console anahtarları bulut VM'de Aralık 2026'dan beri zaten engelli).

## 2. Claude Desktop: bulut oturumunun Mac'ini kullanmasına izin ver

Claude Desktop → **Settings → Code** (veya **Settings → Claude Code**) → **Remote Control** grubu:

1. **Use Remote Control from your phone and other devices** → **Continue and start new sessions**.
2. **Cloud sessions on this computer** → **Let cloud sessions use this computer** anahtarını aç → **Allow**.
3. **Folders** listesine `~/characterized-notifications` klasörünü ekle (**Add folder**).

Oturum boyunca Claude Desktop **açık** kalmalı.

## 3. claude.ai/code: bulut ortamı

claude.ai/code → ortam seçicisi → **yeni ortam** (veya Default'u düzenle):

| Ayar | Değer |
|---|---|
| Ad | `characterized-notifications` |
| Network access | **Limited** + **Allow package managers** işaretli |
| Allowed domains | `huggingface.co`<br>`*.huggingface.co`<br>`*.hf.co` |
| Environment variables | **Boş bırak** (anahtar koyma) |
| Setup script | Boş (ajan gerekirse kendisi önerir) |

Hugging Face aslında Mac'ten indirilecek; bu izin ajanın bulutta model kartlarını ve dosya listelerini okuyabilmesi için.

## 4. Oturumu başlat

1. claude.ai/code → **New session** → repo: `erenosma2626-dot/characterized-notifications` → ortam: `characterized-notifications`.
2. İzin modu: **Auto** (ajan dosya düzenleyip komut çalıştırırken her adımda onay sormasın). Daha kontrollü istersen **Accept edits**.
3. [START_PROMPT.md](START_PROMPT.md) içeriğini kopyalayıp ilk mesaj olarak gönder.
4. Ajan Mac klasörünü kullanmak için izin isteyince **Allow**.

## 5. Oturum sürerken

| Yap | Neden |
|---|---|
| Mac'i şarja tak, kapağı açık tut. Terminal'de `caffeinate -dims` çalıştır (bitince `Ctrl+C`) | Mac uyursa ajan testleri çalıştıramaz |
| AirPods'u yakında tut | M0, M1 ve M5'te kısa AirPods kontrolleri var |
| İzin pencerelerini onayla | Full Disk Access (bir veya iki uygulama için), gerekirse Ekran Kaydı (ekran görüntüleri için) |
| Ajan "Eren'in işi" diye toplu bir liste verince onu yap | Sadece fiziksel işler ve dinleme testleri |

## 6. Senden istenecek insan işleri (önceden bil)

| Ne zaman | Ne | Süre |
|---|---|---|
| M0 | FDA onayı; gerekirse App Store'dan **Xcode** kurulumu (~10 GB, ~30 dk indirme) | 5–30 dk |
| M1 | TTS kör dinleme testi (K-1) | ~10 dk |
| M3 | Karakter anketi (K-2) | ~5 dk |
| M5 | AirPods'u bir kez çıkarıp takma | 1 dk |
| M7 | Bir gün gerçek kullanım + 5 soruluk geri bildirim | 1 gün |

## 7. Maliyetler

| Kalem | Ne kadar |
|---|---|
| Bulut oturumu | Claude planının kullanım limitlerinden düşer; VM için ayrı ücret yok |
| Anthropic API (Haiku + hakem) | Hedef ≤ $1, tavan $2; ajan `evals/cost_log.csv`'de tutar |
| GitHub Actions | Kullanılmıyor ($0) |

## Sorun çıkarsa

| Belirti | Olası neden |
|---|---|
| Ajan "Mac'e bağlanamıyorum" diyor | Claude Desktop kapalı, Mac uykuda veya adım 2 eksik |
| "Bildirim DB'si okunamadı" | FDA verilmemiş veya izin verilen uygulama yeniden başlatılmamış |
| "API anahtarı yok" | `.env` yanlış klasörde veya kaydedilmemiş |
| Hugging Face indirmesi başarısız | İndirme Mac'te yapılmalı; bulutta ise adım 3'teki alan adları eksik |
