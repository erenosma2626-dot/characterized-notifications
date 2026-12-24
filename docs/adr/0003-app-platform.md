# ADR-0003 — Uygulama platformu

**Durum:** Kabul edildi.

## Bağlam
Estetik, küçük boyutlu, sürekli arka planda çalışan bir Mac uygulaması; CoreAudio (AirPods rotası), CoreMotion (baş hareketi), Keychain, FSEvents erişimi gerekiyor.

## Seçenekler
| Seçenek | Artı | Eksi |
|---|---|---|
| **Swift + SwiftUI `MenuBarExtra`** | Yerel görünüm, küçük boyut (~5–20 MB + model), Apple API'lerine doğrudan erişim, düşük RAM | Eren Swift bilmiyor; derleme sadece Mac'te |
| Python + `rumps` + py2app | Eren Python biliyor; prototip Python | Görünüm sınırlı, paket büyük (PyTorch ile ~1 GB), CoreMotion/CoreAudio erişimi zahmetli |
| Electron/Tauri | Web teknolojisi | Ağır (Electron) veya ek Rust araç zinciri (Tauri); menü çubuğu + ses API'leri için yine yerel köprü gerekir |

## Karar
**Swift 6 + SwiftUI**, `MenuBarExtra(.window)`, `LSUIElement` (Dock simgesi yok), minimum **macOS 15**, sadece arm64. Çekirdek mantık SwiftPM modüllerinde (test edilebilir); uygulama kabuğu ince.

## Sonuçlar
- Eren'in öğrenmesi için ajan her taşta Swift kavramlarını `journal/`'da sıfırdan açıklar.
- Python sadece `evals/` tarafında (veri bilimi araçları) ve gerekirse ADR-0005'te TTS yardımcı sürecinde kalır.

## Yeniden açma koşulu
Mac'te Xcode/Swift araç zinciri kurulamazsa veya TTS çalışma zamanı Swift'ten kullanılamazsa.
