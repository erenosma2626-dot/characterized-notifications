#!/usr/bin/env python3
"""Eval-T: cümleleri cn-cli ile seslendirir, konuşma tanımayla geri yazar, harf hatasını (CER) ölçer.

Kullanım: python evals/tts/asr_check.py <cn-cli yolu> <çıktı.csv> [karakter] [parça/toplam]
"""
import csv
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import soundfile as sf
from faster_whisper import WhisperModel

cli, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2])
character = sys.argv[3] if len(sys.argv) > 3 else "makara"
part, total = map(int, (sys.argv[4] if len(sys.argv) > 4 else "0/1").split("/"))
root = Path(__file__).resolve().parents[2]
rows = [json.loads(x) for x in open(root / "evals/golden/tts_sentences.jsonl", encoding="utf-8")][part::total]
model = WhisperModel("large-v3-turbo", device="cpu", compute_type="int8", cpu_threads=2)


def key(text):
    """İki tarafı da okunuşa çevir; boşluk ve noktalama farkını sayma."""
    spoken = subprocess.run([cli, "normalize", "--text", text], capture_output=True, text=True).stdout.lower()
    return re.sub(r"[^a-zçğıöşü]", "", spoken.replace("â", "a"))


NUMBERS = "sıfır bir iki üç dört beş altı yedi sekiz dokuz".split()


def code_key(text):
    """Kod cümlelerinde "4 8 2", "482" ve "dört, sekiz, iki" aynıdır: sadece rakam dizisine bak."""
    words = re.findall(r"\d|[a-zçğıöşü]+", text.lower())
    return "".join(str(NUMBERS.index(x)) if x in NUMBERS else x if x.isdigit() else "" for x in words)


def distance(a, b):
    prev = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i]
        for j, y in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[-1] + 1, prev[j - 1] + (x != y)))
        prev = cur
    return prev[-1]


errors = letters = 0
with tempfile.TemporaryDirectory() as tmp, open(out, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["id", "category", "cer", "text", "heard"])
    for r in rows:
        wav = f"{tmp}/a.wav"
        subprocess.run([cli, "say", "--text", r["text"], "--character", character, "--out", wav], check=True, capture_output=True, cwd=root / "app")
        x = sf.read(wav, dtype="float32")[0]
        audio = x[: len(x) // 3 * 3].reshape(-1, 3).mean(1)  # 48 kHz -> 16 kHz
        heard = " ".join(s.text.strip() for s in model.transcribe(audio, language="tr", beam_size=5)[0])
        a, b = (code_key if r["category"] == "kod" else key)(r["text"]), (code_key if r["category"] == "kod" else key)(heard)
        d = distance(a, b)
        errors, letters = errors + d, letters + len(a)
        w.writerow([r["id"], r["category"], f"{d/len(a):.3f}", r["text"], heard])
print(f"{character} {part}/{total}: hata {errors} harf {letters}")
