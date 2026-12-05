#!/usr/bin/env bash
# Qwen4 CUDA setup for Linux, RTX A6000 (Ampere).
set -euo pipefail
cd "$(dirname "$0")"
CUDA_ARCH="${CUDA_ARCH:-86}"
LLAMA_RELEASE="${LLAMA_RELEASE:-master}"
JOBS="${JOBS:-4}"
if command -v apt-get >/dev/null; then
  sudo_cmd=()
  if [ "$(id -u)" != 0 ]; then sudo_cmd=(sudo); fi
  "${sudo_cmd[@]}" apt-get update
  "${sudo_cmd[@]}" apt-get install -y build-essential cmake git curl libcurl4-openssl-dev python3 python3-venv openssl
fi
if ! command -v nvcc >/dev/null; then
  export PATH="/usr/local/cuda/bin:$PATH"
fi
command -v nvcc >/dev/null || { echo "Install a CUDA toolkit compatible with your NVIDIA driver; nvcc is missing." >&2; exit 1; }
nvcc --version
if [ ! -d llama.cpp/.git ]; then
  git clone https://github.com/ggml-org/llama.cpp.git llama.cpp
fi
git -C llama.cpp fetch origin --tags
if [ "$LLAMA_RELEASE" = master ]; then
  git -C llama.cpp checkout --detach origin/master
else
  git -C llama.cpp checkout --detach "$LLAMA_RELEASE"
fi
cmake -S llama.cpp -B llama.cpp/build -DGGML_CUDA=ON -DLLAMA_CURL=ON -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES="$CUDA_ARCH"
cmake --build llama.cpp/build --config Release -j "$JOBS" --target llama-server
git -C llama.cpp rev-parse HEAD
llama.cpp/build/bin/llama-server --version
python3 -m venv .venv
.venv/bin/python -m pip install -U huggingface_hub openai
echo "Next: bash ./2-download-model.sh"
