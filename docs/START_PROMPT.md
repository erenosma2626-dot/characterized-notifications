# Başlangıç mesajı

Aşağıdaki çizginin altındaki metni bulut oturumuna **ilk mesaj** olarak yapıştır.

---

Merhaba. Bu repoda Mac'e gelen bildirimleri seçtiğim bir karakterin ağzından doğal Türkçe sesle AirPods'uma okuyan küçük ve estetik bir macOS menü çubuğu uygulaması yapacağız. Planlama tamam; uygulamayı sen yapacaksın.

Önce `CLAUDE.md`'yi, sonra oradaki okuma sırasıyla `docs/` klasörünü baştan sona oku. Bütün kurallar, gereksinimler, mimari, yol haritası ve test stratejisi orada.

Çalışma şeklimiz:

1. **Kodu da testleri de sen yapıyorsun.** Ben yazılımcı değilim; gözden geçiren ve öğrenen tarafım. Benden sadece fiziksel işleri (izin onayı, AirPods takmak, Xcode kurmak) ve dinleme testlerini iste, onları da toplu ve hazır komutlarla.
2. **Mac'im bu oturuma bağlı** (Claude Desktop üzerinden). Derleme, testler, model ölçümleri ve Haiku çağrıları orada çalışacak. Repo Mac'te `~/characterized-notifications`'ta; API anahtarı oradaki `.env`'de. Bağlantı yoksa bana söyle.
3. **Güncel modelleri sen tara ve seç.** Ekim 2026'daki seçimler (EMA Lightning, Claude Haiku 5.5) sadece başlangıç adayı. `docs/05-model-selection.md`'deki protokolü uygula: aday tarama → sert filtreler → Mac'te otomatik ölçüm → kısa liste için benim kör dinlemem → önceden yazılı karar kuralı.
4. Kilometre taşlarını sırayla ilerlet (M0 → M7). Her taş için ayrı dal + PR + `docs/journal/Mx.md`. Bir taşı, "Bitti" tanımındaki her maddeyi Mac'te çalıştırıp çıktısını göstermeden kapatma.
5. API bütçesi toplam $2, hedef ≤ $1. Her çağrıyı `evals/cost_log.csv`'ye yaz. Gerçek bildirim içeriğini benim açık onayım olmadan API'ye gönderme ve asla repoya koyma.
6. Benimle Türkçe, kısa, nicel konuş; tablo kullan. Belirsizlik ve eksikleri açıkça söyle. Her taşın sonunda "Okurken anlaman için" bölümünde yeni kavramları bana sıfırdan anlat.

Şimdi **M0**'la başla: Mac envanterini çıkar, repoyu yeni yapıya geçir, ve M0'ı bitirmek için benden ne gerekiyorsa tek bir listede iste.
