# characterized-notifications

Mac'e gelen bildirimleri, seçilen bir **karakterin** ağzından tek cümleye çevirip **doğal Türkçe sesle** **AirPods**'a okuyan, küçük ve estetik bir macOS menü çubuğu uygulaması. Kişisel, ticari olmayan bir proje.

> **Makara:** "Kanka, senin kız sana yürüme saati gelmiş; Elif akşam ne yapıyorsun diyor."
> **Asistan:** "Patron, size kötü bir haberim var. Ahmet yarınki toplantıya katılamayacağını bildirdi."

## Durum (24 Aralık 2026)

| Aşama | Durum |
|---|---|
| Fizibilite + Python prototipi (Ekim 2026) | ✅ Bildirim DB'si okunuyor; 6 TTS kıyaslandı (EMA Lightning kazandı); Haiku katmanı yazıldı, Mac'te ölçülmedi |
| Planlama ve dökümantasyon | ✅ `docs/` |
| Uygulama (M0–M7) | ⏳ Claude Code bulut oturumu tarafından yapılacak |

## Nereden başlamalı

| Kim | Dosya |
|---|---|
| Ajan (Claude Code) | [CLAUDE.md](CLAUDE.md) → [docs/00-index.md](docs/00-index.md) |
| Eren | [docs/11-environment-setup.md](docs/11-environment-setup.md) → [docs/START_PROMPT.md](docs/START_PROMPT.md) |

## Kısaca mimari

```
Bildirim DB'si → İzleyici → Ayrıştırıcı → Filtre ─┬─ hassas (OTP/banka) → Şablon ──────────┐
                                                   └─ normal → Haiku 5.5 → Doğrulayıcı ──────┴→ Kuyruk → Yerel TTS → sadece AirPods
```

Ayrıntı: [docs/03-architecture.md](docs/03-architecture.md).

## Eski prototip

`steps/`, `lib/`: Ekim 2026 Python prototipi (M0'da `prototype/` altına taşınacak). Geçmiş ve ölçümler: [docs/10-history.md](docs/10-history.md).
