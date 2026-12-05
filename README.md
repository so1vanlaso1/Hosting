# Hosting Qwen4-35B-A3B (8-bit) on RTX A6000

Linux/CUDA deployment branch for a single RTX A6000 48 GB. The main branch remains the Gemma deployment. The legacy PowerShell scripts in this branch are unchanged Gemma scripts; do not use them for Qwen4.

## Requirements

- Linux (Ubuntu/Debian recommended), NVIDIA driver and compatible CUDA toolkit with nvcc.
- RTX A6000 48 GiB (SM 86); CUDA_ARCH can override the target.
- 64 GB host RAM preferred, NVMe SSD, at least 100 GB free for Q8 and build files.
- Q8 download: 62.3 GB (40.5 GB core + 21.8 GB engram). Runtime memory and speed depend on context, free VRAM, system RAM and SSD.
- Fix or verify CUDA if nvidia-smi reports a driver/library mismatch.

## Install and run

~~~bash
git clone --branch qwen4-a6000 --single-branch https://github.com/so1vanlaso1/Hosting.git Hosting-Qwen4
cd Hosting-Qwen4
bash ./1-setup.sh
bash ./2-download-model.sh
bash ./3-start-server.sh
~~~

Setup builds current upstream llama.cpp master, which supports Qwen4 (PR #33626). The script prints the exact commit; set LLAMA_RELEASE to a known working commit to reproduce it. JOBS=4 by default to limit build RAM. If nvcc is missing, install a CUDA toolkit compatible with your driver before continuing.

The server creates api-key.txt with owner-only permissions. It binds to 127.0.0.1:8080 by default. Do not commit or share secrets publicly.

In another terminal:

~~~bash
cd Hosting-Qwen4
curl http://127.0.0.1:8080/health
.venv/bin/python test_client.py
watch -n 1 nvidia-smi
~~~

API base URL: http://127.0.0.1:8080/v1
Model: qwen4-35b-a3b
API key: contents of api-key.txt (or LLAMA_API_KEY override).
Browser UI: http://127.0.0.1:8080/

## Configuration

Environment variables can be passed before each script:

| Variable | Default | Meaning |
|---|---|---|
| QUANT | UD-Q8_K_XL | Q8; alternative UD-Q6_K_XL |
| CTX | 32768 | Context tokens, one slot |
| NGL | 999 | Offload all possible layers to GPU |
| KV | q8_0 | K/V cache type |
| BATCH / UBATCH | 512 / 256 | Prompt processing buffers |
| VISION | 0 | Download and load BF16 projector when 1 |
| MTP | 0 | Enable native speculative decoding when 1 |
| MTP_DEPTH | 1 | Experimental draft depth; avoid >=2 until CUDA issue #33673 is fixed |
| THINKING | on | Set off for non-thinking sampling |
| PORT | 8080 | Server port |
| HOSTBIND | 127.0.0.1 | Set 0.0.0.0 only for intended LAN access |
| LLAMA_API_KEY | auto-generated | Optional custom secret |

The engram is explicitly assigned to CPU with mmap and lazy loading; the core model stays on GPU when it fits. No Gemma drafter is loaded. The engram is memory-mapped and may use the OS page cache; an NVMe drive and ample RAM help avoid slow reads.

## Optional features

~~~bash
# Vision: stop the running server before restarting
VISION=1 bash ./2-download-model.sh
VISION=1 bash ./3-start-server.sh

# Native MTP (experimental; start with depth 1)
MTP=1 bash ./3-start-server.sh

# Increase context only after measuring available VRAM
CTX=65536 bash ./3-start-server.sh

# If Q8 runs out of VRAM, reduce context/batch first
CTX=16384 BATCH=256 UBATCH=128 bash ./3-start-server.sh

# Lower weight precision if more headroom is needed
QUANT=UD-Q6_K_XL bash ./2-download-model.sh
QUANT=UD-Q6_K_XL bash ./3-start-server.sh
~~~

## Remote access

The original ngrok tunnel script is retained. Start the authenticated server first, then run bash ./4-start-tunnel.sh with your ngrok authtoken (or NGROK_AUTHTOKEN). Use its HTTPS address plus /v1 in your OpenAI client. Keep your API key private and consider ngrok access controls/rate limits. The ngrok authtoken is not the inference API key. The optional logging proxy is retained but is not started by the Linux launcher; it records full prompts and outputs if manually enabled.

## Upstream references

- https://unsloth.ai/docs/models/qwen4
- https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF
- https://github.com/ggml-org/llama.cpp/pull/33626
- https://github.com/ggml-org/llama.cpp/issues/33673

This configuration is an initial deployment profile, not a measured benchmark. Actual inference, memory fit, MTP and vision must be validated on the target GPU.
