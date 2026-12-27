#!/usr/bin/env python3
"""Store images from raw simulator screenshots (tools/store_shots/shoot.sh).

    python3 tools/store_shots/compose.py <raw-dir> [--only <target>[:<scene>,...]] ...

With --only, just those sets (e.g. `--only ios-ipad --only ios-iphone:04`)
are written and the feature graphic is left alone.

Writes store/screenshots/{ios-iphone,ios-ipad,android-phone}/{cs,en}/01..06.png
(caption on top, the screenshot below, on the app's night-lab colours) and
store/graphics/feature.png (Play feature graphic: figures by the cauldron).
Which raw shot goes into which scene is in scenes.json next to this file,
as paths relative to <raw-dir> without .png (one shoot.sh run per folder).
The Play phone set reuses the iPhone shots without the iOS status bar.
Needs Pillow.
"""

import json
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
APP = ROOT / "app"
FONT = APP / "assets" / "fonts" / "Fredoka-Variable.ttf"

# app/lib/theme.dart – MutantColors
NIGHT = (0x23, 0x1A, 0x3D)
BOARD = (0x30, 0x26, 0x4F)
BOARD_EDGE = (0x51, 0x43, 0x79)
CHALK = (0xF4, 0xEE, 0xFF)
HEALTHY = (0x6E, 0xE7, 0xB7)
HINT = (0xFF, 0xE0, 0x8A)
SLIME = (0x9C, 0xFF, 0x57)

# canvas, iOS status bar + home indicator to drop (px of the raw shot) or None
TARGETS = {
    "ios-iphone": {"size": (1320, 2868), "raw": "iphone", "crop": None},
    "ios-ipad": {"size": (2064, 2752), "raw": "ipad", "crop": None},
    "android-phone": {"size": (1080, 1920), "raw": "iphone", "crop": (186, 0)},
}


def font(size, weight=700):
    f = ImageFont.truetype(str(FONT), size)
    try:
        f.set_variation_by_axes([weight])
    except OSError:
        pass
    return f


