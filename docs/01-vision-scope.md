# 01 — Vizyon ve kapsam

## Problem

AirPods'ta Siri bildirimleri **donuk ve robotik** okur: "WhatsApp'tan Elif: Akşam ne yapıyorsun gülen yüz". Bağlam yok, ton yok, kişilik yok. Üstelik bu özellik iPhone'a özel; **Mac'te çalışırken** gelen bildirimler için benzer bir deneyim yok.

## Çözüm

Mac'te arka planda çalışan küçük bir menü çubuğu uygulaması:

1. Yeni bildirimi yakalar.
2. Okunmaya değer mi diye filtreler.
3. Kullanıcının seçtiği **karakterin** ağzından, anlamı ve olguları koruyarak **tek kısa cümleye** çevirir (LLM).
4. **Doğal Türkçe** sesle seslendirir (yerel, açık kaynak TTS).
5. Sadece **AirPods takılıyken** kulağa okur.

## Hedef kullanıcı

Tek kullanıcı: **Eren** (MacBook Air M4, 16 GB, AirPods). Kişisel, keyfi, ticari olmayan proje. Dağıtım, App Store, çoklu kullanıcı yok.

## Kullanıcı hikâyeleri

| ID | Hikâye | Öncelik |
|---|---|---|
| US-1 | AirPods takılıyken bir WhatsApp mesajı gelince, seçtiğim karakterin sesiyle ve üslubuyla kulağıma okunsun. | Olmazsa olmaz |
| US-2 | İlk açılışta 4 karakteri örnek cümlelerle dinleyip birini seçebileyim. | Olmazsa olmaz |
| US-3 | Kötü bir haber gelince karakter şaka yapmasın; ciddi ve sakin söylesin. | Olmazsa olmaz |
| US-4 | Doğrulama kodları ve banka mesajları buluta gitmesin, kod hatasız okunsun. | Olmazsa olmaz |
| US-5 | Sınıf grupları ve reklamlar beni boğmasın: hangi uygulama/kişi/grup okunur, ben seçeyim. | Olmazsa olmaz |
| US-6 | AirPods'u çıkarınca okuma dursun, Mac hoparlöründen asla okunmasın. | Olmazsa olmaz |
| US-7 | Menü çubuğundan son okunanları görüp birini tekrar dinleyebileyim, tek tıkla duraklatabileyim. | Önemli |
| US-8 | Belirli kişilere farklı karakter atayabileyim (sevgili → Makara, hoca → Asistan). | Önemli |
| US-9 | Aynı kişiden art arda gelen mesajlar tek tek değil, özetlenerek okunsun. | Önemli |
| US-10 | Sessiz saatler ve Odak (Focus) modu açıkken okumasın. | Önemli |
| US-11 | AirPods Pro ile başımı sallayarak geç / tekrar et diyebileyim. | Güzel olur |
| US-12 | İnternet yokken de (yerel LLM ile veya şablonla) okumaya devam etsin. | Güzel olur |

## Kapsam dışı (v1)

- iPhone, iPad, Apple Watch uygulaması
- Bildirime sesle cevap verme
- App Store / notarization / başkalarına dağıtım
- Türkçe dışında dil
- Telefondaki (Mac'e düşmeyen) bildirimler
- Bulut tabanlı TTS (ses tamamen yerelde üretilir)

## Başarı ölçütleri (v1 kabul)

| Ölçüt | Hedef |
|---|---|
| Bildirim → sesin başlaması | p50 ≤ 2.5 sn, p95 ≤ 4 sn |
| Olgu koruma (isim, sayı, saat, tutar, kod) | Golden set'te %100 |
| Ciddi haberde şaka yapmama | Golden set'te %100 |
| Doğallık | Eren'in kör dinlemesinde Ekim 2026 kazananı EMA Lightning'den (4.25/5) **kötü değil** |
| Uygulama boyutu | ≤ 150 MB (hedef ≤ 60 MB), model dahil |
| Pil | Günde 100 okunan bildirimde ≤ %1 |
| Maliyet | Bildirim başına ≤ $0.0002 |
| Kararlılık | 8 saatlik çalışmada çökme yok, bellek sızıntısı yok |

Ayrıntılı ve ölçülebilir hali: [02-requirements.md](02-requirements.md).
