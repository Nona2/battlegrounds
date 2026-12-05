"""Brings the Open Duelyst creatures (CC0) that data/duelyst_map.json assigns to cards into the game:
copies each unit's sprite sheet to art/duelyst/<unit>.png and writes data/duelyst_frames.json with
its animation frames (idle / run / attack / death / hit: frame rects and speed), read by the View.
Only the units used are copied, so the web build stays small.

The pack lives outside the project (../battlegrounds_assets/open_duelyst/, downloaded from the
Godot Asset Store, "Open Duelyst Animated Sprites" by jordyfel); see tools/duelyst_sheets.py for
picture sheets to choose from.

A unit name can carry a recolour after a dash ("f5_gibblegup-gold": RECOLORS), for a card that borrows
another creature's art and shouldn't look identical to it: the sheet is copied recoloured under that name.

Usage, from the project folder:
    python tools/import_duelyst.py
"""
import json
import os
import re
import shutil

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PACK = os.path.join(ROOT, "..", "battlegrounds_assets", "open_duelyst", "duelyst_animated_sprites")
MAP = os.path.join(ROOT, "data", "duelyst_map.json")
ART = os.path.join(ROOT, "art", "duelyst")
FRAMES = os.path.join(ROOT, "data", "duelyst_frames.json")
ANIMS = ["idle", "run", "attack", "death", "hit", "caststart", "castloop", "castend", "cast"]


## Recolours: name -> (hue in degrees, saturation floor). Every coloured pixel gets that hue, keeping
## its brightness; greys and the dark outlines stay as they are.
RECOLORS = {
    "gold": (44, 0.55), "crimson": (355, 0.6), "violet": (275, 0.5), "teal": (175, 0.5),
    "ice": (200, 0.35), "emerald": (135, 0.5), "rose": (330, 0.5), "amber": (28, 0.6),
}


def recolor(src, dst, name):
    import numpy as np
    from PIL import Image
    hue, floor = RECOLORS[name]
    im = Image.open(src).convert("RGBA")
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb = a[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    coloured = (sat > 0.15) & (mx > 0.12)
    s2 = np.clip(np.maximum(sat, floor), 0, 1)
    v = mx
    h = hue / 60.0
    i = int(h) % 6
    f = h - int(h)
    p, q, t = v * (1 - s2), v * (1 - s2 * f), v * (1 - s2 * (1 - f))
    r, g, b = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][i]
    out = rgb.copy()
    for k, ch in enumerate((r, g, b)):
        out[..., k] = np.where(coloured, ch, rgb[..., k])
    a[..., :3] = out
    Image.fromarray((a * 255).round().astype(np.uint8), "RGBA").save(dst)


def read_frames(tres_path, anims=ANIMS):
    """{anim: {"fps": speed, "rects": [[x, y, w, h], ...]}} from a SpriteFrames .tres."""
    text = open(tres_path, encoding="utf-8").read()
    rects = {m.group(1): [int(v) for v in m.group(2).split(",")]
             for m in re.finditer(r'\[sub_resource type="AtlasTexture" id="([^"]+)"\][^\[]*?region = Rect2\(([^)]*)\)', text, re.S)}
    out = {}
    for m in re.finditer(r'\{\s*"frames": \[(.*?)\],\s*"loop": \w+,\s*"name": &"(\w+)",\s*"speed": ([0-9.]+)', text, re.S):
        frames, name, speed = m.group(1), m.group(2), float(m.group(3))
        if anims is None or name in anims:
            ids = re.findall(r'SubResource\("([^"]+)"\)', frames)
            out[name] = {"fps": speed, "rects": [rects[i] for i in ids if i in rects]}
    return out


CARDS = os.path.join(ROOT, "data", "duelyst_cards.json")
SIMPLE = re.compile(r"\b(Provoke|Flying|Rush|Forcefield|Ranged|Celerity|Rebirth|Grow)\b[ :+0-9/.,]*")


