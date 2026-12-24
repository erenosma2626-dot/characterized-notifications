#!/usr/bin/env python3
"""
Adım 2 — Türkçe TTS'i yerelde çalıştırıp AirPods'tan duymak.

Ne yapar:
  1. Varsayılan ses çıkışının ne olduğunu yazdırır (AirPods mu?).
  2. Pocket TTS Turkish modelini yükler (ilk seferde ~440 MB indirir).
  3. Projeye benzeyen 4 örnek cümleyi farklı ses + duygu ile üretir.
  4. Her birinin üretim süresini ölçer ve sırayla çalar.

Ses dosyaları outputs/ klasörüne kaydedilir (repoya girmez, .gitignore'da).

Çalıştırma (repo kök klasöründen, sanal ortam aktifken):
    python steps/02_tts_test.py
"""

import os
import subprocess
import sys
import time

# (etiket, ses, duygu, cümle) — duygu None ise nötr okunur
SAMPLES = [
    ("makara", "male_2", "mutlu",
     "Kanka, senin kızın sana yürüme saati gelmiş. Elif yazmış, akşam ne yapıyorsun diyor."),
    ("corporate", "male_3", "üzgün",
     "Patron, sana kötü bir haberim var. Ahmet yazmış, yarınki toplantı iptal olmuş diyor."),
    ("sıcak", "female_2", "sakin",
     "Matematik 2. sınıf grubundan yeni mesaj var. Resmi tatil saat 13.00'te başlıyor."),
    ("şaşkın", "female_1", "şaşkın",
     "Bak sen! Hepsiburada yine 3.000 TL indirim vaat ediyor. Bence boş ver."),
]

OUT_DIR = "outputs"


def default_output_device():
    """macOS'ta o an varsayılan ses çıkışının adını bul."""
    try:
        txt = subprocess.run(
            ["system_profiler", "SPAudioDataType"],
            capture_output=True, text=True, timeout=15,
        ).stdout
    except Exception:
        return None
    current = None
    for line in txt.splitlines():
        s = line.strip()
        # Cihaz adları "AirPods Pro:" gibi iki nokta ile biten satırlardır
        if s.endswith(":") and not s.startswith(("Audio", "Devices")):
            current = s[:-1]
        if s == "Default Output Device: Yes":
            return current
    return None


def main():
    device = default_output_device()
    print(f"Varsayılan ses çıkışı: {device or 'bulunamadı'}")
    if device and "airpods" not in device.lower():
        print("   ⚠️  AirPods değil. Test yine çalışır ama sesi bu cihazdan duyarsın.\n")

    try:
        from pocket_tts_turkish import TurkishTTS, save_wav
    except ImportError:
        print("\n❌ pocket-tts-turkish kurulu değil. Önce: pip install -r requirements.txt")
        sys.exit(1)

    print("\nModel yükleniyor (ilk seferde ~440 MB indirir, birkaç dakika sürebilir)...")
    t0 = time.perf_counter()
    tts = TurkishTTS.from_pretrained(device="cpu")
    print(f"Model hazır: {time.perf_counter() - t0:.1f} sn\n")

    os.makedirs(OUT_DIR, exist_ok=True)
    results = []

    for i, (label, voice, emotion, text) in enumerate(SAMPLES, 1):
        t0 = time.perf_counter()
        audio = tts.generate(text, voice=voice, emotion=emotion, seed=42)
        gen = time.perf_counter() - t0
        dur = len(audio) / tts.sample_rate
        path = os.path.join(OUT_DIR, f"02_{i}_{label}.wav")
        save_wav(path, audio, tts.sample_rate)
        results.append((label, voice, emotion, gen, dur))

        print(f"[{i}] {label} | ses={voice} | duygu={emotion}")
        print(f"    \"{text}\"")
        print(f"    üretim {gen:.2f} sn | ses süresi {dur:.1f} sn | RTF {gen / dur:.2f}")
        print("    ▶ çalınıyor...")
        subprocess.run(["afplay", path])  # macOS'un yerleşik oynatıcısı; varsayılan çıkışa çalar
        print()

    print("Özet")
    print(f"{'karakter':<10} {'ses':<9} {'duygu':<7} {'üretim':>8} {'süre':>6} {'RTF':>5}")
    for label, voice, emotion, gen, dur in results:
        print(f"{label:<10} {voice:<9} {emotion:<7} {gen:>7.2f}s {dur:>5.1f}s {gen / dur:>5.2f}")
    print("\nRTF < 1 → sesi, okunma süresinden daha hızlı üretiyor demek.")
    print(f"Dosyalar: {os.path.abspath(OUT_DIR)}  (tekrar dinlemek için: afplay outputs/02_1_makara.wav)")


if __name__ == "__main__":
    main()
