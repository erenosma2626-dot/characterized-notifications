#!/usr/bin/env python3
"""Uçtan uca test: sahte bildirim veritabanına canlı kayıt ekler, cn-cli'nin okuyup ses ürettiğini doğrular.

Gerçek veritabanına dokunmaz. Kullanım: python3 evals/e2e.py app/.build/release/cn-cli
"""
import json
import plistlib
import sqlite3
import subprocess
import sys
import tempfile
import time
from pathlib import Path

cli = Path(sys.argv[1]).resolve()
app_dir = Path(__file__).resolve().parents[1] / "app"
tmp = Path(tempfile.mkdtemp(prefix="cn_e2e_"))
con = sqlite3.connect(tmp / "db", isolation_level=None)
con.executescript("""PRAGMA journal_mode=WAL; PRAGMA wal_autocheckpoint=0;
CREATE TABLE app(app_id INTEGER PRIMARY KEY, identifier TEXT);
CREATE TABLE record(rec_id INTEGER PRIMARY KEY, app_id INTEGER, data BLOB, delivered_date REAL);
INSERT INTO app VALUES(1,'net.whatsapp.WhatsApp'),(2,'com.spotify.client');""")
sent = {}


def add(rec, title, body, app=1):
    t = time.time() - 978307200
    con.execute("INSERT INTO record VALUES(?,?,?,?)", (rec, app, plistlib.dumps({"date": t, "req": {"titl": title, "body": body}}, fmt=plistlib.FMT_BINARY), t))
    sent[rec] = time.time()


add(1, "Eski", "geçmişten kalan mesaj")
p = subprocess.Popen([cli, "watch", "--db", tmp / "db", "--out", tmp / "out", "--seconds", "14", "--show-text"], cwd=app_dir, stdout=subprocess.PIPE, text=True)
time.sleep(3)
add(2, "Elif", "Akşam ne yapıyorsun?"); time.sleep(2)
add(3, "Ahmet", "Babaannem hastaneye kaldırıldı"); time.sleep(2)
add(4, "ORNEK", "Doğrulama kodunuz: 482915"); time.sleep(2)
add(5, "Spotify", "Yeni şarkı", app=2); time.sleep(1)
add(6, "MODAPARK", "Sepette 500 TL indirim! https://mdp.link/x")
out = p.communicate()[0]
rec = {}
lines = out.splitlines()
for i, x in enumerate(lines):
    if x.startswith("{"):
        r = json.loads(x)
        rec[r["recId"]] = r | {"text": lines[i + 1].strip()}
checks = {
    "geçmiş okunmadı": 1 not in rec,
    "mesaj okundu": "Elif" in rec.get(2, {}).get("text", ""),
    "ciddi ton": rec.get(3, {}).get("tone") == "ciddi",
    "kod rakam rakam ve yerel": "dört, sekiz, iki" in rec.get(4, {}).get("text", "") and rec[4]["source"] == "template",
    "izinsiz uygulama atlandı": "5 appNotAllowed" in out,
    "reklam atlandı": "6 ad" in out,
    "ses dosyaları": len(list((tmp / "out").glob("*.wav"))) == 3,
}
waits = [int(f.stem) / 1000 - s for f, s in zip(sorted((tmp / "out").glob("*.wav")), [sent[2], sent[3], sent[4]])]
for k, v in checks.items():
    print("✅" if v else "❌", k)
print("mesajdan sese (LLM'siz):", ", ".join(f"{w*1000:.0f} ms" for w in waits))
sys.exit(0 if all(checks.values()) else 1)
