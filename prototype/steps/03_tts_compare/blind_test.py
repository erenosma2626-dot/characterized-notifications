#!/usr/bin/env python3
"""
Adım 3b — Kör dinleme testi + ölçüm özeti.

Ne yapar:
  1. run_compare.py'nin ürettiği sesleri bulur.
  2. Her cümle için modelleri KARIŞTIRIP A, B, C... harfleriyle çalar.
     Hangi sesin hangi modelden geldiğini bilmeden 1–5 arası doğallık puanı verirsin.
  3. Bütün cümleler bitince perdeyi kaldırır: puanları ve ölçümleri tek tabloda gösterir.
  4. Sonucu outputs/03/results.json'a kaydeder.

Sesler üretilirken hepsi aynı ses yüksekliğine çekildi; yüksek olan "daha iyi" duyulmasın diye.
Sadece Python'un kendi kütüphanelerini kullanır; hangi ortamda çalıştırdığın fark etmez.

Çalıştırma (repo kökünden):  python3 steps/03_tts_compare/blind_test.py
"""

import glob
import json
import os
import random
import subprocess
import sys

REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(REPO, "outputs", "03")
PLAYER = os.environ.get("PLAYER", "afplay")  # macOS'un yerleşik çalıcısı

# Kaba pil tahmini varsayımları (ölçüm değil):
WATT_PER_CPU_SECOND = 4.0   # M4'te yük altındaki bir çekirdeğin yaklaşık gücü
BATTERY_WH = 53.8           # MacBook Air M4 13" batarya kapasitesi
NOTIFS_PER_DAY = 100        # filtreden sonra günde okunan bildirim
SENTENCE_S = 5.0            # tipik bildirim cümlesinin ses süresi

SENTENCE_TEXTS = {
    1: "Kanka, senin kızın sana yürüme saati gelmiş...",
    2: "Patron, sana kötü bir haberim var...",
    3: "Matematik 2. sınıf grubundan yeni mesaj var...",
    4: "Bak sen! Hepsiburada yine 3.000 TL indirim...",
}


def load_models():
    models = {}
    for mpath in sorted(glob.glob(os.path.join(OUT, "*", "metrics.json"))):
        with open(mpath) as f:
            m = json.load(f)
        folder = os.path.dirname(mpath)
        wavs = {r["id"]: os.path.join(folder, f"{r['id']}.wav") for r in m["sentences"]}
        if all(os.path.exists(p) for p in wavs.values()):
            models[m["model"]] = {"metrics": m, "wavs": wavs}
    return models


def play(path):
    subprocess.run([PLAYER, path])


def ask_score(letter, path):
    while True:
        ans = input(f"   {letter} puanı (1–5, tekrar dinlemek için r): ").strip().lower()
        if ans == "r":
            play(path)
            continue
        if ans in {"1", "2", "3", "4", "5"}:
            return int(ans)
        print("   1 ile 5 arası bir sayı ya da r gir.")


def main():
    models = load_models()
    if len(models) < 2:
        sys.exit("En az 2 modelin çıktısı lazım. Önce: python3 steps/03_tts_compare/run_compare.py")

    names = list(models)
    ids = sorted(next(iter(models.values()))["wavs"])
    print(f"{len(names)} model, {len(ids)} cümle. Puan: 1 = robotik, 5 = insan gibi.\n")

    scores = {n: [] for n in names}
    rounds = []
    for sid in ids:
        order = names[:]
        random.shuffle(order)
        letters = {chr(65 + i): n for i, n in enumerate(order)}
        print(f"── Cümle {sid}: \"{SENTENCE_TEXTS.get(sid, '')}\"")
        for letter, n in letters.items():
            print(f"   ▶ {letter}")
            play(models[n]["wavs"][sid])
        for letter, n in letters.items():
            sc = ask_score(letter, models[n]["wavs"][sid])
            scores[n].append(sc)
        rounds.append({"sentence": sid, "letters": letters})
        print()

    # ---- Perde kalkıyor ----
    rows = []
    for n in names:
        m = models[n]["metrics"]
        s = m["sentences"]
        audio = sum(r["audio_s"] for r in s)
        gen = sum(r["gen_s"] for r in s)
        cpu = sum(r["cpu_s"] for r in s)
        cpu_per_sentence = cpu / audio * SENTENCE_S
        daily_j = cpu_per_sentence * WATT_PER_CPU_SECOND * NOTIFS_PER_DAY
        rows.append({
            "model": n,
            "dogallik": sum(scores[n]) / len(scores[n]),
            "rtf": gen / audio,
            "gen_5s": gen / audio * SENTENCE_S,
            "cpu_5s": cpu_per_sentence,
            "ram_mb": m["peak_ram_mb"],
            "load_s": m["load_s"],
            "battery_pct": daily_j / 3600 / BATTERY_WH * 100,
        })
    rows.sort(key=lambda r: -r["dogallik"])

    print("=== Sonuç (doğallığa göre sıralı) ===\n")
    print("| Model | Doğallık (1–5) | RTF | 5 sn cümle üretimi | CPU-sn / cümle | RAM tepe | Yükleme | Pil / gün* |")
    print("|---|---|---|---|---|---|---|---|")
    for r in rows:
        print(f"| {r['model']} | {r['dogallik']:.2f} | {r['rtf']:.2f} | {r['gen_5s']:.1f} sn | "
              f"{r['cpu_5s']:.1f} | {r['ram_mb']:.0f} MB | {r['load_s']:.0f} sn | %{r['battery_pct']:.2f} |")
    print(f"\n*Kaba tahmin: CPU-saniye × {WATT_PER_CPU_SECOND:.0f} W, günde {NOTIFS_PER_DAY} bildirim, "
          f"{BATTERY_WH} Wh batarya. Ölçüm değil.")
    print("RTF < 1 → ses, okunma süresinden hızlı üretiliyor.")

    with open(os.path.join(OUT, "results.json"), "w") as f:
        json.dump({"rows": rows, "scores": scores, "rounds": rounds}, f, indent=2, ensure_ascii=False)
    print(f"\nKaydedildi: {os.path.relpath(os.path.join(OUT, 'results.json'), REPO)}")
    print("Tabloyu Claude'a yapıştırabilirsin.")


if __name__ == "__main__":
    main()
