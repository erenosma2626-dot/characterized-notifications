# ADR-0005 — TTS çalışma zamanı

**Durum:** Kabul edildi (24 Aralık 2026): **B, ONNX Runtime.**

## Bağlam
Ekim 2026'daki adayların çoğu PyTorch modeli. PyTorch'u uygulamaya gömmek ~1 GB demek ve NFR-3'ü (≤ 150 MB) ihlal eder. Ekim ölçümünde EMA'nın 1.26 GB RAM'inin neredeyse tamamı PyTorch'un kendisiydi.

## Seçenekler
| Seçenek | Boyut | Karmaşıklık | Risk |
|---|---|---|---|
| **A. Core ML** (`coremltools` ile dönüştür, ANE/GPU'da çalıştır) | ~model boyutu | Orta | Dönüştürülemeyen katmanlar; akış/özyinelemeli yapılar zor |
| **B. ONNX Runtime** (Swift paketi veya C API) | +~30 MB çalışma zamanı | Orta | Dışa aktarma (export) hataları, dinamik boyutlar |
| **C. MLX** (Swift veya Python) | Küçük | Orta-yüksek | Modeli MLX'e elle taşımak gerekebilir |
| **D. Python yardımcı süreç** (`engine/`; uygulama dışında sanal ortam, yerel soket/stdin JSON) | Uygulama küçük, motor ~1 GB diskte ayrı | Düşük | "Küçük uygulama" hedefini kısmen ihlal; kurulum adımı ekler; RAM yüksek |
| **E. `AVSpeechSynthesizer`** (Apple sistem sesi) | 0 | Çok düşük | Doğallık muhtemelen düşük (M1'de taban çizgisi olarak ölçülür) |

## Karar kuralı (M1)
1. Kazanan TTS A veya B ile dönüştürülebiliyor **ve** çıktısı orijinalle aynı (ASR ile CER farkı ≤ 0.5 puan, Eren'in kulağında fark yok) → A/B (daha küçük ve hızlı olan).
2. Değilse C denenir (yarım gün).
3. Hiçbiri olmazsa D, ama motor `engine/` altında izole, uygulama ilk açılışta kurar; NFR-3 "uygulama paketi" olarak ölçülür, motor ayrı raporlanır.
4. E her durumda **acil durum yedeği** olarak kalır.

## Sonuçlar
EMA Lightning üç ONNX dosyasına (35 MB) çevrildi; çıktı özgün modelle sayısal olarak aynı (en büyük fark 4e-4). Swift, kütüphaneyi (47 MB) `COrt` adlı ince C katmanıyla yükler. M4'te cümle başına p50 83 ms. Core ML denenmedi: ONNX hedefi karşıladığı için gerek kalmadı.
