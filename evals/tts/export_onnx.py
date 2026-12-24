#!/usr/bin/env python3
"""EMA Lightning'i üç ONNX dosyasına çevirir ve orijinal PyTorch çıktısıyla karşılaştırır.

  text.onnx    : ids [1,L]                                  -> h [1,L,D], dur [1,L]
  sound.onnx   : h, dur, cw, wstart, fw, fp, noise          -> latents [1,T,64]
  decoder.onnx : z [1,64,T]                                 -> audio [1,T*1920]

Kullanım: python evals/tts/export_onnx.py <çıktı klasörü>
Gerekenler: torch, ema-lightning==1.1.2, onnx, onnxruntime
"""
import json
import sys
import time
from pathlib import Path

import numpy as np
import onnxruntime as ort
import torch
from ema_lightning import EMA

SENTENCES = [
    "Kanka, Elif yazmış; akşam ne yapıyorsun diyor.",
    "Ahmet kötü haber verdi, babaannesi hastaneye kaldırılmış, yarınki toplantıya gelemeyecekmiş.",
    "Tamam.",
    "Doğrulama kodun dört, sekiz, iki, dokuz, bir, beş.",
    "Yusuf, matematik grubunda yazmış: dersler saat on üçte bitiyor, sonrasında tatil başlıyor, herkese iyi tatiller diliyor.",
]


class Text(torch.nn.Module):
    def __init__(self, m):
        super().__init__()
        self.m = m

    def forward(self, ids):
        return self.m.text_stage(ids, ids != 0)


class Sound(torch.nn.Module):
    def __init__(self, m):
        super().__init__()
        self.m = m

    def forward(self, h, dur, cw, wstart, fw, fp, noise):
        return self.m.sound_stage(h, dur, cw >= 0, cw, wstart, fw, fp, fw >= 0, noise)


def main(out):
    out.mkdir(parents=True, exist_ok=True)
    torch.expm1 = lambda x: x.exp() - 1.0  # ONNX'te expm1 yok; süre tahmini için fark önemsiz
    tts = EMA(device="cpu")
    eng = tts._engine

    def prepare(sentence):
        (p,) = tts._pieces(sentence, 1.0, 0)
        eng.plan([p], 1.0)
        return p, (p.h[None], p.dur[None], p.cw[None], p.wstart[None], p.fw[None], p.fp[None], eng.noise(p)[None])

    p, sound_in = prepare(SENTENCES[0])
    z = eng.model.sound_stage(sound_in[0], sound_in[1], p.cw[None] >= 0, *sound_in[2:6], p.fw[None] >= 0, sound_in[6])
    kw = dict(opset_version=17, dynamo=False)
    with torch.no_grad():
        torch.onnx.export(Text(eng.model).eval(), (p.ids[None],), str(out / "text.onnx"), input_names=["ids"],
                          output_names=["h", "dur"],
                          dynamic_axes={"ids": {1: "L"}, "h": {1: "L"}, "dur": {1: "L"}}, **kw)
        names = ["h", "dur", "cw", "wstart", "fw", "fp", "noise"]
        axes = {n: {1: "L"} for n in names[:4]} | {n: {1: "T"} for n in names[4:6]}
        axes |= {"noise": {2: "T"}, "latents": {1: "T"}}
        torch.onnx.export(Sound(eng.model).eval(), sound_in, str(out / "sound.onnx"), input_names=names,
                          output_names=["latents"], dynamic_axes=axes, **kw)
        torch.onnx.export(eng.decoder.eval(), (z.transpose(1, 2),), str(out / "decoder.onnx"), input_names=["z"],
                          output_names=["audio"], dynamic_axes={"z": {2: "T"}, "audio": {1: "S"}}, **kw)
    (out / "vocab.json").write_text(json.dumps(
        {"vocab": eng.model.vocab, "steps": len(eng.model.times), "latentDim": eng.model.latent_dim,
         "hop": eng.hop, "sampleRate": 48000}, ensure_ascii=False))

    s = {n: ort.InferenceSession(str(out / f"{n}.onnx"), providers=["CPUExecutionProvider"])
         for n in ("text", "sound", "decoder")}
    worst = 0.0
    for sentence in SENTENCES:
        p, si = prepare(sentence)
        with torch.no_grad():
            ref_z = eng.model.sound_stage(si[0], si[1], p.cw[None] >= 0, *si[2:6], p.fw[None] >= 0, si[6])
            ref = eng.decoder(ref_z.transpose(1, 2))[0].numpy()
        t0 = time.perf_counter()
        h, dur = s["text"].run(None, {"ids": p.ids[None].numpy()})
        feeds = dict(zip(names, [h, dur] + [t.numpy() for t in si[2:]]))
        lat = s["sound"].run(None, feeds)[0]
        audio = s["decoder"].run(None, {"z": lat.transpose(0, 2, 1)})[0][0]
        dt = time.perf_counter() - t0
        err = float(np.abs(audio - ref).max())
        snr = 10 * np.log10((ref ** 2).sum() / max(((audio - ref) ** 2).sum(), 1e-20))
        worst = max(worst, err)
        print(f"{len(ref)/48000:5.2f} sn ses | {dt*1000:6.0f} ms | en büyük fark {err:.1e} | SNR {snr:.0f} dB")
    for f in sorted(out.iterdir()):
        print(f"{f.stat().st_size/1e6:7.2f} MB  {f.name}")
    if worst > 1e-2:
        sys.exit("❌ ONNX çıktısı orijinalden sapıyor")
    print("✅ ONNX çıktısı orijinalle aynı")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
