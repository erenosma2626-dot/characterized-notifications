# ADR-0007: Bedava yazıcı olarak Apple'ın yerel modeli

**Durum:** Kabul edildi (24 Aralık 2026). Haiku'yu (ADR-0002) değiştirmez, yanına eklenir.

## Bağlam
Eren bedava bir seçenek istedi. Apple'ın Foundation Models çatısı macOS 26+ ile gelir, Türkçe destekler, indirme ve anahtar istemez, mesaj Mac'ten çıkmaz.

## Denenenler (MacBook Air M4, uydurma mesajlar)

| Yöntem | Sonuç |
|---|---|
| Haiku'nun talimatıyla cümlenin tamamı | 19 mesajın 6'sında anlam kaydı, 1 ret; p50 985 ms |
| Kısaltılmış talimatla cümlenin tamamı | Maç daveti, "aşağıdayız" gibi mesajlar yine bozuldu; 32 mesajda 3 ret; p50 701 ms |
| **Yalnızca giriş, mesaj aynen eklenir** | 56 cümlenin hepsi doğrulamadan geçti; p50 455 ms, p95 583 ms |

## Karar
Model en fazla 9 kelimelik girişi yazar ("Kanka, Elif sinemaya çağırdı"), mesajı kod aynen ekler. Ciddi haber, reklam, birden çok mesaj ve 16 kelimeden uzun metin modele gitmez, hazır kalıpla okunur. Yanıt 5 saniyede gelmezse de kalıp okunur.

`permissiveContentTransformations` ayarı kullanılır: varsayılan güvenlik filtresi "iyi geceler" ve "hayırlı cumalar" gibi mesajları reddediyordu.

## Bedeli
- Karakter yalnızca girişte duyulur; espri ve özet Haiku'ya göre sınırlı.
- Giriş ara sıra tuhaf ya da yanlış: "Elif'in kahramanımızdan yarın arama isteği vardı". Ardından mesajın aslı okunur.
- Model macOS güncellemesiyle değişebilir; `cn-cli eval --engine apple` ile yeniden bakılmalı.
