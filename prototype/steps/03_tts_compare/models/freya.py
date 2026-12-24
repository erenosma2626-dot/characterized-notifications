"""
FreyaTTS-small (183M) — tek ses ("Leyla"), klon ve duygu yok.

pip paketi yok; run_compare.py GitHub reposunu .tts_src/FreyaTTS altına klonlar,
bu dosya o klasörü Python yoluna ekler. Ses çözücü olarak VoxCPM2'nin AudioVAE'sini indirir.
"""

import os
import sys

from _common import run

ROOT = os.path.dirname(os.path.abspath(__file__))
FREYA_SRC = os.path.normpath(os.path.join(ROOT, "..", "..", "..", ".tts_src", "FreyaTTS"))
sys.path.insert(0, FREYA_SRC)


def load():
    from freyatts import FreyaTTS
    return FreyaTTS.from_pretrained("freyavoice/freya-tts", device="cpu")


def synth(tts, s):
    # Not: Freya'da seed sesi belirler (varsayılan seed = Leyla). Varsayılanı kullanıyoruz.
    return tts.synthesize(s["text"]), tts.sample_rate


if __name__ == "__main__":
    run("freya", load, synth)
