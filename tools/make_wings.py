"""Draws art/fx/wing.png: one feathered wing (the right one; the game mirrors it for the left),
white with soft grey shading so the game can tint it. Re-run to change the shape.

Usage, from the project folder:
    python tools/make_wings.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
OUT = os.path.join(ROOT, "art", "fx", "wing.png")
W, H = 128, 96
S = 4  # Drawn 4x larger, then scaled down for smooth edges.


def feather(d, root, ang_deg, length, width, shade):
    ang = math.radians(ang_deg)
    ux, uy = math.cos(ang), math.sin(ang)
    px, py = -uy, ux
    tip = (root[0] + ux * length, root[1] + uy * length)
    pts = [
        (root[0] + px * width * 0.25, root[1] + py * width * 0.25),
        (root[0] + ux * length * 0.55 + px * width * 0.5, root[1] + uy * length * 0.55 + py * width * 0.5),
        (root[0] + ux * length * 0.9 + px * width * 0.3, root[1] + uy * length * 0.9 + py * width * 0.3),
        tip,
        (root[0] + ux * length * 0.85 - px * width * 0.35, root[1] + uy * length * 0.85 - py * width * 0.35),
        (root[0] + ux * length * 0.5 - px * width * 0.45, root[1] + uy * length * 0.5 - py * width * 0.45),
        (root[0] - px * width * 0.25, root[1] - py * width * 0.25),
    ]
    d.polygon(pts, fill=(shade, shade, shade + 4, 255), outline=(110, 110, 125, 255))
    d.line([root, (root[0] + ux * length * 0.85, root[1] + uy * length * 0.85)], fill=(165, 165, 178, 255), width=S)


def main():
    img = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # The arm: from the shoulder (left, low) up and out to the wrist; flight feathers hang off it.
    shoulder = (10 * S, 70 * S)
    wrist = (70 * S, 22 * S)
    # Primary feathers from the wrist, sweeping back (the outermost longest).
    for n in range(6):
        k = n / 5
        feather(d, (wrist[0] - n * 2 * S, wrist[1] + n * 3 * S), -30 + k * 55, (58 - k * 18) * S, 12 * S, int(205 + 40 * k))
    # Secondary feathers along the arm, pointing back and down.
    for n in range(6):
        k = n / 5
        x = wrist[0] + (shoulder[0] - wrist[0]) * (0.15 + 0.75 * k)
        y = wrist[1] + (shoulder[1] - wrist[1]) * (0.15 + 0.75 * k)
        feather(d, (x, y), 40 + k * 25, (42 - k * 14) * S, 13 * S, int(215 + 35 * k))
    # The arm itself: a soft covert band over the feather roots.
    d.line([shoulder, wrist], fill=(248, 248, 252, 255), width=14 * S)
    d.line([shoulder, wrist], fill=(150, 150, 165, 255), width=S)
    for n in range(5):
        k = (n + 0.5) / 5
        x = shoulder[0] + (wrist[0] - shoulder[0]) * k
        y = shoulder[1] + (wrist[1] - shoulder[1]) * k
        d.arc([x - 7 * S, y - 2 * S, x + 7 * S, y + 10 * S], 20, 160, fill=(175, 175, 188, 255), width=S)
    img = img.filter(ImageFilter.GaussianBlur(S * 0.35)).resize((W, H), Image.Resampling.LANCZOS)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT)
    print("Wrote", OUT)


if __name__ == "__main__":
    main()