def background(size):
    """Vertical night→board gradient with a soft green glow behind the shot."""
    w, h = size
    img = Image.new("RGB", size, NIGHT)
    px = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        c = tuple(round(NIGHT[i] + (BOARD[i] - NIGHT[i]) * t) for i in range(3))
        px.line([(0, y), (w, y)], fill=c)
    glow = Image.new("L", size, 0)
    d = ImageDraw.Draw(glow)
    r = int(w * 0.55)
    cx, cy = w // 2, int(h * 0.62)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(w * 0.18))
    img.paste(Image.new("RGB", size, HEALTHY), (0, 0), glow.point(lambda v: v // 3))
    return img


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius, fill=255)
    return m


def wrap(text, f, max_w, draw):
    """One line if it fits, else the most even split (Czech: a one-letter
    preposition stays with the next word)."""
    words = text.split()
    groups = []
    for word in words:
        if groups and len(groups[-1]) == 1 and groups[-1].lower() in "kosuvz":
            groups[-1] = f"{groups[-1]} {word}"
        else:
            groups.append(word)
    if draw.textlength(text, font=f) <= max_w or len(groups) == 1:
        return [text]
    best = None
    for i in range(1, len(groups)):
        lines = [" ".join(groups[:i]), " ".join(groups[i:])]
        widest = max(draw.textlength(l, font=f) for l in lines)
        if best is None or widest < best[0]:
            best = (widest, lines)
    if best[0] <= max_w:
        return best[1]
    return [text, "", ""]  # does not fit in two lines: caller shrinks the font


def compose(raw_path, caption, target):
    w, h = target["size"]
    img = background((w, h))
    draw = ImageDraw.Draw(img)

    # Caption: Fredoka bold, chalk, centred; a short healthy-green bar under it.
    top = int(h * 0.045)
    size = int(w * (0.085 if w < h * 0.6 else 0.07))
    f = font(size, 700)
    lines = wrap(caption, f, w * 0.86, draw)
    while len(lines) > 2:
        size = int(size * 0.92)
        f = font(size, 700)
        lines = wrap(caption, f, w * 0.86, draw)
    line_h = int(size * 1.12)
    y = top
    for line in lines:
        tw = draw.textlength(line, font=f)
        draw.text(((w - tw) / 2, y), line, font=f, fill=CHALK)
        y += line_h
    bar_w, bar_h = int(w * 0.09), max(6, int(w * 0.007))
    y += int(size * 0.18)
    draw.rounded_rectangle([(w - bar_w) // 2, y, (w + bar_w) // 2, y + bar_h], bar_h // 2, fill=HEALTHY)
    shot_top = y + bar_h + int(h * 0.03)

    # Screenshot below, scaled to fit, rounded, with an edge and a shadow.
    shot = Image.open(raw_path).convert("RGB")
    if target["crop"]:
        cut_top, cut_bottom = target["crop"]
        shot = shot.crop((0, cut_top, shot.width, shot.height - cut_bottom))
    margin_b = int(h * 0.035)
    avail_h = h - shot_top - margin_b
    avail_w = int(w * 0.86)
    scale = min(avail_w / shot.width, avail_h / shot.height)
    sw, sh = int(shot.width * scale), int(shot.height * scale)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    x = (w - sw) // 2
    radius = int(sw * 0.07)
    edge = max(4, int(w * 0.006))

    shadow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        [x - edge, shot_top - edge + int(h * 0.01), x + sw + edge, shot_top + sh + edge + int(h * 0.01)],
        radius + edge, fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(w * 0.02))
    img.paste(Image.new("RGB", (w, h), (10, 6, 20)), (0, 0), shadow)
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([x - edge, shot_top - edge, x + sw + edge, shot_top + sh + edge],
                           radius + edge, fill=BOARD_EDGE)
    img.paste(shot, (x, shot_top), rounded_mask((sw, sh), radius))
    return img


# --- feature graphic -----------------------------------------------------------

def cauldron(width):
    """A plain toy cauldron: dark pot, green brew, bubbles and a glow."""
    h = int(width * 0.95)
    img = Image.new("RGBA", (width, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # legs
    for lx in (0.24, 0.70):
        d.rounded_rectangle([width * lx, h * 0.80, width * (lx + 0.07), h * 0.98], int(width * 0.02),
                            fill=(0x1B, 0x14, 0x30, 255))
    # body
    d.ellipse([width * 0.08, h * 0.26, width * 0.92, h * 0.92], fill=(0x2A, 0x20, 0x45, 255))
    d.ellipse([width * 0.14, h * 0.34, width * 0.62, h * 0.80], fill=(0x3A, 0x2E, 0x5E, 255))
    d.ellipse([width * 0.08, h * 0.26, width * 0.92, h * 0.92], outline=(0x1B, 0x14, 0x30, 255),
              width=int(width * 0.02))
    # rim and brew
    d.ellipse([width * 0.04, h * 0.22, width * 0.96, h * 0.40], fill=(0x51, 0x43, 0x79, 255))
    d.ellipse([width * 0.10, h * 0.25, width * 0.90, h * 0.37], fill=(0x5F, 0xD6, 0x3A, 255))
    d.ellipse([width * 0.18, h * 0.26, width * 0.70, h * 0.33], fill=SLIME + (255,))
    rnd = random.Random(7)
    for _ in range(9):
        r = width * rnd.uniform(0.025, 0.06)
        bx = width * rnd.uniform(0.2, 0.8)
        by = h * rnd.uniform(0.02, 0.27)
        d.ellipse([bx - r, by - r, bx + r, by + r], fill=SLIME + (rnd.randint(150, 230),),
                  outline=(0xE4, 0xFF, 0xC8, 200), width=max(2, int(r * 0.18)))
    # drips over the rim
    for dx, dl in ((0.22, 0.14), (0.47, 0.09), (0.73, 0.17)):
        d.rounded_rectangle([width * dx, h * 0.33, width * (dx + 0.05), h * (0.33 + dl)], int(width * 0.025),
                            fill=(0x5F, 0xD6, 0x3A, 255))
    return img


def hero(mutant, height):
    path = APP / "assets" / "figures" / mutant / "hero.webp"
    im = Image.open(path).convert("RGBA")
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    scale = height / im.height
    return im.resize((int(im.width * scale), height), Image.LANCZOS)


def drop_shadow(canvas, sprite, pos, blur=10, alpha=120):
    a = sprite.split()[3].point(lambda v: v * alpha // 255)
    sh = Image.new("RGBA", sprite.size, (8, 4, 18, 0))
    sh.putalpha(a)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    canvas.alpha_composite(sh, (pos[0] + 6, pos[1] + 10))
    canvas.alpha_composite(sprite, pos)


def feature(cfg):
    w, h = 1024, 500
    bg = background((w, h)).convert("RGBA")
    # floor
    floor = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(floor).ellipse([w * 0.05, h * 0.80, w * 0.95, h * 1.25], fill=BOARD_EDGE + (150,))
    bg.alpha_composite(floor.filter(ImageFilter.GaussianBlur(18)))

    pot = cauldron(250)
    pot_pos = ((w - pot.width) // 2, h - pot.height - 30)
    glow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(glow).ellipse([w / 2 - 150, pot_pos[1] - 60, w / 2 + 150, pot_pos[1] + 130], fill=170)
    glow = glow.filter(ImageFilter.GaussianBlur(40))
    bg.paste(Image.new("RGBA", (w, h), SLIME + (255,)), (0, 0), glow)
    figs = cfg["figures"]  # [left-far, left, right, right-far]
    left_far, left, right, right_far = (hero(m, hh) for m, hh in zip(figs, (230, 290, 290, 230)))
    drop_shadow(bg, left_far, (int(w * 0.09), h - left_far.height - 40))
    drop_shadow(bg, right_far, (int(w * 0.91) - right_far.width, h - right_far.height - 40))
    drop_shadow(bg, left, (pot_pos[0] - left.width + 40, h - left.height - 22))
    drop_shadow(bg, right, (pot_pos[0] + pot.width - 40, h - right.height - 22))
    drop_shadow(bg, pot, pot_pos, blur=12)

    # Title in the middle, far from the edges.
    d = ImageDraw.Draw(bg)
    f = font(96, 700)
    title = cfg.get("title", "Mutant")
    tw = d.textlength(title, font=f)
    tx, ty = (w - tw) / 2, 34
    d.text((tx + 4, ty + 6), title, font=f, fill=(10, 6, 20))
    d.text((tx, ty), title, font=f, fill=HINT, stroke_width=4, stroke_fill=NIGHT)
    return bg.convert("RGB")


def main():
    args = sys.argv[1:]
    if not args or args[0].startswith("-"):
        sys.exit(__doc__)
    raw = Path(args[0])
    only = {}  # target -> set of scene numbers, or None for all scenes
    rest = args[1:]
    while rest:
        if rest[0] != "--only" or len(rest) < 2:
            sys.exit(__doc__)
        name, _, scenes = rest[1].partition(":")
        if name not in TARGETS:
            sys.exit(f"unknown target {name}; one of {', '.join(TARGETS)}")
        only[name] = set(scenes.split(",")) if scenes else None
        rest = rest[2:]
    cfg = json.loads((HERE / "scenes.json").read_text(encoding="utf-8"))
    for name, target in TARGETS.items():
        if only and name not in only:
            continue
        for scene in cfg["scenes"]:
            if only.get(name) and scene["n"] not in only[name]:
                continue
            src = raw / f"{scene[target['raw']]}.png"
            for lang in ("cs", "en"):
                out = ROOT / "store" / "screenshots" / name / lang / f"{scene['n']}.png"
                out.parent.mkdir(parents=True, exist_ok=True)
                compose(src, scene[lang], target).save(out, optimize=True)
                print(out.relative_to(ROOT))
    if only:
        return
    out = ROOT / "store" / "graphics" / "feature.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    feature(cfg["feature"]).save(out, optimize=True)
    print(out.relative_to(ROOT))


if __name__ == "__main__":
    main()
