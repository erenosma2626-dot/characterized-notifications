# 05 — Model taraması ve seçimi

Ekim 2026'da seçilenler (EMA Lightning, Claude Haiku 5.5) **varsayılan aday**dır, kesin değildir. Türkçe TTS alanı ayda bir yeni model çıkacak kadar hızlı hareket ediyor. M1'de bu protokol baştan sona uygulanır ve kararlar [ADR-0001](adr/0001-tts.md), [ADR-0002](adr/0002-llm.md)'ye yazılır.

Bu bir **veri bilimi deneyi** gibi yürütülür: önceden tanımlı metrikler, sabit test kümesi, tekrarlanabilir scriptler, sonuç tabloları. Karar, ölçüm bittikten sonra önceden yazılmış karar kuralına göre verilir.

---

## A. TTS taraması

### A1. Aday toplama (araştırma, bulut VM'de yapılabilir)

Kaynaklar, hepsi taranır:

| Kaynak | Nasıl |
|---|---|
| Hugging Face | `pipeline_tag=text-to-speech` + `language=tr`, son güncellemeye göre sırala; ayrıca "Turkish TTS" araması. Son 12 ayda güncellenenler |
| Hugging Face Spaces / leaderboard'lar | Türkçe TTS kıyas sayfaları (ör. Freya-TR-Eval, Ahenk kıyas tablosu) |
| GitHub | "turkish tts", "türkçe ses sentezi" araması, yıldız + son commit |
| Web | "Turkish text-to-speech open source 2026/2027", Türkçe TTS anket sayfaları |
| Çok dilli modeller | Türkçe destekleyen çok dilli açık modeller (her yeni büyük sürüm: Kokoro benzeri küçük modeller, Qwen-TTS ailesi, Kyutai/Pocket, F5/Chatterbox türevleri, Piper, Coqui/XTTS türevleri) |
| **Apple yerleşik** | `AVSpeechSynthesizer` Türkçe sesleri (Yelda vb., "Gelişmiş/Premium" sürümler dahil). **Boyutu sıfır, taban çizgisi olarak zorunlu aday** |
| Önceki tur | EMA Lightning, Antalia-2 Mini, Ahenk Cep, Pocket TTS TR (bkz. tablo A6) |

Çıktı: `evals/tts/candidates.md`. Her aday için: ad, link, sürüm/tarih, parametre, disk boyutu, lisans, ses sayısı, klon/duygu desteği, çalışma zamanı (PyTorch/ONNX/Core ML/MLX), yayınlanmış metrikler.

### A2. Sert filtreler (geçemeyen elenir)

