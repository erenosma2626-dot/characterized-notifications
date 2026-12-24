# Kulaktan

Mac'e gelen bildirimleri, seçtiğin karakterin ağzından doğal Türkçe sesle AirPods'una okuyan küçük bir menü çubuğu uygulaması. Kişisel, ticari olmayan bir proje.

> **Makara:** "Kanka, Elif'in canı sıkılmış, akşam ne yapıyorsun diyor; top sende."
> **Anlatıcı:** "Uzaklarda Modapark, sepette 500 TL indirimle kahramanımıza sesleniyordu."

## Kurulum

Apple Silicon Mac, macOS 15+, Command Line Tools ve `uv` yeter; Xcode gerekmez.

```bash
./scripts/build_app.sh
```

```bash
open dist/Kulaktan.app
```

İlk derleme ses motorunu da kurar. Sihirbaz izinleri ve karakter seçimini adım adım yaptırır. Tam Disk Erişimi yalnızca `Kulaktan.app`'e verilir.
Uygulama her yeniden derlendiğinde imzası değişir; macOS izni unutursa listeden Kulaktan'ı silip yeniden eklemek gerekir.

## Nasıl çalışır

```
Bildirim DB'si → İzleyici → Filtre ─┬─ kod / banka / şifre ──────→ Şablon ──┬→ EMA Lightning → yalnızca AirPods
                                    └─ diğerleri → Seçtiğin yazıcı → Doğrulayıcı ─┘
                                                   (tutmazsa şablon)
```

Cümleleri kimin kuracağını ayarlardan seçersin:

| Yazıcı | Ücret | Mesajın nereye gider |
|---|---|---|
| Hazır kalıplar (varsayılan) | Bedava | Mac'inde kalır |
| Apple'ın yerel modeli (macOS 26+) | Bedava | Mac'inde kalır |
| Claude Haiku | API ücreti | Anthropic |

**Otomatik mod:** Kişiye, gruba ve konuya göre karakteri kendisi seçer. Kurallar senin yazdığın bir tarz dosyasından gelir (Ayarlar → Karakterler → Dosya seç). Biçimi görmek için [örnek dosyaya](evals/golden/ornek-tarz.md) bak, denemek için:

```bash
app/.build/release/cn-cli style --file evals/golden/ornek-tarz.md --chat evals/golden/ornek-sohbet.jsonl
```

| Klasör | İçerik |
|---|---|
| `app/` | Swift uygulaması, komut satırı aracı (`cn-cli`), testler |
| `evals/` | Uydurma test mesajları, ses ve cümle ölçümleri, uçtan uca test |
| `scripts/` | Kurulum, paketleme, test |
| `docs/` | Plan, kararlar; yapılanların özeti: [docs/journal/v1.md](docs/journal/v1.md) |
| `prototype/` | Ekim 2026 Python denemeleri |

## Testler

```bash
./scripts/check.sh
```

```bash
python3 evals/e2e.py app/.build/release/cn-cli
```

Haiku'yu uydurma mesajlarla denemek için repo köküne `.env` (`ANTHROPIC_API_KEY=...`) koyup:

```bash
./scripts/eval_llm.sh --every 4
```

Apple'ın modeli için anahtar gerekmez:

```bash
app/.build/release/cn-cli eval --engine apple --golden evals/golden/notifications.jsonl --every 4
```
