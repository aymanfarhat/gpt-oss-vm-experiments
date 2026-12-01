#!/usr/bin/env python3
import argparse
import json
import sys
import time
import urllib.request


def parse_args():
    parser = argparse.ArgumentParser(
        description="Stream a vLLM OpenAI-compatible chat completion and report tokens/sec."
    )
    parser.add_argument(
        "--base-url",
        default="http://127.0.0.1:8000/v1",
        help="OpenAI-compatible API base URL.",
    )
    parser.add_argument(
        "--model",
        default="openai/gpt-oss-120b",
        help="Model name served by vLLM.",
    )
    parser.add_argument(
        "--prompt",
        default="Write a detailed but concise explanation of transformer attention.",
        help="Prompt to send.",
    )
    parser.add_argument("--max-tokens", type=int, default=512)
    parser.add_argument("--temperature", type=float, default=0.2)
    return parser.parse_args()


def main():
    args = parse_args()
    url = args.base_url.rstrip("/") + "/chat/completions"
    payload = {
        "model": args.model,
        "messages": [{"role": "user", "content": args.prompt}],
        "max_tokens": args.max_tokens,
        "temperature": args.temperature,
        "stream": True,
        "stream_options": {"include_usage": True},
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )

    start = time.time()
    first_token_at = None
    last_token_at = None
    completion_tokens = None

    with urllib.request.urlopen(req) as response:
        for raw_line in response:
            line = raw_line.decode("utf-8").strip()
            if not line.startswith("data: "):
                continue

            data = line.removeprefix("data: ")
            if data == "[DONE]":
                break

            event = json.loads(data)
            usage = event.get("usage")
            if usage:
                completion_tokens = usage.get("completion_tokens")

            choices = event.get("choices") or []
            if not choices:
                continue

            delta = choices[0].get("delta", {})
            text = delta.get("content")
            if text:
                now = time.time()
                if first_token_at is None:
                    first_token_at = now
                last_token_at = now
                print(text, end="", flush=True)

    end = time.time()
    print("\n")

    if completion_tokens and first_token_at and last_token_at:
        generation_time = max(last_token_at - first_token_at, 1e-9)
        total_time = max(end - start, 1e-9)
        print(f"Completion tokens: {completion_tokens}")
        print(f"Generation TPS: {completion_tokens / generation_time:.2f} tok/s")
        print(f"End-to-end TPS:  {completion_tokens / total_time:.2f} tok/s")
        print(f"Total latency:   {total_time:.2f}s")
        return 0

    print(
        "Streaming completed, but the server did not return completion token usage.",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
