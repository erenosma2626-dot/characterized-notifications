# ADR-0009: ONNX Runtime kullanım kaydı kapalı

**Durum:** Kabul edildi (24 Aralık 2026).

**Sorun:** Resmi ONNX Runtime 1.32.0, kullanım kaydını varsayılan olarak Microsoft'a yollar ([Privacy.md](https://github.com/microsoft/onnxruntime/blob/v1.32.0/docs/Privacy.md)). `DisableTelemetryEvents` çağrısı bunu durdurmadı: v1 her açılışta birkaç yüz baytlık istekler attı.

**Karar:** `cort_load`, kütüphaneyi yüklemeden önce `ORT_DISABLE_TELEMETRY=1` ayarlar.

**Kanıt (Mac, motor 25 sn açık):** eski kod 2 istek (660 bayt), yeni kod 0 istek. Komut satırı aracı 3 saniyede kapandığı için sorunu göstermez; motor sürümü değişince deney uzun süreyle tekrarlanmalı.