def duelyst_units():
    """Sprites the Duelyst mode needs: its simple units (as Data.duelyst_simple picks them) and the
    generals (the ready-made casters)."""
    if not os.path.exists(CARDS):
        return set()
    out = set()
    for e in json.load(open(CARDS, encoding="utf-8")):
        if not e.get("sprite") or not e.get("official") or e.get("faction") not in ("Lyonar", "Songhai", "Vetruvian", "Abyssian", "Magmar", "Vanar", "Neutral"):
            continue
        if e.get("general") or e.get("playable"):
            out.add(e["sprite"])
    # The tokens their effects summon.
    for e in json.load(open(CARDS, encoding="utf-8")):
        effs = e.get("spell", []) + e.get("artifact", {}).get("on_hit", [])
        if e.get("sentinel_token", {}).get("sprite"):
            out.add(e["sentinel_token"]["sprite"])
        for key in ("og", "dw", "start", "end", "surge", "bond", "on_spell", "ally", "on_fight", "on_heal", "on_hurt",
                    "deathwatch", "every_turn", "reveal", "on_enemy_spell"):
            effs = effs + e.get(key, [])
        for key in ("on_kill", "every_turn", "on_heal", "on_break"):
            effs = effs + e.get("artifact", {}).get(key, [])
        while effs:
            eff = effs.pop()
            for sub in ("then", "effects", "token_fight", "token_dw", "token_every"):
                effs = effs + eff.get(sub, [])
            if eff.get("do") in ("summon", "egg", "transform", "thump", "star_fury", "transform_stolen", "unbirth") and eff.get("sprite"):
                out.add(eff["sprite"])
    out.add("f5_egg")  # Rebirth's Egg (Data.EGG_ID).
    return out


def duelyst_fx():
    """The fx animations the Duelyst spells use."""
    if not os.path.exists(CARDS):
        return set()
    return {e["spell_fx"] for e in json.load(open(CARDS, encoding="utf-8")) if e.get("spell_fx")}


def main():
    mapping = {k: v for k, v in json.load(open(MAP, encoding="utf-8")).items() if not k.startswith("_")}
    wanted = set(mapping.values()) | duelyst_units()
    os.makedirs(ART, exist_ok=True)
    units = {}
    for unit in sorted(wanted):
        base, _, tint = unit.partition("-")
        tres = os.path.join(PACK, "spriteframes", "units", base + ".tres")
        png = os.path.join(PACK, "spritesheets", "units", base + ".png")
        if not os.path.exists(tres) or not os.path.exists(png) or (tint and tint not in RECOLORS):
            print("  missing unit: %s" % unit)
            continue
        if tint:
            recolor(png, os.path.join(ART, unit + ".png"), tint)
        else:
            shutil.copyfile(png, os.path.join(ART, unit + ".png"))
        units[unit] = read_frames(tres)
    # Spell animations (one per spell, data/duelyst_cards.json "spell_fx"): the first animation in
    # each fx file, sheets in art/duelyst/fx/.
    fx = {}
    fx_art = os.path.join(ART, "fx")
    os.makedirs(fx_art, exist_ok=True)
    for name in sorted(duelyst_fx()):
        tres = os.path.join(PACK, "spriteframes", "fx", name + ".tres")
        png = os.path.join(PACK, "spritesheets", "fx", name + ".png")
        if not os.path.exists(tres) or not os.path.exists(png):
            print("  missing fx: %s" % name)
            continue
        anims = read_frames(tres, None)
        if not anims:
            continue
        shutil.copyfile(png, os.path.join(fx_art, name + ".png"))
        fx[name] = list(anims.values())[0]
    for f in os.listdir(fx_art):
        if f.endswith(".png") and f[:-4] not in fx:
            os.remove(os.path.join(fx_art, f))
    out = {"cards": {c: u for c, u in mapping.items() if u in units}, "units": units, "fx": fx}
    with open(FRAMES, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, separators=(",", ":"))
        f.write("\n")
    # Units no longer used: their sheets go.
    for f in os.listdir(ART):
        if f.endswith(".png") and f[:-4] not in units:
            os.remove(os.path.join(ART, f))
            if os.path.exists(os.path.join(ART, f + ".import")):
                os.remove(os.path.join(ART, f + ".import"))
    print("Wrote %s (%d cards, %d units, %d spell fx)" % (os.path.relpath(FRAMES, ROOT), len(out["cards"]), len(units), len(fx)))


if __name__ == "__main__":
    main()
