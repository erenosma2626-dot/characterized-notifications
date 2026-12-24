# ADR-0008: Otomatik mod ve tarz dosyası

**Durum:** Kabul edildi (24 Aralık 2026). Model seçimi açık.

## Bağlam
Eren kendi konuşma tarzını, kişileri ve grup kurallarını bir md dosyasında yazdı. Uygulama buna göre kimin okuyacağına, neyin okunacağına ve cümlenin nasıl kurulacağına karar vermeli.

## Karar: kararları kod verir, cümleyi model kurar

| İş | Yapan | Neden |
|---|---|---|
| Karakter seçimi, ders grubu süzgeci, 3 dk sessizlik, mesaj sayacı, hafıza | Kod (`Director`) | Anında, bedava, test edilebilir; model yanılıp mesaj yutamaz |
| "Duyuru mu, sohbet mi", "kompleks ders mi, karmaşık mı" | Önce kod eler, kalanı model onaylar | Emin olunmayan duyuru okunur |
| Cümle ve özet | Model (`StyleModel`) | Tek protokol; başka sağlayıcı eklemek kolay |
| Gönderen adı atlanmışsa eklemek, sayı ve ciddiyet denetimi | Kod (`StyleWriter`) | Denetimden geçmeyen cümle yerine hazır kalıp okunur |

## Gizlilik
- Tarz dosyası `~/Library/Application Support/Kulaktan/tarz.md` altında durur, repoya girmez. Claude seçiliyse her istekte ilgili bölümleri Anthropic'e gider (yaklaşık 11 bin harf).
- "Grup adı: okunmaz" olan grupların adı modele gönderilmez; cümlede çıkarsa cümle atılır.
- Ders gruplarından yalnızca konu kelimesi ya da sınav geçen mesajlar ve başlayan konuşmanın devamı modele gider; kişilerin yalnızca ilk adı gider.
- Kod, şifre ve banka mesajları modele ve hafızaya girmez. Hafıza diske yazılmaz.

## Sınırlar
- Kullanıcının kendi cevapları bildirimlerde yoktur, hafızada da olmaz.
- AirPods takılı değilken biten konuşmanın özeti okunmaz.
- Grup hiç 3 dakika susmazsa özet bekler; en fazla son 200 mesaj tutulur.
- Apple'ın yerel modeli uzun rehberi kullanamaz; otomatik modda onun yerine hazır kalıplar konuşur.
