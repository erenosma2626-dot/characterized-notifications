#!/usr/bin/env python3
"""
Adım 3 — Tek karakter: bildirim → Claude Haiku → karakterin cümlesi → EMA → AirPods.

Ne yapar:
  1. Bildirimleri alır: varsayılan olarak içerideki ÖRNEK bildirimler (gerçek mesajın dışarı gitmez),
     --real N ile veritabanındaki son N gerçek bildirim.
  2. Her bildirimi "makara" karakterinin ağzından tek cümleye çevirtir (Claude Haiku 5.5).
     Çıktı serbest metin değil, şemalı JSON: {"cumle", "ton"}.
  3. Cümleyi EMA Lightning ile seslendirir; tona göre konuşma hızı değişir.
  4. Her adımın süresini ve API maliyetini ölçer, sonunda özet tablo basar.

Kurulum (bir kerelik, repo kökünden):
    source .venv/bin/activate
    pip install -r requirements.txt
    repo köküne .env dosyası:  ANTHROPIC_API_KEY=sk-ant-...

Çalıştırma:
    python steps/04_llm_character.py              # örnek bildirimler, sesli
    python steps/04_llm_character.py --no-voice   # sadece metin (daha hızlı deneme)
    python steps/04_llm_character.py --real 5     # son 5 GERÇEK bildirim (içerikleri Anthropic'e gider)
"""

import argparse
import json
import os
import sys
import time

REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path.insert(0, REPO)

MODEL = "claude-haiku-5-5"
PRICE_IN, PRICE_OUT = 0.10 / 1e6, 0.50 / 1e6  # $/token (≤100K token'lık istekler)

# ---------------------------------------------------------------- karakter
CHARACTER = """Sen "Makara"sın: kullanıcının kulağına bildirimlerini okuyan, esprili, samimi bir kankasın.
Kullanıcıya "kanka" ya da "abi" diye hitap edersin, gündelik İstanbul Türkçesiyle konuşursun.

Görevin: Sana verilen TEK bir bildirimi, kulağa okunacak TEK bir cümleye (en fazla 2 kısa cümle) çevirmek.

Kurallar:
- En fazla 25 kelime. Sesli okunacak; emoji, link, parantez, madde işareti kullanma.
- Gönderenin adını ve mesajın özünü MUTLAKA söyle. Sayıları, saatleri, tutarları, kodları AYNEN koru.
- Uydurma yok: mesajda olmayan bilgi ekleme.
- Romantik/flörtöz mesajlarda takılabilirsin ("senin kız sana yürüme saati gelmiş" tarzı).
- Kötü haber, hastalık, vefat, acil durum, para kaybı gibi ciddi içerikte ŞAKA YAPMA: sakin ve ciddi söyle, ton="ciddi".
- Reklam/kampanya bildirimlerini kısaca geçiştir, hafifçe dalga geçebilirsin.
- Doğrulama kodu (OTP) varsa kodu rakam rakam söyle, espri yapma.
- Fotoğraf/çıkartma gibi medya mesajlarında "X bir fotoğraf attı" gibi kısa söyle.

ton alanı: "neseli" (takılma/espri), "notr" (düz bilgi), "ciddi" (kötü/acil haber)."""

SCHEMA = {
    "type": "object",
    "properties": {
        "cumle": {"type": "string"},
        "ton": {"type": "string", "enum": ["neseli", "notr", "ciddi"]},
    },
    "required": ["cumle", "ton"],
    "additionalProperties": False,
}

SPEED = {"neseli": 1.08, "notr": 1.0, "ciddi": 0.92}  # tona göre konuşma hızı

# ---------------------------------------------------------------- örnek bildirimler
# Gerçek mesajlarını API'ye göndermeden deneyebilmek için. Senaryolar fikir aşamasındaki örneklerden.
SAMPLES = [
    {"app": "WhatsApp", "sender": "Elif", "group": None, "body": "Akşam ne yapıyorsun? 😊 Canım sıkıldı biraz"},
    {"app": "WhatsApp", "sender": "Ahmet", "group": None,
     "body": "Abi kötü haber, babaannem hastaneye kaldırıldı, yarınki toplantıya gelemeyeceğim"},
    {"app": "WhatsApp", "sender": "Yusufhan Yağızberk", "group": "Matematik 3. Sınıf",
     "body": "Arkadaşlar resmi olarak saat 13.00 sonrasında tatil başlıyor. 13.00 öncesinde dersler var."},
    {"app": "Mesajlar", "sender": "HEPSIBURADA", "group": None,
     "body": "Visa kartına 3.000 TL'ye varan efsane indirim için hemen Premium'a geç! https://hb.link/x"},
    {"app": "WhatsApp", "sender": "Bade", "group": "Matematik 2. Sınıf", "body": "📷 Sent a photo"},
    {"app": "Mesajlar", "sender": "Garanti BBVA", "group": None,
     "body": "Internet bankaciligi giris sifreniz: 482915. Kimseyle paylasmayiniz."},
]


