"""EMA Lightning (8.6M, ~34 MB) — tek ses, klon ve duygu yok. Ahenk Cep bu mimarinin üstüne kurulu.

Not: Model kartındaki .lightning() sadece NVIDIA GPU'da işe yarar; Mac'te düz EMA kullanılır.
"""

from _common import run


def load():
    from ema_lightning import EMA
    return EMA(device="cpu")


def synth(tts, s):
    sp = tts.say(s["text"], seed=0)
    return sp.audio, sp.sample_rate


if __name__ == "__main__":
    run("ema", load, synth)
