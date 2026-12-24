# Mimari karar kayıtları (ADR)

| ADR | Karar | Durum |
|---|---|---|
| [0001](0001-tts.md) | TTS modeli | Geçici: EMA Lightning (M1'de yeniden doğrulanacak) |
| [0002](0002-llm.md) | Karakter LLM'i | Geçici: Claude Haiku 5.5 (M1'de doğrulanacak) |
| [0003](0003-app-platform.md) | Uygulama platformu | Kabul edildi: yerel Swift/SwiftUI menü çubuğu uygulaması |
| [0004](0004-notification-source.md) | Bildirim kaynağı | Kabul edildi: usernoted SQLite DB, kopyala-oku |
| [0005](0005-tts-runtime.md) | TTS çalışma zamanı | **Açık**: Core ML / ONNX uygulama içinde mi, Python yardımcı süreç mi (M1 denemesi karar verir) |
| [0006](0006-sensitive-content.md) | Hassas içerik | Kabul edildi: OTP/banka LLM'e gitmez |

Yeni ADR şablonu: `Bağlam` / `Seçenekler` / `Karar` / `Sonuçlar` / `Yeniden açma koşulu`. Bir ADR'yi değiştirmek için yenisini yaz, eskisini "Yerine geçti: ADR-xxxx" diye işaretle.
