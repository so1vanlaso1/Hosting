#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
REPO="unsloth/Qwen4-35B-A3B-GGUF"
QUANT="${QUANT:-UD-Q4_K_XL}"
VISION="${VISION:-1}"
case "$QUANT" in UD-Q4_K_XL|UD-Q8_K_XL|UD-Q6_K_XL) ;; *) echo "Supported profiles: UD-Q4_K_XL, UD-Q6_K_XL, UD-Q8_K_XL" >&2; exit 1;; esac
HF="${HF:-.venv/bin/hf}"
if [ ! -x "$HF" ]; then HF="$(command -v hf || true)"; fi
[ -n "$HF" ] || { echo "Run 1-setup.sh first." >&2; exit 1; }
mkdir -p models
df -h models
prefix="$QUANT/Qwen4-35B-A3B-$QUANT"
"$HF" download "$REPO" "$prefix-00001-of-00002.gguf" "$prefix-00002-of-00002.gguf" --local-dir models
if [ "$VISION" = 1 ]; then
  "$HF" download "$REPO" mmproj-BF16.gguf --local-dir models
fi
for part in 00001 00002; do
  test -s "models/$prefix-$part-of-00002.gguf"
done
echo "Next: bash ./3-start-server.sh"
