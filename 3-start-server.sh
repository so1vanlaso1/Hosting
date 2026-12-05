#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export CUDA_VISIBLE_DEVICES="${CUDA_VISIBLE_DEVICES:-1}"
PORT="${PORT:-8080}"
HOSTBIND="${HOSTBIND:-127.0.0.1}"
CTX="${CTX:-1048576}"
NGL="${NGL:-999}"
KV="${KV:-q8_0}"
QUANT="${QUANT:-UD-Q4_K_XL}"
BATCH="${BATCH:-512}"
UBATCH="${UBATCH:-256}"
VISION="${VISION:-1}"
MTP="${MTP:-0}"
MTP_DEPTH="${MTP_DEPTH:-1}"
THINKING="${THINKING:-on}"
SERVER="${SERVER:-llama.cpp/build/bin/llama-server}"
ALIAS="qwen4-35b-a3b"
case "$QUANT" in UD-Q4_K_XL|UD-Q8_K_XL|UD-Q6_K_XL) ;; *) echo "Unsupported quant: $QUANT" >&2; exit 1;; esac
PREFIX="models/$QUANT/Qwen4-35B-A3B-$QUANT"
MODEL="$PREFIX-00001-of-00002.gguf"
[ -x "$SERVER" ] || { echo "Missing server; run 1-setup.sh." >&2; exit 1; }
[ -s "$MODEL" ] && [ -s "$PREFIX-00002-of-00002.gguf" ] || { echo "Missing shards; run 2-download-model.sh with matching QUANT." >&2; exit 1; }
# Never expose an unauthenticated inference API. Keep the generated secret local.
umask 077
if [ -z "${LLAMA_API_KEY:-}" ]; then
  if [ ! -s api-key.txt ]; then
    openssl rand -hex 32 > api-key.txt
  fi
  LLAMA_API_KEY="$(tr -d '\r\n' < api-key.txt)"
fi
[ -n "$LLAMA_API_KEY" ] || { echo "Empty API key." >&2; exit 1; }
# Store an override locally too so the test client uses the correct key.
printf '%s\n' "$LLAMA_API_KEY" > api-key.txt
chmod 600 api-key.txt
args=(-m "$MODEL" --host "$HOSTBIND" --port "$PORT" --api-key "$LLAMA_API_KEY" --alias "$ALIAS")
args+=(-ngl "$NGL" -c "$CTX" -fa on -ctk "$KV" -ctv "$KV" -np 1 -b "$BATCH" -ub "$UBATCH")
args+=(--load-mode mmap --lazy-mode on -ot per_layer_token_embd=CPU --jinja)
case "$THINKING" in
  on) args+=(--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0);;
  off) args+=(--reasoning off --temp 0.7 --top-p 0.8 --top-k 20 --min-p 0.0 --presence-penalty 1.5);;
  *) echo "THINKING must be on or off." >&2; exit 1;;
esac
if [ "$VISION" = 1 ]; then
  [ -s models/mmproj-BF16.gguf ] || { echo "Run VISION=1 bash ./2-download-model.sh first." >&2; exit 1; }
  args+=(--mmproj models/mmproj-BF16.gguf)
fi
if [ "$MTP" = 1 ]; then
  # Experimental: CUDA replay crash reported at depths >=2 (upstream #33673).
  args+=(--spec-type draft-mtp --spec-draft-n-max "$MTP_DEPTH")
fi
echo "Qwen4 $QUANT | context=$CTX | vision=$VISION | MTP=$MTP | CUDA_VISIBLE_DEVICES=$CUDA_VISIBLE_DEVICES"
echo "API: http://$HOSTBIND:$PORT/v1 | key stored in api-key.txt"
echo "Engram: CPU / NVMe lazy mmap; core layers: GPU"
exec "$SERVER" "${args[@]}"
