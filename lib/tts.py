"""
Ses katmanı: EMA Lightning (Adım 2b'nin kazananı) ile metni sese çevirip varsayılan çıkıştan (AirPods) çalar.
Model bir kere yüklenir, sonra her cümle ~0.2 sn'de üretilir.
"""

import os
import subprocess
import tempfile
import time


class Speaker:
    def __init__(self):
        from ema_lightning import EMA  # ağır içe aktarma; sadece ses gerektiğinde

        t0 = time.perf_counter()
        self.tts = EMA(device="cpu")
        self.load_s = time.perf_counter() - t0

    def say(self, text, speed=1.0, play=True):
        """Metni seslendir. Dönüş: (üretim süresi sn, ses süresi sn)."""
        speed = min(max(float(speed), 0.8), 1.25)  # EMA 0.25–4 kabul eder; doğal aralıkta tutuyoruz
        t0 = time.perf_counter()
        sp = self.tts.say(text, speed=speed, seed=0)
        gen_s = time.perf_counter() - t0
        if play:
            import soundfile as sf

            fd, path = tempfile.mkstemp(suffix=".wav", prefix="cn_")
            os.close(fd)
            try:
                sf.write(path, sp.audio, sp.sample_rate)
                subprocess.run(["afplay", path])  # macOS'un yerleşik çalıcısı → varsayılan çıkış
            finally:
                os.remove(path)
        return gen_s, sp.duration
