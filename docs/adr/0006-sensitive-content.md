# ADR-0006 — Hassas içerik buluta gitmez

**Durum:** Kabul edildi.

## Bağlam
Doğrulama kodları, banka hareketleri, şifre bildirimleri hem gizlilik hem güvenlik açısından buluta gönderilmemeli. Ayrıca LLM'in bir kodu yanlış yazma riski kabul edilemez.

## Karar
LLM'den **önce** çalışan yerel, deterministik bir `SensitivityClassifier` ([09-privacy-security.md](../09-privacy-security.md) kuralları). `otp | banking | secret` → `TemplateEngine`; kodlar rakam rakam okunur. Şüphede şablon (recall öncelikli).

## Sonuçlar
- Golden set'te hassas kayıtlarda recall %100 zorunlu; E2E-3 API çağrısı olmadığını doğrular.
- Bazı normal mesajlar gereksiz yere şablonla okunabilir (kabul edilebilir).

## Yeniden açma koşulu
Yok; bu bir gizlilik ilkesi.
