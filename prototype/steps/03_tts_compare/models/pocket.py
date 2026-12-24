"""Pocket TTS Turkish (~110M) — 6 hazır ses + 5 duygu etiketi."""

from _common import run

VOICE = "female_2"  # sıcak, net; kör testte tek ses kullanılır ki ses rengi değil model kıyaslansın


def load():
    from pocket_tts_turkish import TurkishTTS
    return TurkishTTS.from_pretrained(device="cpu")


def synth(tts, s):
    return tts.generate(s["text"], voice=VOICE, emotion=s["duygu"], seed=42), tts.sample_rate


if __name__ == "__main__":
    run("pocket", load, synth)