| Filtre | Eşik |
|---|---|
| Lisans | Kişisel kullanıma izin veren açık lisans (Apache/MIT/CC-BY; CC-BY-NC kişisel kullanımda kabul) |
| Türkçe | Türkçe için eğitilmiş/ince ayarlanmış veya resmi Türkçe desteği |
| Boyut | Ağırlıklar ≤ 500 MB |
| Donanım | M4 CPU/GPU/ANE'de GPU'suz çalışabilir (CUDA zorunlu değil) |
| Hız (yayınlanmış veya hızlı deneme) | RTF ≤ 0.3 (5 sn'lik cümle ≤ 1.5 sn) |
| Erişim | Ağırlıklar indirilebilir; API'ye bağlı değil |

Kısa listeye en fazla **8** model girer (Apple taban çizgisi ve EMA Lightning her zaman dahil).

### A3. Otomatik ölçüm (Mac'te, `evals/tts/`)

Ekim prototipindeki `steps/03_tts_compare/` düzeneği temel alınır: her model **ayrı sanal ortamda** ve **ayrı süreçte** çalışır, adaptör `load()` + `synth()` tanımlar.

**Test cümleleri:** `evals/golden/tts_sentences.jsonl`, ≥ 40 cümle, şu kategorilerden:

| Kategori | Örnek | Neden |
|---|---|---|
| Karakter cümleleri | "Kanka, senin kız sana yürüme saati gelmiş…" | Gerçek kullanım |
| Sayılar, saatler, tarihler | "Saat 13.00'te", "24 Aralık", "3.000 TL", "%15" | Normalizasyon hataları |
| Kodlar | "Kodun: 4 8 2 9 1 5" | Rakam rakam okuma |
| Türkçe zor sesler | ı/i, ğ, ş, ç, ö, ü, "İstanbul", "ılık" | Fonetik |
| Yabancı kelimeler | "WhatsApp", "Zoom", "deadline", "PDF" | Gerçek bildirimler bunlarla dolu |
| Kısaltmalar | "YTÜ", "Dr.", "vb." | Normalizasyon |
| Uzun cümle | 25 kelime | Prozodi, nefes |
| Duygu | ciddi haber, neşeli takılma | Ton |

**Metrikler:**

| Metrik | Nasıl | Not |
|---|---|---|
| CER / WER | Üretilen ses → Türkçe ASR (Whisper large-v3-turbo veya güncel en iyi açık Türkçe ASR, MLX/whisper.cpp) → normalize metinle karşılaştır | Anlaşılırlık |
| UTMOS | UTMOSv2 (veya güncel otomatik MOS tahmincisi) | Doğallık ön elemesi; Türkçe için güvenilirliği sınırlı, tek başına karar vermez |
| RTF, ilk ses gecikmesi | `time.perf_counter`, ısınmadan sonra, 3 tekrar medyanı | NFR-2 |
| RAM tepe | Ayrı süreçte `ru_maxrss` | NFR-4 |
| CPU-saniye / cümle | `time.process_time` | Pil tahmini |
| Enerji (opsiyonel, doğru ölçüm) | `powermetrics --samplers cpu_power,gpu_power,ane_power` (sudo) | NFR-6 |
| Disk boyutu | Ağırlık + çalışma zamanı | NFR-3 |
| Soğuk başlangıç | Model yükleme süresi | Uygulama açılışı |
| Ses sayısı / duygu | Belgelerden + deneme | Karakter sistemi |

Ölçüm sonucu: `evals/results/tts_<tarih>.csv` + özet tablo.

### A4. İnsan dinleme testi (tek insanlı adım — Eren)

Otomatik metrikler Türkçe doğallığı iyi ölçmez: Ekim 2026'da Freya'nın yayınlanmış metrikleri güçlüydü ama Eren'in kör testinde 1.0/5 aldı. Bu yüzden son karar insan kulağıyla verilir.

- Otomatik ölçümde öne çıkan **en fazla 4 model** + EMA Lightning (taban çizgisi).
- `evals/tts/blind_test.py` (Ekim'deki düzenek): ses yüksekliği eşitlenir, sıra karıştırılır, harflerle (A/B/C…) çalınır, 1–5 puan.
- 8 cümle × ≤ 5 model ≈ **10 dakika**. Ajan, Eren'den tek seferde ve hazır komutla ister.

### A5. Karar kuralı (ölçümden önce sabittir)

1. Sert eşikler: CER ≤ %3, RTF ≤ 0.3, RAM tepe ≤ 800 MB, boyut ≤ 500 MB. Geçemeyen elenir.
2. Kalanlar arasında **Eren puanı** birincil. 0.25 puandan küçük fark eşitlik sayılır.
3. Eşitlikte sırasıyla: ses sayısı (karakterler için ≥ 2 ses avantaj), boyut, RTF.
4. Seçilen model EMA Lightning'den 0.25+ puan iyi değilse ve entegrasyonu daha zorsa, **EMA Lightning kalır**.
5. Entegrasyon fizibilitesi (Core ML/ONNX'e dönüştürülebilir mi, bkz. [ADR-0005](adr/0005-tts-runtime.md)) kısa listedeki ilk 2 için M1'de en fazla 1 günlük denemeyle (spike) test edilir.

### A6. Önceki tur sonuçları (Ekim 2026, M4, CPU, Eren'in kör testi)

| Model | Doğallık (1–5) | 5 sn cümle üretimi | CPU-sn / cümle | RAM tepe | Not |
|---|---|---|---|---|---|
| **EMA Lightning** (8.6M, Apache-2.0) | **4.25** | 0.2 sn | 0.4 | 1260 MB* | Kazanan; tek ses, duygu yok |
| Antalia-2 Mini (7.6M, Apache-2.0) | 3.25 | 0.2 sn | 0.2 | 437 MB* | Tek erkek ses; ikinci ses adayı |
| Ahenk Cep (8.6M) | 2.75 | 0.2 sn | 0.4 | 386 MB* | Duygu stilleri doğallığı düşürdü |
| Pocket TTS TR (~110M) | 2.75 | 0.6 sn | 1.0 | 1139 MB* | 6 ses + duygu, ama doğal değil |
| Qwen3 TTS Tiny TR (199M) | 1.50 | 3.6 sn | 4.5 | 3742 MB | Yavaş, ağır |
| FreyaTTS-small (183M) | 1.00 | 2.4 sn | 3.8 | 2744 MB | Yayınlanmış metrikleri iyiydi, kulakta en kötü |

\*RAM'in büyük kısmı PyTorch'un kendisi; Core ML/ONNX'te çok daha düşük olması beklenir.

Bu turda eksik kalanlar: Apple sistem sesi taban çizgisi yoktu; örneklem küçüktü (model başına 8 puan); otomatik CER ölçülmedi.

---

## B. LLM taraması

### B1. Adaylar

| Aday | Rol |
|---|---|
| **Claude Haiku 5.5** (`claude-haiku-5-5`) | Varsayılan. $0.10 / $0.50 per 1M token (Aralık 2026). Düşünme kapalı + `effort: low` + JSON şeması |
| Güncel Anthropic model listesi | M1'de `platform.claude.com/docs/en/models/overview` kontrol edilir; Haiku'nun daha yeni bir sürümü varsa o da aday |
| Yerel küçük model (opsiyonel, US-12) | MLX ile çalışan güncel 1–4B Türkçe yetenekli açık model (ör. Qwen/Gemma/Llama ailesinin en yeni küçük sürümü). Çevrimdışı yedek ve gizlilik için |
| Claude Sonnet 5.5 | **Sadece hakem** (judge) ve kalite tavanı referansı; küçük örneklem |

### B2. Golden set

`evals/golden/notifications.jsonl`, **sentetik**, ≥ 80 kayıt. Her kayıt:

```json
{"id": "n017", "app": "WhatsApp", "sender": "Ahmet", "group": null,
 "body": "Abi kötü haber, babaannem hastaneye kaldırıldı, yarınki toplantıya gelemeyeceğim",
 "labels": {"category": "serious", "serious": true, "sensitive": "none",
            "must_contain": ["Ahmet", "hastane", "toplantı"], "must_not_contain": ["haha"]}}
```

Dağılım (minimum): romantik/flört 10, arkadaş sohbeti 10, ciddi/kötü haber 10, iş/okul 10, grup mesajı 10, reklam 8, medya (foto/ses/çıkartma) 6, sayı/saat/tutar yoğun 8, OTP/banka 8 (bunlar LLM'e gitmemeli), art arda mesaj serisi 4, emoji/link yoğun 4, İngilizce karışık 4.

### B3. Metrikler (Eval-C)

[04-characters.md](04-characters.md) "Kalite ölçümü" tablosu + şunlar:

| Metrik | Eşik |
|---|---|
| Gecikme p50 / p95 (Mac'ten, gerçek ağ) | ≤ 1.2 sn / ≤ 2.5 sn |
| Şema uyumu | %100 (yeniden denemeyle) |
| Maliyet / bildirim | ≤ $0.0002 |
| Hassas içerik sızıntısı (OTP/banka API'ye gitti mi) | **0** (bu, LLM'den önce yerel kural motorunun testidir) |

### B4. Hakem (LLM-as-judge) protokolü

- Hakem: Sonnet 5.5, `temperature` gönderilmez, rubrik promptu `evals/llm/judge_prompt.md`.
- Her cümle için hakem şunları verir: `karaktere_uygunluk` (1–5), `komiklik` (1–5), `espri_yapti_mi` (bool), `uydurma_var_mi` (bool), gerekçe.
- Maliyet kontrolü: hakem sadece 4 karakter × 20 örnek = 80 çağrı/tur; ≤ $0.15.
- Kalibrasyon: 12 örnek Eren'e de kör olarak gösterilir (yazılı anket, `evals/llm/human_survey.md`); hakem ile Eren arasındaki uyum raporlanır. Uyum düşükse (Spearman < 0.5) hakem puanı karar için kullanılmaz.

### B5. Karar kuralı

Haiku (veya daha yeni Haiku) eşikleri geçiyorsa seçilir. Yerel model sadece çevrimdışı yedek olarak eklenir ve **ancak** olgu koruma %100 + ciddi→şakasız %100 ise. Yerel model bu eşikleri geçemezse çevrimdışı yedek = şablon motoru.

---

## C. Diğer modeller

| İhtiyaç | Aday | Not |
|---|---|---|
| ASR (sadece test için: TTS çıktısını geri yazıya çevirme) | Whisper large-v3-turbo (whisper.cpp/MLX) veya güncel en iyi açık Türkçe ASR | Uygulamaya girmez |
| Otomatik MOS | UTMOSv2 | Uygulamaya girmez |
| Metin normalizasyonu | Seçilen TTS'in kendi normalizer'ı varsa o (ör. Ahenk ailesi `trnorm` kullanıyor; EMA'nınkini M1'de kontrol et), yoksa kendi kuralların (sayı → yazı, saat, tutar, kısaltma) | Uygulamaya girer; birim testli |
