#!/usr/bin/env python3
"""
Adım 3a — TTS modellerini aynı cümlelerle üretip ölç.

Ne yapar:
  1. Her model için AYRI bir sanal ortam kurar (.venvs/<isim>), çünkü modeller
     birbirleriyle çakışan PyTorch/transformers sürümleri istiyor.
  2. Her modeli ayrı bir süreçte çalıştırır → RAM ölçümü birbirine karışmaz.
  3. Sesleri outputs/03/<model>/ altına, ölçümleri metrics.json'a yazar.
  4. Bir model hata verirse onu atlar, diğerlerine devam eder.

Çalıştırma (repo kökünden; Adım 2'nin .venv'i AKTİF OLMASIN, scriptler kendi ortamlarını kurar):
    python3 steps/03_tts_compare/run_compare.py                  # hepsi
    python3 steps/03_tts_compare/run_compare.py pocket qwen_tiny # sadece seçilenler

Sonra kör dinleme testi:
    python3 steps/03_tts_compare/blind_test.py
"""

import hashlib
import os
import subprocess
import sys
import time

REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
HERE = os.path.join(REPO, "steps", "03_tts_compare")
VENVS = os.path.join(REPO, ".venvs")
SRC = os.path.join(REPO, ".tts_src")
OUT = os.path.join(REPO, "outputs", "03")

# isim: (sanal ortam adı, kurulacak paketler, çalıştırılacak dosya, ek argümanlar)
MODELS = {
    "pocket": ("pocket", ["pocket-tts-turkish==0.1.0", "soundfile"], "pocket.py", []),
    "qwen_tiny": ("qwen", ["qwen-tts==0.1.1", "soundfile", "huggingface_hub"], "qwen.py", ["tiny"]),
    "freya": ("freya", ["-r", os.path.join(SRC, "FreyaTTS", "requirements.txt")], "freya.py", []),
    "antalia_mini": ("antalia", ["antalia-mini==1.0.1", "huggingface_hub"], "antalia_mini.py", []),
    "ema": ("ema", ["ema-lightning==1.1.2", "soundfile"], "ema.py", []),
    "ahenk_cep": ("ahenk",["torch", "ema-lightning==1.1.2",
                            "git+https://github.com/ozguradmin/ahenk-turkish-tts",
                            "soundfile", "huggingface_hub"], "ahenk_cep.py", []),
    # Referans: en doğal olması beklenen ama yavaş model. En sona koyduk.
    "qwen_06": ("qwen", ["qwen-tts==0.1.1", "soundfile", "huggingface_hub"], "qwen.py", ["06"]),
}


# ema-lightning paketi Python 3.11+ istiyor (Ahenk Cep de onu kullanıyor)
NEEDS_PY311 = {"ema", "ahenk_cep"}


def sh(cmd, log):
    """Komutu çalıştır, çıktıyı hem ekrana hem log dosyasına yaz."""
    with open(log, "a") as f:
        f.write(f"\n$ {' '.join(cmd)}\n")
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        for line in p.stdout:
            f.write(line)
            # pip'in uzun kurulum çıktısını ekranda kısalt; modelin kendi satırlarını göster
            if line.startswith("[") or "error" in line.lower():
                print("   " + line.rstrip())
        return p.wait()


def ensure_venv(name, packages, log):
    py = os.path.join(VENVS, name, "bin", "python")
    # Paket listesi değişirse yeniden kurulsun diye listenin özetini işaret dosyasına koyuyoruz
    digest = hashlib.sha1(" ".join(packages).encode()).hexdigest()[:10]
    marker = os.path.join(VENVS, name, f".installed_{digest}")
    if not os.path.exists(py):
        print(f"   sanal ortam oluşturuluyor: .venvs/{name}")
        if sh([sys.executable, "-m", "venv", os.path.join(VENVS, name)], log):
            return None
    if not os.path.exists(marker):
        print("   paketler kuruluyor (ilk seferde birkaç dakika sürebilir)...")
        sh([py, "-m", "pip", "install", "-q", "--upgrade", "pip"], log)
        if sh([py, "-m", "pip", "install", "-q", *packages], log):
            return None
        open(marker, "w").close()
    return py


def ensure_freya_src(log):
    path = os.path.join(SRC, "FreyaTTS")
    if not os.path.exists(path):
        os.makedirs(SRC, exist_ok=True)
        print("   FreyaTTS kaynak kodu indiriliyor (.tts_src/FreyaTTS)...")
        return sh(["git", "clone", "-q", "--depth", "1",
                   "https://github.com/freyavoiceai/FreyaTTS", path], log) == 0
    return True


def main():
    chosen = sys.argv[1:] or list(MODELS)
    unknown = [m for m in chosen if m not in MODELS]
    if unknown:
        sys.exit(f"Bilinmeyen model(ler): {unknown}. Seçenekler: {list(MODELS)}")

    os.makedirs(OUT, exist_ok=True)
    summary = []
    for name in chosen:
        venv, packages, script, extra = MODELS[name]
        out_dir = os.path.join(OUT, name)
        os.makedirs(out_dir, exist_ok=True)
        log = os.path.join(out_dir, "log.txt")
        open(log, "w").close()
        print(f"\n=== {name} ===")
        t0 = time.perf_counter()

        if name in NEEDS_PY311 and sys.version_info < (3, 11):
            summary.append((name, f"❌ Python 3.11+ gerekiyor (sende {sys.version.split()[0]})"))
            continue
        if name == "freya" and not ensure_freya_src(log):
            summary.append((name, "❌ kaynak indirilemedi"))
            continue
        py = ensure_venv(venv, packages, log)
        if not py:
            summary.append((name, f"❌ kurulum başarısız → {os.path.relpath(log, REPO)}"))
            continue

        code = sh([py, os.path.join(HERE, "models", script), out_dir, *extra], log)
        took = time.perf_counter() - t0
        if code == 0:
            summary.append((name, f"✅ {took:.0f} sn"))
        else:
            # Hata olunca log'un son satırlarını doğrudan ekrana bas
            print(f"   ❌ çıkış kodu {code}. Log'un sonu:")
            with open(log) as f:
                for line in f.readlines()[-12:]:
                    print("   | " + line.rstrip())
            summary.append((name, f"❌ çalıştırma hatası (kod {code}) → {os.path.relpath(log, REPO)}"))

    print("\n=== Özet ===")
    for name, status in summary:
        print(f"{name:<10} {status}")
    print("\nSıradaki: python3 steps/03_tts_compare/blind_test.py")


if __name__ == "__main__":
    main()
