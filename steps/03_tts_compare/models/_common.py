"""
Tüm TTS modelleri için ortak ölçüm düzeneği.

Her model dosyası (pocket.py, qwen.py, ...) sadece iki şey tanımlar:
    load()               -> model nesnesi
    synth(model, s)      -> (ses dizisi float32, örnekleme hızı)
Gerisini (süre ölçümü, CPU zamanı, RAM tepe değeri, ses seviyesi eşitleme,
dosyaya yazma, metrics.json) bu dosya yapar. Böylece her model aynı kurallarla ölçülür.
"""

import json
import os
import platform
import resource
import sys
import time

import numpy as np
import soundfile as sf

# Kıyaslamada okunacak cümleler. 'duygu' sadece duygu desteği olan modellerde kullanılır.
SENTENCES = [
    {"id": 1, "karakter": "makara", "duygu": "mutlu",
     "text": "Kanka, senin kızın sana yürüme saati gelmiş. Elif yazmış, akşam ne yapıyorsun diyor."},
    {"id": 2, "karakter": "corporate", "duygu": "üzgün",
     "text": "Patron, sana kötü bir haberim var. Ahmet yazmış, yarınki toplantı iptal olmuş diyor."},
    {"id": 3, "karakter": "sıcak", "duygu": "sakin",
     "text": "Matematik 2. sınıf grubundan yeni mesaj var. Resmi tatil saat 13.00'te başlıyor."},
    {"id": 4, "karakter": "şaşkın", "duygu": "şaşkın",
     "text": "Bak sen! Hepsiburada yine 3.000 TL indirim vaat ediyor. Bence boş ver."},
]

TARGET_DBFS = -20.0  # Kör testte ses yüksekliği yargıyı etkilemesin diye hepsi aynı seviyeye çekilir


def _peak_ram_mb():
    r = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    # macOS bayt, Linux kilobayt döndürür
    return r / (1024 * 1024) if platform.system() == "Darwin" else r / 1024


def _normalize(audio):
    audio = np.asarray(audio, dtype=np.float32).squeeze()
    rms = float(np.sqrt(np.mean(audio ** 2))) if audio.size else 0.0
    if rms > 0:
        audio = audio * (10 ** (TARGET_DBFS / 20) / rms)
    peak = float(np.max(np.abs(audio))) if audio.size else 0.0
    if peak > 0.99:  # kırpılmayı önle
        audio = audio * (0.99 / peak)
    return audio


def run(name, load, synth):
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join("outputs", "03", name)
    os.makedirs(out_dir, exist_ok=True)

    print(f"[{name}] model yükleniyor (ilk seferde indirme yapar)...", flush=True)
    t0 = time.perf_counter()
    model = load()
    load_s = time.perf_counter() - t0
    print(f"[{name}] yüklendi: {load_s:.1f} sn", flush=True)

    # Isınma: ilk çağrı her modelde yavaştır (önbellek, hazırlık). Ayrı ölçülür.
    t0 = time.perf_counter()
    synth(model, {"id": 0, "karakter": "-", "duygu": None, "text": "Merhaba, deneme."})
    warmup_s = time.perf_counter() - t0

    rows = []
    for s in SENTENCES:
        w0, c0 = time.perf_counter(), time.process_time()
        audio, sr = synth(model, s)
        gen_s = time.perf_counter() - w0
        cpu_s = time.process_time() - c0  # tüm thread'lerin toplam CPU zamanı
        audio = _normalize(audio)
        dur = len(audio) / sr
        sf.write(os.path.join(out_dir, f"{s['id']}.wav"), audio, sr, subtype="PCM_16")
        rows.append({"id": s["id"], "gen_s": gen_s, "cpu_s": cpu_s, "audio_s": dur, "sr": sr})
        print(f"[{name}] cümle {s['id']}: üretim {gen_s:.2f} sn | CPU {cpu_s:.2f} sn | "
              f"ses {dur:.1f} sn | RTF {gen_s / dur:.2f}", flush=True)

    metrics = {
        "model": name,
        "load_s": load_s,
        "warmup_s": warmup_s,
        "peak_ram_mb": _peak_ram_mb(),
        "sentences": rows,
    }
    with open(os.path.join(out_dir, "metrics.json"), "w") as f:
        json.dump(metrics, f, indent=2, ensure_ascii=False)
    print(f"[{name}] RAM tepe: {metrics['peak_ram_mb']:.0f} MB — bitti.", flush=True)
