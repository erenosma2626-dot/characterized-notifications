# Dökümantasyon haritası

Son güncelleme: 24 Aralık 2026 · Durum: **Planlama tamam, uygulama başlamadı** (Ekim 2026 Python prototipi var).

## Dosyalar

| Dosya | İçerik | Kimin için |
|---|---|---|
| [01-vision-scope.md](01-vision-scope.md) | Ürün vizyonu, kullanıcı hikâyeleri, kapsam dışı | Herkes |
| [02-requirements.md](02-requirements.md) | Fonksiyonel (FR) ve fonksiyonel olmayan (NFR) gereksinimler, ölçülebilir eşikler | Ajan (kabul kriterleri) |
| [03-architecture.md](03-architecture.md) | Bileşenler, veri akışı, teknoloji seçimleri | Ajan |
| [04-characters.md](04-characters.md) | 4 karakter, kişilik, ton kuralları, çıktı sözleşmesi | Ajan + Eren |
| [05-model-selection.md](05-model-selection.md) | Güncel TTS ve LLM modellerini tarama + seçme protokolü | Ajan |
| [06-testing-strategy.md](06-testing-strategy.md) | Test piramidi; neyin nerede (bulut / Mac) otomatik test edildiği | Ajan |
| [07-roadmap.md](07-roadmap.md) | Kilometre taşları M0–M7, her birinin "bitti" tanımı | Ajan + Eren |
| [08-ui-design.md](08-ui-design.md) | Menü çubuğu uygulaması tasarımı, ekranlar, estetik ilkeler | Ajan |
| [09-privacy-security.md](09-privacy-security.md) | Ne Mac'ten çıkar, ne çıkmaz; anahtar yönetimi | Ajan + Eren |
| [10-history.md](10-history.md) | Ekim 2026 prototipi: yapılanlar, ölçümler, dersler | Ajan |
| [11-environment-setup.md](11-environment-setup.md) | Eren'in bulut oturumunu başlatmadan önce yapacakları | **Eren** |
| [START_PROMPT.md](START_PROMPT.md) | Bulut oturumuna yapıştırılacak başlangıç mesajı | **Eren** |
| [adr/](adr/) | Mimari karar kayıtları (ADR) | Ajan |
| `journal/` | Her kilometre taşı sonunda ajanın yazdığı öğrenme notları | Eren |

## Terimler

| Terim | Anlamı |
|---|---|
| **Bildirim DB'si** | macOS'un bildirim geçmişini tuttuğu SQLite dosyası: `~/Library/Group Containers/group.com.apple.usernoted/db2/db` |
| **FDA** | Full Disk Access (Tam Disk Erişimi). Bildirim DB'sini okumak için gereken macOS izni |
| **TCC** | macOS'un izin sistemi (Transparency, Consent, Control) |
| **TTS** | Text-to-Speech, metinden ses üretimi |
| **RTF** | Real-Time Factor = üretim süresi / ses süresi. < 1 ise gerçek zamandan hızlı |
| **CER / WER** | Karakter / kelime hata oranı. TTS çıktısı bir ASR (konuşma tanıma) modeliyle geri yazıya çevrilip orijinal metinle karşılaştırılarak ölçülür |
| **UTMOS** | Otomatik doğallık tahmini (1–5). İnsan dinleme testinin yerini tutmaz, ön eleme için kullanılır |
| **Karakter** | LLM'in bildirimi yeniden yazarken kullandığı kişilik (Makara, Patron'un Asistanı, …) |
| **Golden set** | Elle etiketlenmiş, sentetik bildirimlerden oluşan sabit test kümesi (`evals/golden/`) |
| **ADR** | Architecture Decision Record: bir kararın bağlamı, seçenekleri, gerekçesi |
| **Bağlı bilgisayar** | Bulut oturumunun Claude Desktop üzerinden Eren'in Mac'inde komut çalıştırabilmesi |
