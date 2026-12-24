#!/bin/bash
# Haiku'yu sentetik mesajlarla dener (gerçek mesaj göndermez). Anahtarı repo kökündeki .env'den okur.
# Örnek: ./scripts/eval_llm.sh --every 4
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f .env ] || { echo ".env yok: repo köküne ANTHROPIC_API_KEY=... satırıyla ekle"; exit 1; }
set -a; . ./.env; set +a
mkdir -p outputs
app/.build/release/cn-cli eval --golden evals/golden/notifications.jsonl "$@" | tee outputs/eval_llm.tsv
[ -f evals/cost_log.csv ] || echo "tarih,amac,sonuc" > evals/cost_log.csv
echo "$(date +%F),eval_llm,\"$(tail -1 outputs/eval_llm.tsv)\"" >> evals/cost_log.csv
