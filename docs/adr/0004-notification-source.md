# ADR-0004 — Bildirim kaynağı

**Durum:** Kabul edildi (Ekim 2026 Adım 1 testiyle doğrulandı).

## Bağlam
macOS, üçüncü parti uygulamaların başka uygulamaların bildirimlerini okuması için resmi bir API sunmuyor.

## Seçenekler
| Seçenek | Durum |
|---|---|
| **usernoted SQLite DB'si** (`~/Library/Group Containers/group.com.apple.usernoted/db2/db`) + Full Disk Access | Ekim 2026'da çalıştı (WhatsApp, Mesajlar dahil) |
| Accessibility API ile bildirim balonunu okumak | Kırılgan; balon görünmezse (Odak modu) çalışmaz |
| `UNUserNotificationCenter` | Sadece uygulamanın kendi bildirimleri |

## Karar
DB'yi `db`, `db-wal`, `db-shm` olarak geçici klasöre kopyala → kopyayı salt okunur aç → `record JOIN app` → `rec_id > son_okunan`. Değişiklik algılama: `db-wal` üzerinde `DispatchSource` dosya olayları + 1 sn yedek yoklama.

## Sonuçlar
- Belgelenmemiş bir yol; macOS güncellemesi bozabilir → şema değişikliği algılama + teşhis logu (03 "Hata davranışları").
- FDA uygulamaya verilmeli; imza değişince izin sıfırlanabilir → sabit imza kimliği (06 §5).
- Sadece Mac'e düşen bildirimler okunur (telefondaki değil).

## Yeniden açma koşulu
Apple DB yerini/şifrelemesini değiştirirse.
