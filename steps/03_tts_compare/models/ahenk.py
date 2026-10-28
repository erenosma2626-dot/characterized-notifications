"""Ahenk Cep (8.6M, 34 MB) — tek ses, zayıf duygu (stil) desteği, trnorm metin normalleştirme."""

import sys

from _common import run

# Bizim duygu etiketlerimiz → Ahenk Cep stil adları
STYLE = {"mutlu": "cheerful", "üzgün": "sad", "sakin": "calm", "şaşkın": "surprised", None: "neutral"}


def load():
    from huggingface_hub import snapshot_download

    d = snapshot_download("ozgurguler/ahenk-cep-tr", allow_patterns=["*.pt", "ahenk_cep.py"])
    sys.path.insert(0, d)
    from ahenk_cep import AhenkCep

    return AhenkCep(f"{d}/student.pt", f"{d}/decoder.pt")


def synth(tts, s):
    audio, sr = tts.say(s["text"], style=STYLE.get(s["duygu"], "neutral"))
    return audio, sr


if __name__ == "__main__":
    run("ahenk_cep", load, synth)
