"""Picture sheets of the Open Duelyst creatures (CC0) so the user can pick which to use: the first
idle frame of each unit, with its name, one sheet per group (f1..f6, neutral, boss), written to
../battlegrounds_assets/open_duelyst/contact_sheets/.

Usage, from the project folder:
    python tools/duelyst_sheets.py
"""
import os
import re

from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PACK = os.path.join(ROOT, "..", "battlegrounds_assets", "open_duelyst", "duelyst_animated_sprites")
OUT = os.path.join(ROOT, "..", "battlegrounds_assets", "open_duelyst", "contact_sheets")
CELL = 110
COLS = 10


def first_idle(tres_path):
    """The first frame rect of the 'idle' animation (or the first frame at all)."""
    text = open(tres_path, encoding="utf-8").read()
    rects = {m.group(1): tuple(int(v) for v in m.group(2).split(","))
             for m in re.finditer(r'\[sub_resource type="AtlasTexture" id="([^"]+)"\][^\[]*?region = Rect2\(([^)]*)\)', text, re.S)}
    anims = re.findall(r'"frames": \[(.*?)\],\s*"loop": \w+,\s*"name": &"(\w+)"', text, re.S)
    for frames, name in anims:
        if name == "idle":
            ids = re.findall(r'SubResource\("([^"]+)"\)', frames)
            if ids and ids[0] in rects:
                return rects[ids[0]]
    return next(iter(rects.values()), None)


def main():
    os.makedirs(OUT, exist_ok=True)
    units = sorted(f[:-5] for f in os.listdir(os.path.join(PACK, "spriteframes", "units")) if f.endswith(".tres"))
    groups = {}
    for u in units:
        groups.setdefault(u.split("_")[0], []).append(u)
    for group, names in groups.items():
        if len(names) < 3:
            continue
        rows = (len(names) + COLS - 1) // COLS
        sheet = Image.new("RGB", (COLS * CELL, rows * (CELL + 14)), (28, 26, 34))
        d = ImageDraw.Draw(sheet)
        for k, name in enumerate(names):
            r = first_idle(os.path.join(PACK, "spriteframes", "units", name + ".tres"))
            png = os.path.join(PACK, "spritesheets", "units", name + ".png")
            if r is None or not os.path.exists(png):
                continue
            img = Image.open(png).convert("RGBA").crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
            x, y = (k % COLS) * CELL, (k // COLS) * (CELL + 14)
            img.thumbnail((CELL - 6, CELL - 6))
            sheet.paste(img, (x + (CELL - img.width) // 2, y + 2), img)
            label = name.split("_", 1)[1] if "_" in name else name
            d.text((x + 3, y + CELL - 2), label[:17], fill=(230, 220, 180))
        path = os.path.join(OUT, "%s.png" % group)
        sheet.save(path)
        print("Wrote", path, len(names), "units")


if __name__ == "__main__":
    main()
