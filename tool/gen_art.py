"""Generates game art with the OpenAI Images API.

Usage:  python tool/gen_art.py tool/art_specs/<file>.json [name ...]

Each spec file is a list of {name, prompt, size, quality, background}.
Images are written to assets/art/<name>.png. The API key is read from
~/.openai_key (never commit it). Prints the token usage and estimated cost.
"""
import base64
import concurrent.futures
import json
import os
import sys
import urllib.error
import urllib.request

MODEL = os.environ.get("ART_MODEL", "gpt-image-2.6-sunburst")
# Published rates per 1M tokens (Standard): image output $30, image input $8, text input $5.
RATE_OUT, RATE_IMG_IN, RATE_TXT_IN = 30.0, 8.0, 5.0

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "art")


def key() -> str:
    with open(os.path.expanduser("~/.openai_key"), encoding="utf-8-sig") as f:
        return f.read().strip()


def generate(spec: dict) -> tuple[str, float, str]:
    body = {
        "model": MODEL,
        "prompt": spec["prompt"],
        "size": spec.get("size", "1024x1024"),
        "quality": spec.get("quality", "medium"),
        "n": 1,
        "output_format": "png",
    }
    if spec.get("background"):
        body["background"] = spec["background"]
    req = urllib.request.Request(
        "https://api.openai.com/v1/images/generations",
        data=json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {key()}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=600) as r:
            data = json.load(r)
    except urllib.error.HTTPError as e:
        return spec["name"], 0.0, f"HTTP {e.code}: {e.read().decode()[:400]}"
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, spec["name"] + ".png")
    with open(path, "wb") as f:
        f.write(base64.b64decode(data["data"][0]["b64_json"]))
    u = data.get("usage", {})
    details = u.get("input_tokens_details", {})
    cost = (
        u.get("output_tokens", 0) * RATE_OUT
        + details.get("image_tokens", 0) * RATE_IMG_IN
        + details.get("text_tokens", u.get("input_tokens", 0)) * RATE_TXT_IN
    ) / 1e6
    return spec["name"], cost, f"saved {os.path.relpath(path, ROOT)} ({body['size']}, {body['quality']})"


def main() -> None:
    specs = json.load(open(sys.argv[1], encoding="utf-8"))
    only = set(sys.argv[2:])
    if only:
        specs = [s for s in specs if s["name"] in only]
    total = 0.0
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        for name, cost, msg in pool.map(generate, specs):
            total += cost
            print(f"{name}: {msg}  ~${cost:.3f}")
    print(f"TOTAL ~${total:.2f}")


if __name__ == "__main__":
    main()
