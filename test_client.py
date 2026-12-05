"""Test the Qwen4 OpenAI-compatible API locally or remotely."""
import argparse
import os
from pathlib import Path

from openai import OpenAI


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-url", default="http://127.0.0.1:8080/v1")
    parser.add_argument("--api-key", default=os.environ.get("LLAMA_API_KEY"))
    parser.add_argument("--model", default="qwen4-35b-a3b")
    parser.add_argument("--prompt", default="Explain Gaussian Splatting in three sentences.")
    parser.add_argument("--max-tokens", type=int, default=2048)
    args = parser.parse_args()
    key_file = Path(__file__).with_name("api-key.txt")
    key = args.api_key or (key_file.read_text().strip() if key_file.exists() else "")
    if not key:
        parser.error("Supply --api-key, LLAMA_API_KEY, or api-key.txt")
    client = OpenAI(base_url=args.base_url, api_key=key)
    response = client.chat.completions.create(
        model=args.model,
        messages=[{"role": "user", "content": args.prompt}],
        max_tokens=args.max_tokens,
    )
    message = response.choices[0].message
    reasoning = getattr(message, "reasoning_content", None)
    if reasoning:
        print("Reasoning:\n" + reasoning)
    print("Answer:\n" + (message.content or "[No final answer; try a higher token limit.]"))
    print("Finish reason:", response.choices[0].finish_reason)
    print("Usage:", response.usage)


if __name__ == "__main__":
    main()
