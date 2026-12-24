# 08 — Arayüz tasarımı

## İlkeler

| İlke | Uygulaması |
|---|---|
| **Görünmez olmalı** | Uygulamanın asıl arayüzü kulak. Ekran sadece ayar ve kontrol için. Dock simgesi yok (`LSUIElement = YES`) |
| **Yerel macOS hissi** | SwiftUI standart bileşenleri, SF Symbols, sistem fontu, `.regularMaterial` arka planlar; açık/koyu mod otomatik |
| **Küçük** | Tek pencere sihirbazı + tek ayarlar penceresi + menü açılır penceresi. Özel görsel varlık en aza indirilir |
| **Kişilik karakterlerde** | Görsel kimlik karakter kartlarında: her karakterin bir rengi, bir SF Symbol'ü ve örnek cümlesi |
| **Dürüst durum** | Simge her zaman gerçek durumu gösterir: hazır / okuyor / duraklatıldı / izin eksik / AirPods yok |

## Menü çubuğu simgesi

| Durum | Simge (SF Symbol önerisi) |
|---|---|
| Hazır, AirPods bağlı | `airpods` |
| Okuyor | `airpods` + hafif animasyon (`symbolEffect(.variableColor)`) |
| Duraklatıldı | `airpods` üstü çizili veya `pause.circle` |
| AirPods yok | `airpods` soluk (`.secondary`) |
| İzin eksik / hata | `exclamationmark.triangle` |

## Açılır pencere (MenuBarExtra `.window` stili, ~320 pt genişlik)

```
┌──────────────────────────────────┐
│  🎧 AirPods Pro · bağlı      ⏸   │  ← durum satırı + duraklat
├──────────────────────────────────┤
│  [Makara kartı]  Esprili kankan ▾ │  ← aktif karakter, değiştirilebilir
├──────────────────────────────────┤
│  Son okunanlar                    │
│  14:02  WhatsApp · Elif       ▶   │  ← satıra tıkla: karakter cümlesi açılır
│  13:58  Mesajlar · Kod        ▶   │
│  13:41  Slack · Ahmet         ▶   │
├──────────────────────────────────┤
│  Sessiz saatler 23:00–08:00   ○   │
│  Ayarlar…              Çık        │
└──────────────────────────────────┘
```

## Ayarlar penceresi (`Settings` sahnesi, sekmeli)

| Sekme | İçerik |
|---|---|
| Karakterler | 4 karakter kartı (renk, sembol, açıklama, ▶ örnek dinle), varsayılan karakter seçimi, hız kaydırıcısı |
| Kaynaklar | Uygulama listesi (aç/kapat), kişi/grup kuralları tablosu (her zaman / asla / özetle / karakter ata) |
| Zamanlama | Sessiz saatler, Odak modu davranışı, kuyruk davranışı (AirPods yokken at/beklet) |
| Gelişmiş | API anahtarı (Keychain), model bilgisi, gecikme istatistikleri, log klasörünü aç, girişte başlat |

## İlk açılış sihirbazı (FR-27)

| Adım | Ekran | Bitme koşulu |
|---|---|---|
| 1 | Hoş geldin: tek cümle ne yaptığı + "Başla" | Tıklama |
| 2 | Tam Disk Erişimi: neden gerekli (1 cümle), "Sistem Ayarları'nı aç" düğmesi (`x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles`) | Uygulama izni algılar (1 sn'de bir DB okumayı dener), otomatik geçer |
| 3 | AirPods: "AirPods'unu tak" + canlı durum | Varsayılan çıkış AirPods |
| 4 | Karakter seçimi: 4 kart, her biri aynı örnek bildirimi kendi üslubuyla okur | Seçim |
| 5 | API anahtarı (atlanabilir → şablon modu) | Girildi veya atlandı |
| 6 | Deneme: "Kendine bir deneme bildirimi gönder" düğmesi | Okuma duyuldu ("Duydum" düğmesi) |

## Karakter kartı görsel dili

| Karakter | Renk | SF Symbol |
|---|---|---|
| Makara | turuncu | `face.smiling` |
| Asistan | lacivert | `briefcase` |
| Spiker | gri | `mic` |
| Anlatıcı | mor | `book.closed` |

## Kontrol listesi (M4 PR'ında ekran görüntüleriyle)

- [ ] Açık ve koyu modda tüm ekranlar
- [ ] Simgenin 5 durumu
- [ ] Sihirbazın 6 adımı
- [ ] Dock'ta simge yok
- [ ] VoiceOver etiketleri (en azından düğmeler)
- [ ] Pencere boyutları sabit ve taşma yok
- [ ] `.app` boyutu raporlandı

Ekran görüntüsü alma: Mac'te `screencapture -l <windowid>` veya `-R x,y,w,h`. Ekran Kaydı izni gerekirse Eren'den tek seferlik istenir.
