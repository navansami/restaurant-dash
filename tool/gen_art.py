"""Generates game art with the OpenAI Images API.

Usage:  python tool/gen_art.py tool/art_specs/<file>.json [name ...]

Each spec file is a list of {name, prompt, size, quality, background}.
Add "edit_from": "<path to png>" to edit an existing image instead (keeps
its composition, e.g. upgraded versions of the same cart).
Images are written to art_src/<name>.png. The API key is read from
~/.openai_key (never commit it). Prints the token usage and estimated cost.
"""
import base64
import concurrent.futures
import json
import os
import sys
import urllib.error
import urllib.request
import uuid

MODEL = os.environ.get("ART_MODEL", "gpt-image-2.6-sunburst")
# Published rates per 1M tokens (Standard): image output $30, image input $8, text input $5.
RATE_OUT, RATE_IMG_IN, RATE_TXT_IN = 30.0, 8.0, 5.0

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art_src")  # raw output; tool/process_art.py makes game files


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
    if spec.get("edit_from"):
        boundary = uuid.uuid4().hex
        parts = []
        crlf = chr(13) + chr(10)
        for k, v in body.items():
            parts.append(f'--{boundary}{crlf}Content-Disposition: form-data; name="{k}"{crlf}{crlf}{v}{crlf}'.encode())
        with open(os.path.join(ROOT, spec["edit_from"]), "rb") as f:
            img = f.read()
        head = (f'--{boundary}{crlf}Content-Disposition: form-data; name="image[]"; filename="in.png"{crlf}'
                f"Content-Type: image/png{crlf}{crlf}")
        parts.append(head.encode() + img + crlf.encode())
        parts.append(f"--{boundary}--{crlf}".encode())
        req = urllib.request.Request(
            "https://api.openai.com/v1/images/edits",
            data=b"".join(parts),
            headers={"Authorization": f"Bearer {key()}", "Content-Type": f"multipart/form-data; boundary={boundary}"},
        )
    else:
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
    os.makedirs(SRC, exist_ok=True)
    path = os.path.join(SRC, spec["name"] + ".png")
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
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        for name, cost, msg in pool.map(generate, specs):
            total += cost
            print(f"{name}: {msg}  ~${cost:.3f}")
    print(f"TOTAL ~${total:.2f}")


if __name__ == "__main__":
    main()
