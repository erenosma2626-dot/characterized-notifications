"""
Qwen3 TTS Türkçe modelleri — ses klonlama ile çalışır, duygu etiketi yok.

Kullanım:  python qwen.py <çıktı_klasörü> tiny   → erkamk/qwen3-tts-tiny-tr (199M)
           python qwen.py <çıktı_klasörü> 06     → erkamk/qwen3-0.6b-tr   (915M)

Referans ses: erkamk/qwen3-0.6b-tr reposundaki samples/voice-01.wav örneği.
İki Qwen modeli de aynı referansı kullanır ki kıyas adil olsun.
"""

import sys

from _common import run

REPOS = {"tiny": "erkamk/qwen3-tts-tiny-tr", "06": "erkamk/qwen3-0.6b-tr"}
VARIANT = sys.argv[2] if len(sys.argv) > 2 else "tiny"
if VARIANT not in REPOS:
    sys.exit(f"Bilinmeyen varyant: {VARIANT} (tiny veya 06)")


def load():
    import torch
    from huggingface_hub import hf_hub_download
    from qwen_tts import Qwen3TTSModel

    ref = hf_hub_download("erkamk/qwen3-0.6b-tr", "samples/voice-01.wav")
    model = Qwen3TTSModel.from_pretrained(REPOS[VARIANT], device_map="cpu", dtype=torch.float32)
    voice = model.create_voice_clone_prompt(ref_audio=ref, x_vector_only_mode=True)
    return model, voice


def synth(mv, s):
    model, voice = mv
    text = s["text"]
    if VARIANT == "tiny":
        # Model kartı: eğitim metninde büyük İ ve I yoktu
        text = text.replace("İ", "i").replace("I", "ı")
    wavs, sr = model.generate_voice_clone(
        text=text, language="Auto", voice_clone_prompt=voice, non_streaming_mode=True,
        max_new_tokens=25 + 2 * len(text),
        temperature=0.7, subtalker_temperature=0.6, repetition_penalty=1.0,
    )
    return wavs[0], sr


if __name__ == "__main__":
    run(f"qwen_{VARIANT}", load, synth)
