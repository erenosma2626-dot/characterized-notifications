<p align="center"><img src="docs/images/afis.png" alt="Kulaktan: Mac'ine gelen bildirimleri, seçtiğin karakterin ağzından AirPods'una fısıldar"></p>

Kulaktan, macOS için küçük bir menü çubuğu uygulaması. Bildirimin gelir, seçtiğin karakter onu tek cümleye çevirir ve doğal bir Türkçe sesle kulağına okur. Ses yalnızca AirPods'tan çıkar, hoparlörden asla.

## Aynı mesaj, dört karakter

> **Elif:** Akşam ne yapıyorsun? Canım sıkıldı

| Karakter | Kulağına gelen |
|---|---|
| **Makara**, lafını esirgemeyen kankan | "Kanka, Elif akşam ne yaptığını soruyor; canı sıkılmış, bence bu bir davet." |
| **Asistan**, işini bilen yardımcı | "Elif akşam planınızı soruyor, biraz canı sıkılmış; ilginize sunarım." |
| **Spiker**, lafı uzatmaz | "Elif'ten mesaj: canı sıkılmış, akşam ne yaptığını soruyor." |
| **Anlatıcı**, hayatını belgesel gibi anlatır | "Ve akşam yaklaşırken Elif, kahramanımıza o soruyu sordu: ne yapıyorsun?" |

## Otomatik mod: senin tarzınla

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/menu-otomatik-koyu.png"><img align="right" width="300" src="docs/images/menu-otomatik-acik.png" alt="Otomatik mod açıkken menü"></picture>

Nasıl konuştuğunu bir dosyaya yazarsın, Kulaktan gerisini kendisi seçer:

- **Kişiye göre karakter.** Yakın arkadaşı Makara, ders grubunu Asistan, sınav duyurusunu Spiker okur.
- **Hikâyeyi bağlar.** Arkadaşın üst üste yazınca "işte sonra..." diye kaldığı yerden sürdürür.
- **Kalabalık grubu süzer.** Yalnızca senin seçtiğin konular okunur, konuşma bitince özeti gelir. Okunmayanlar menüde durur.
- **Ne zaman susacağını bilir.** Kötü haberde espri yapmaz, grup adını gizli tutmasını istersen söylemez.

Dosyanın biçimi için [örnek tarz dosyasına](evals/golden/ornek-tarz.md) bak.

<br clear="right">

## Kurulum

Apple Silicon Mac ve macOS 15 ya da üstü gerekir.

1. [Son sürümden](../../releases/latest) `.dmg` dosyasını indir, Kulaktan'ı Uygulamalar'a sürükle.
2. İlk açılışta macOS "geliştirici doğrulanamadı" der. Sistem Ayarları → Gizlilik ve Güvenlik → **Yine de Aç**'a bas.
3. Sihirbazı izle. Bildirimleri okuyabilmesi için Tam Disk Erişimi ister; macOS'ta bunun başka yolu yok.

Uyarı normal: uygulama kişisel bir proje, Apple'ın ücretli geliştirici imzası yok. İmza her sürümde değiştiği için güncelleyince Tam Disk Erişimi'nde Kulaktan'ı silip yeniden eklemen gerekir.

## Cümleyi kim kuruyor, mesajın nereye gidiyor?

<picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/ayar-gizlilik-koyu.png"><img align="right" width="340" src="docs/images/ayar-gizlilik-acik.png" alt="Cümleleri kimin kuracağını seçtiğin ayar ekranı"></picture>

| Seçenek | Ücret | Mesajın |
|---|---|---|
| Hazır kalıplar (varsayılan) | Bedava | Mac'inde kalır |
| Apple'ın yerel modeli (macOS 26+) | Bedava | Mac'inde kalır |
| Claude Haiku | Kendi API anahtarın | Anthropic'e gider |

- Ses her zaman Mac'inde üretilir.
- Doğrulama kodu, şifre ve banka mesajları hiçbir modele gönderilmez.
- Claude ile otomatik modda tarz dosyanın ilgili bölümleri de her istekte Anthropic'e gider.
- Modelin cümlesi denetlenir: sayı değişmişse ya da kötü habere espri katılmışsa hazır kalıp okunur.

<br clear="right">

## Nasıl çalışıyor

```mermaid
flowchart LR
  A[macOS bildirimi] --> B{Okunacak mı,<br>kim okuyacak?}
  B -->|kod, şifre, banka| C[Hazır kalıp]
  B -->|diğerleri| D[Seçtiğin model]
  D --> E{Sayılar ve ton<br>doğru mu?}
  E -->|hayır| C
  E -->|evet| F[Yerel Türkçe ses]
  C --> F
  F --> G[AirPods]
```

Swift 6 ve SwiftUI ile yazıldı. Ses, ONNX Runtime üzerinde çalışan 8,6 milyon parametreli [EMA Lightning](https://huggingface.co/canberkkkkkk/ema-lightning) modelinden geliyor. Uygulama yaklaşık 80 MB. M4 MacBook Air'de hazır kalıplarla mesajdan sese 0,2-0,5 saniye; Claude Haiku buna ilk ölçümlerde 1,5-3,3 saniye ekledi.

## Kaynaktan derleme

Xcode gerekmez; Command Line Tools ve `uv` yeter. İlk derleme ses motorunu da kurar.

```bash
./scripts/build_app.sh
```

```bash
./scripts/check.sh
```

Otomatik modu uydurma bir sohbetle, bildirim beklemeden denemek için:

```bash
cd app && swift run -c release cn-cli style --file ../evals/golden/ornek-tarz.md --chat ../evals/golden/ornek-sohbet.jsonl
```

| Klasör | İçerik |
|---|---|
| `app/` | Uygulama, komut satırı aracı (`cn-cli`), testler |
| `docs/` | Tasarım ve [kararların gerekçeleri](docs/adr/), yapılanların [özeti](docs/journal/v1.md) |
| `evals/` | Uydurma test mesajları, ses ve cümle ölçümleri |
| `scripts/` | Derleme, test, paketleme (`package.sh`) |
| `prototype/` | Ekim 2026 Python denemeleri |

## Bilinen eksikler

- Bildirimler macOS'un belgelenmemiş veritabanından okunur; büyük bir macOS güncellemesi bunu bozabilir.
- WhatsApp'ta sessize aldığın sohbet bildirim göndermez, dolayısıyla okunmaz.
- Pil etkisi ve saatlerce kesintisiz çalışma henüz ölçülmedi.

## Lisanslar

Kişisel, ticari olmayan bir proje. Paketteki EMA Lightning Apache-2.0, ONNX Runtime MIT lisanslı; metinleri uygulamanın içinde ve [`app/Resources/Lisanslar`](app/Resources/Lisanslar) altında.
