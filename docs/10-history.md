# 10 — Geçmiş: Ekim 2026 prototipi

Kod: `steps/`, `lib/` (M0'da `prototype/` altına taşınacak). Hepsi Python; Eren'in Mac'inde (MacBook Air M4, 16 GB) Terminal'den çalıştırıldı.

## Ne yapıldı, ne çıktı

| Adım | Script | Sonuç |
|---|---|---|
| 1. Bildirim DB'sini okuma | `steps/01_notif_test.py` | ✅ **Geçti.** Terminal'e FDA verilince `~/Library/Group Containers/group.com.apple.usernoted/db2/db` okundu. WhatsApp Desktop (`net.whatsapp.whatsapp`), Mesajlar/SMS (`com.apple.mobilesms`), Claude, SteelSeries bildirimleri düzgün çözüldü (`req.titl`, `req.subt`, `req.body`) |
| 2. İlk TTS denemesi | `steps/02_tts_test.py` | Pocket TTS TR çalıştı; Eren yeterince doğal bulmadı |
| 2b. TTS kıyası | `steps/03_tts_compare/` | 6 model, 2 kör tur → **EMA Lightning** seçildi (tablo: [05-model-selection.md](05-model-selection.md) §A6) |
| 3. Karakter + LLM | `steps/04_llm_character.py`, `lib/` | Kod yazıldı (Haiku 5.5, `thinking: disabled`, `effort: low`, JSON şeması, 6 örnek bildirim, maliyet ölçümü) ama **Mac'te hiç çalıştırılamadı**: `.env` yanlış klondaydı. Gerçek gecikme ve maliyet ölçülmedi |

## Bildirim DB'si hakkında öğrenilenler

| Gözlem | Sonuç |
|---|---|
| Tablolar: `record` (`rec_id`, `app_id`, `data`, `delivered_date`, …), `app` (`app_id`, `identifier`) | Sorgu: `record JOIN app` |
| `data` = binary plist; `req.titl` / `req.subt` / `req.body`; `date` (Apple epoch, 2001-01-01'den saniye; Unix'e +978307200) | Ayrıştırma basit |
| En yeni kayıtlar `db-wal`'da | Üçünü birlikte kopyala |
| WhatsApp grup başlığı: `~ Kişi — Grup`; `~` = rehberde kayıtlı değil | Ayrıştırıcı gerekli |
| Aynı mesaj iki gruba gönderilince iki bildirim | Dedupe gerekli |
| "📷 Sent a photo", "💟 Sent a sticker", "Sent 2 photos" | Medya şablonları |
| 15 bildirimin ~11'i sınıf grubu, 1'i reklam SMS'i | **Filtre şart**, yoksa kullanılmaz |
| `osascript display notification` → `com.apple.scripteditor2` | E2E testleri için bildirim üretme yolu |

## Ekim 2026 maliyet tahmini (ölçülmedi)

Haiku 5.5 ile bildirim başına ~500 girdi + ~40 çıktı token → ≈ $0.00007. $2 ≈ 29.000 bildirim. **M1'de gerçek ölçümle doğrulanmalı.**

## Dersler (ajan için)

[CLAUDE.md](../CLAUDE.md) "Öğrenilen tuzaklar" tablosu. Ek olarak:

- Eren'e hata mesajını yapıştırtmak yerine, hatanın kendisini ekrana basan araçlar yaz (prototipte `run_compare.py` başta hata göstermiyordu; 4 modelin 4'ü sessizce düştü).
- "Aynı hata" geri bildirimi gelirse önce **çalışan kodun sürümünü** doğrula (`git log -1`), sonra mantığı.
- Otomatik metrikler Türkçe doğallıkta yanıltıcı: Freya'nın yayınlanmış metrikleri iyiydi, Eren'in kulağında son sırada. İnsan dinlemesi son karardır.
