# Hosting Qwen4-35B-A3B (4-bit Vision, 1M context) on RTX 6000 Ada

Linux/CUDA deployment branch for Atlas, using GPU index 1 of two RTX 6000 Ada 48 GB GPUs. The main branch remains the Gemma deployment. The legacy PowerShell scripts in this branch are unchanged Gemma scripts; do not use them for Qwen4.

## Requirements

- Linux (Ubuntu/Debian recommended), NVIDIA driver and compatible CUDA toolkit with nvcc.
- RTX 6000 Ada 48 GB (SM 89); CUDA_ARCH can override the target. CUDA_VISIBLE_DEVICES defaults to 1; use 0 on a single-GPU host.
- 64 GB host RAM preferred, NVMe SSD, at least 60–80 GB free for Q4, vision projector and build files.
- Default UD-Q4_K_XL download: about 36.2 GB (24.7 GB core + 11.5 GB engram), plus about 903 MB BF16 vision projector. Runtime memory and speed depend on context, free VRAM, system RAM and SSD.
- Fix or verify CUDA if nvidia-smi reports a driver/library mismatch.

## Install and run

~~~bash
git clone --branch qwen4-a6000 --single-branch https://github.com/so1vanlaso1/Hosting.git Hosting-Qwen4
cd Hosting-Qwen4
bash ./1-setup.sh
bash ./2-download-model.sh
CUDA_VISIBLE_DEVICES=1 bash ./3-start-server.sh
~~~

Setup builds current upstream llama.cpp master, which supports Qwen4 (PR #33626). The script prints the exact commit; set LLAMA_RELEASE to a known working commit to reproduce it. JOBS=4 by default to limit build RAM. If nvcc is missing, install a CUDA toolkit compatible with your driver before continuing.

The server creates api-key.txt with owner-only permissions. It binds to 127.0.0.1:8080 by default. Do not commit or share secrets publicly.

In another terminal:

~~~bash
cd Hosting-Qwen4
curl http://127.0.0.1:8080/health
.venv/bin/python test_client.py
# Test reading an image (substitute your local image path):
.venv/bin/python test_client.py --image cover.jpg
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
| QUANT | UD-Q4_K_XL | Q4; alternatives UD-Q6_K_XL and UD-Q8_K_XL |
| CUDA_VISIBLE_DEVICES | 1 | Select only GPU 1 on Atlas; use 0 for GPU 0 |
| CTX | 1048576 | Native 1M context tokens, one slot; lower if memory is insufficient |
| NGL | 999 | Offload all possible layers to GPU |
| KV | q8_0 | K/V cache type |
| BATCH / UBATCH | 512 / 256 | Prompt processing buffers |
| VISION | 1 | Download and load BF16 projector; set 0 for text-only |
| MTP | 0 | Enable native speculative decoding when 1 |
| MTP_DEPTH | 1 | Experimental draft depth; avoid >=2 until CUDA issue #33673 is fixed |
| THINKING | on | Thinking for coding; set off for OCR or quick replies |
| PORT | 8080 | Server port |
| HOSTBIND | 127.0.0.1 | Set 0.0.0.0 only for intended LAN access |
| LLAMA_API_KEY | auto-generated | Optional custom secret |

The engram is explicitly assigned to CPU with mmap and lazy loading; the core model stays on GPU when it fits. No Gemma drafter is loaded. The engram is memory-mapped and may use the OS page cache; an NVMe drive and ample RAM help avoid slow reads.

## Optional features

~~~bash
# Vision is enabled by default. Stop server before restarting.
# Text-only mode if desired:
VISION=0 bash ./3-start-server.sh

# Disable thinking for OCR if desired
THINKING=off bash ./3-start-server.sh

# Native MTP (experimental; start with depth 1)
MTP=1 bash ./3-start-server.sh

# Fall back to 512K if the 1M allocation fails
CTX=524288 bash ./3-start-server.sh

# If VRAM is insufficient, reduce context/batch first
CTX=16384 BATCH=256 UBATCH=128 bash ./3-start-server.sh

# Optional higher weight precision (requires more VRAM; start at a smaller context)
QUANT=UD-Q6_K_XL bash ./2-download-model.sh
QUANT=UD-Q6_K_XL CTX=262144 bash ./3-start-server.sh
~~~

## Remote access

The original ngrok tunnel script is retained. Start the authenticated server first, then run bash ./4-start-tunnel.sh with your ngrok authtoken (or NGROK_AUTHTOKEN). Use its HTTPS address plus /v1 in your OpenAI client. Keep your API key private and consider ngrok access controls/rate limits. The ngrok authtoken is not the inference API key. The optional logging proxy is retained but is not started by the Linux launcher; it records full prompts and outputs if manually enabled.

## OpenCode on a separate local machine

The remote RTX 6000 Ada runs inference only; OpenCode runs on your workstation and executes its coding tools there. Keep the authenticated llama-server running and use a second terminal on the GPU host for the tunnel.

~~~bash
bash ./4-start-tunnel.sh
# In another terminal on the GPU host, retrieve the public HTTPS URL:
curl -s http://127.0.0.1:4040/api/tunnels
# Read your generated API key privately:
cat api-key.txt
~~~

On the local machine, copy the appropriate example from this repository into your project's opencode.json (merge with any existing config, rather than overwriting it). Check opencode --version: use opencode.v2.example.json for v2, or opencode.v1.example.json for v1. Set these environment variables in the process that runs OpenCode:

~~~bash
export QWEN_REMOTE_BASE_URL="https://YOUR-NGROK-HOST/v1"
export QWEN_REMOTE_API_KEY="YOUR-GENERATED-LLAMA-API-KEY"
curl -H "Authorization: Bearer $QWEN_REMOTE_API_KEY" "$QWEN_REMOTE_BASE_URL/models"
opencode run --model qwen-remote/qwen4-35b-a3b "Explain this repository"
~~~

On Windows PowerShell, use $env:QWEN_REMOTE_BASE_URL and $env:QWEN_REMOTE_API_KEY instead of export. The model alias is qwen4-35b-a3b. The config advertises tool calling and image input; verify actual tool calls, streaming, and image attachments before relying on them. The local OpenCode context limit must match the server CTX value. Thinking is enabled by default for coding. Test reasoning and tool compatibility. If your ngrok URL changes, update QWEN_REMOTE_BASE_URL. Neither example contains secrets.

OpenCode documentation: https://opencode.ai/docs/models/ and https://opencode.ai/docs/providers/

## Upstream references

- https://unsloth.ai/docs/models/qwen4
- https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF
- https://github.com/ggml-org/llama.cpp/pull/33626
- https://github.com/ggml-org/llama.cpp/issues/33673

This configuration uses the standard Q4 engram, not an external Q8 engram override. The full 1M context is a target allocation, not a measured benchmark. If startup fails with CUDA OOM, try CTX=524288 BATCH=256 UBATCH=128 and match the OpenCode context limit. Actual inference, memory fit, MTP and vision must be validated on the target GPU.
