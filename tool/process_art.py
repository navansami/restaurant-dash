"""Converts raw generated art in art_src/ into game-ready files in assets/art/.

Backgrounds become JPEGs; sprites become trimmed WebPs with transparency.
Sheets (several objects on one image) are split into one file per object.
"""
import os
from collections import deque

from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, OUT = os.path.join(ROOT, "art_src"), os.path.join(ROOT, "assets", "art")
os.makedirs(OUT, exist_ok=True)


def load(name):
    return Image.open(os.path.join(SRC, name + ".png")).convert("RGBA")


def jpg(name, out=None):
    load(name).convert("RGB").save(os.path.join(OUT, (out or name) + ".jpg"), quality=86)


def trimmed(im):
    return im.crop(im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())


def webp(im, out, max_h=None):
    if max_h and im.height > max_h:
        im = im.resize((round(im.width * max_h / im.height), max_h), Image.LANCZOS)
    im.save(os.path.join(OUT, out + ".webp"), quality=90, method=6)
    print(out, im.size)


def blobs(im, rows=1, step=4, grow=7, min_frac=0.004):
    """Bounding boxes of the separate objects on a sheet, in reading order.

    Nearby parts (steam, straws, sweat drops) are joined by growing the mask
    before labelling. Returns boxes sorted row by row, left to right.
    """
    w, h = im.width // step, im.height // step
    mask = im.getchannel("A").resize((w, h)).point(lambda a: 255 if a > 20 else 0)
    mask = mask.filter(ImageFilter.MaxFilter(grow * 2 + 1))
    px = mask.load()
    seen = [[False] * h for _ in range(w)]
    boxes = []
    for x0 in range(w):
        for y0 in range(h):
            if seen[x0][y0] or px[x0, y0] == 0:
                continue
            q = deque([(x0, y0)])
            seen[x0][y0] = True
            bx0, by0, bx1, by1, n = x0, y0, x0, y0, 0
            while q:
                x, y = q.popleft()
                n += 1
                bx0, by0, bx1, by1 = min(bx0, x), min(by0, y), max(bx1, x), max(by1, y)
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[nx][ny] and px[nx, ny]:
                        seen[nx][ny] = True
                        q.append((nx, ny))
            if n >= min_frac * w * h:
                boxes.append((bx0 * step, by0 * step, (bx1 + 1) * step, (by1 + 1) * step))
    band = im.height / rows
    boxes.sort(key=lambda b: (int(((b[1] + b[3]) / 2) // band), b[0]))
    return boxes


def split(name, outs, rows=1, max_h=None, grow=7):
    im = load(name)
    found = blobs(im, rows, grow=grow)
    assert len(found) == len(outs), f"{name}: found {len(found)} objects, expected {len(outs)}: {found}"
    for box, out in zip(found, outs):
        webp(trimmed(im.crop(box)), out, max_h)


# Backgrounds
jpg("l1_background")
jpg("title_keyart")

# Carts and the table keep their full canvas: the layout uses their pixel coords.
for n in ["l1_cart", "l1_cart_t2", "l1_cart_t3", "l1_cart_t4", "l1_counter"]:
    webp(load(n), n)

# Characters
webp(trimmed(load("chef")), "chef", 600)
split("customers", [f"person{i}" for i in range(4)], max_h=600, grow=1)
split("customers2", [f"person{i}" for i in range(4, 8)], max_h=600, grow=1)
split("customers3", [f"person{i}" for i in range(8, 12)], max_h=600, grow=1)
split("staff", ["staff_cook", "staff_server", "staff_fizz"], max_h=600, grow=1)

# Items, props, icons, vehicles
split("food", ["food_hotdog", "food_chilidog", "food_soda", "food_raw", "food_grilled", "food_burnt"], rows=2, max_h=220, grow=2)
split("props", ["prop_fountain", "prop_chili"], max_h=500)
split("moods", ["mood_happy", "mood_neutral", "mood_worried", "mood_angry"], max_h=128)
split("cars", ["car_red", "car_van"], max_h=420)
