"""Converts raw generated art in art_src/ into game-ready files in assets/art/.

Backgrounds become JPEGs; sprites become trimmed WebPs with transparency.
The customer sheet is split into one file per person.
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, OUT = os.path.join(ROOT, "art_src"), os.path.join(ROOT, "assets", "art")
os.makedirs(OUT, exist_ok=True)


def jpg(name, out=None):
    Image.open(os.path.join(SRC, name + ".png")).convert("RGB").save(os.path.join(OUT, (out or name) + ".jpg"), quality=86)


def trimmed(im):
    return im.crop(im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())


def webp(im, out, max_h=None):
    if max_h and im.height > max_h:
        im = im.resize((round(im.width * max_h / im.height), max_h), Image.LANCZOS)
    im.save(os.path.join(OUT, out + ".webp"), quality=90, method=6)
    print(out, im.size)


def split_sheet(name, out_prefix, max_h):
    im = Image.open(os.path.join(SRC, name + ".png")).convert("RGBA")
    a = im.getchannel("A")
    cols = [any(a.getpixel((x, y)) > 8 for y in range(0, im.height, 4)) for x in range(im.width)]
    runs, start = [], None
    for x, on in enumerate(cols + [False]):
        if on and start is None:
            start = x
        elif not on and start is not None:
            if x - start > 40:
                runs.append((start, x))
            start = None
    for i, (x0, x1) in enumerate(runs):
        webp(trimmed(im.crop((x0, 0, x1, im.height))), f"{out_prefix}{i}", max_h)


jpg("l1_background")
jpg("title_keyart")
webp(Image.open(os.path.join(SRC, "l1_cart.png")).convert("RGBA"), "l1_cart")  # untrimmed: layout uses its pixel coords
webp(Image.open(os.path.join(SRC, "l1_counter.png")).convert("RGBA"), "l1_counter")  # untrimmed
webp(trimmed(Image.open(os.path.join(SRC, "chef.png")).convert("RGBA")), "chef", 600)
split_sheet("customers", "person", 600)