def load_api_key():
    if os.environ.get("ANTHROPIC_API_KEY"):
        return
    env = os.path.join(REPO, ".env")
    if not os.path.exists(env):
        sys.exit(f"❌ .env dosyası bulunamadı: {env}")
    # utf-8-sig: bazı editörlerin dosya başına koyduğu görünmez BOM karakterini yutar
    with open(env, encoding="utf-8-sig") as f:
        lines = f.read().splitlines()
    for line in lines:
        line = line.strip()
        if line.startswith("export "):
            line = line[len("export "):].strip()
        if "=" not in line:
            continue
        key, value = (p.strip() for p in line.split("=", 1))  # "KEY = değer" de olur
        if key == "ANTHROPIC_API_KEY" and value:
            os.environ["ANTHROPIC_API_KEY"] = value.strip('"').strip("'")
            return
    # Anahtarı ekrana basmadan neyin yanlış olduğunu göster
    print(f"❌ .env bulundu ({os.path.getsize(env)} bayt, {len(lines)} satır) ama içinde ANTHROPIC_API_KEY yok.")
    for i, line in enumerate(lines, 1):
        print(f"   satır {i}: {line.split('=', 1)[0][:40]!r}{' = <gizli>' if '=' in line else ''}")
    sys.exit("   Beklenen satır:  ANTHROPIC_API_KEY=sk-ant-...")


def describe(n):
    """Bildirimi LLM'e verilecek düz metne çevir."""
    who = n["sender"] or "bilinmeyen"
    where = f' ("{n["group"]}" grubunda)' if n.get("group") else ""
    return f"Uygulama: {n['app']}\nGönderen: {who}{where}\nMesaj: {n['body']}"


def characterize(client, n):
    t0 = time.perf_counter()
    r = client.messages.create(
        model=MODEL,
        max_tokens=200,
        system=CHARACTER,
        thinking={"type": "disabled"},  # düşünme kapalı: gecikme ve maliyet düşer
        output_config={"effort": "low", "format": {"type": "json_schema", "schema": SCHEMA}},
        messages=[{"role": "user", "content": describe(n)}],
    )
    llm_s = time.perf_counter() - t0
    text = next(b.text for b in r.content if b.type == "text")
    out = json.loads(text)
    cost = r.usage.input_tokens * PRICE_IN + r.usage.output_tokens * PRICE_OUT
    return out, llm_s, r.usage.input_tokens, r.usage.output_tokens, cost


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--real", type=int, default=0, help="son N gerçek bildirimi kullan")
    ap.add_argument("--no-voice", action="store_true", help="seslendirme yapma")
    args = ap.parse_args()

    load_api_key()
    import anthropic

    client = anthropic.Anthropic()

    if args.real:
        from lib.notifications import read_recent

        print(f"⚠️  Son {args.real} GERÇEK bildirim Anthropic API'sine gönderilecek.\n")
        notifs = read_recent(args.real)
    else:
        notifs = SAMPLES

    speaker = None
    if not args.no_voice:
        from lib.tts import Speaker

        print("EMA yükleniyor...")
        speaker = Speaker()
        print(f"EMA hazır: {speaker.load_s:.1f} sn\n")

    rows, total_cost = [], 0.0
    for i, n in enumerate(notifs, 1):
        print(f"[{i}] {n['app']} | {n['sender']}{' — ' + n['group'] if n.get('group') else ''}")
        print(f"    bildirim : {n['body'][:90]}")
        try:
            out, llm_s, tin, tout, cost = characterize(client, n)
        except Exception as e:
            print(f"    ❌ LLM hatası: {e}\n")
            continue
        total_cost += cost
        print(f"    makara   : {out['cumle']}   [{out['ton']}]")
        gen_s = 0.0
        if speaker:
            gen_s, _ = speaker.say(out["cumle"], speed=SPEED.get(out["ton"], 1.0))
        print(f"    süre     : LLM {llm_s:.2f} sn + TTS {gen_s:.2f} sn = {llm_s + gen_s:.2f} sn | "
              f"{tin}+{tout} token | ${cost:.6f}\n")
        rows.append((llm_s, gen_s, cost))

    if rows:
        k = len(rows)
        avg_llm = sum(r[0] for r in rows) / k
        avg_tts = sum(r[1] for r in rows) / k
        per = total_cost / k
        print("=== Özet ===")
        print("| Ölçüm | Değer |\n|---|---|")
        print(f"| Bildirim sayısı | {k} |")
        print(f"| Ortalama LLM süresi | {avg_llm:.2f} sn |")
        print(f"| Ortalama TTS üretimi | {avg_tts:.2f} sn |")
        print(f"| Ortalama toplam gecikme (okuma hariç) | {avg_llm + avg_tts:.2f} sn |")
        print(f"| Bildirim başına maliyet | ${per:.6f} |")
        print(f"| Bu çalıştırmanın maliyeti | ${total_cost:.5f} |")
        if per > 0:
            print(f"| 2$ bütçe ile yaklaşık | {2 / per:,.0f} bildirim |")


if __name__ == "__main__":
    main()
