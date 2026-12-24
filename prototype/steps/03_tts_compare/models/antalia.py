"""Antalia-2 Mini (7.6M, ~31 MB) — tek erkek ses, klon ve duygu yok. Apple CPU'da 2 thread ile çok hızlı."""

from _common import run


def load():
    from antalia_mini import Antalia
    return Antalia(device="cpu")  # threads="auto" → Apple Silicon'da 2 thread (üreticinin ölçtüğü en hızlı ayar)


def synth(tts, s):
    sp = tts.say(s["text"], seed=0)
    return sp.audio, sp.sample_rate


if __name__ == "__main__":
    run("antalia_mini", load, synth)
