#!/usr/bin/env python3
"""Generate the launcher icon (hooded thief + gold key on a dark vault)
as PNG mipmaps. Pure PIL drawing, no external assets."""
import math
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..")
SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def draw_icon(size):
    ss = 4  # supersample
    n = size * ss
    img = Image.new("RGB", (n, n), (11, 14, 26))
    d = ImageDraw.Draw(img, "RGBA")
    u = n / 100.0  # unit

    # Vault arch glow.
    for r in range(46, 0, -2):
        alpha = int(70 * (1 - r / 46))
        d.ellipse([(50 - r) * u, (54 - r) * u, (50 + r) * u, (54 + r) * u],
                  fill=(232, 184, 75, alpha))
    # Arch outline.
    d.arc([14 * u, 10 * u, 86 * u, 82 * u], 180, 360,
          fill=(232, 184, 75, 255), width=int(3 * u))
    d.line([14 * u, 46 * u, 14 * u, 92 * u], fill=(232, 184, 75, 255),
           width=int(3 * u))
    d.line([86 * u, 46 * u, 86 * u, 92 * u], fill=(232, 184, 75, 255),
           width=int(3 * u))
    # Floor line.
    d.rectangle([8 * u, 90 * u, 92 * u, 93 * u], fill=(154, 116, 34, 255))

    # Hood.
    d.ellipse([28 * u, 22 * u, 72 * u, 66 * u], fill=(30, 52, 72, 255))
    d.polygon([(36 * u, 30 * u), (22 * u, 16 * u), (44 * u, 22 * u)],
              fill=(30, 52, 72, 255))
    # Face.
    d.ellipse([37 * u, 32 * u, 63 * u, 58 * u], fill=(240, 200, 160, 255))
    # Mask band.
    d.rectangle([37 * u, 38 * u, 63 * u, 47 * u], fill=(20, 32, 47, 255))
    # Eyes.
    for ex in (45, 55):
        d.ellipse([(ex - 2.2) * u, 40.3 * u, (ex + 2.2) * u, 44.7 * u],
                  fill=(255, 255, 255, 255))
    # Scarf.
    d.polygon([(34 * u, 60 * u), (14 * u, 66 * u), (34 * u, 70 * u)],
              fill=(229, 72, 77, 255))
    # Cloak body.
    d.polygon([(32 * u, 90 * u), (38 * u, 62 * u), (62 * u, 62 * u),
               (68 * u, 90 * u)], fill=(39, 65, 86, 255))
    # Gold key in hand.
    kx, ky = 66 * u, 74 * u
    d.ellipse([kx - 7 * u, ky - 7 * u, kx + 7 * u, ky + 7 * u],
              outline=(255, 217, 119, 255), width=int(3.4 * u))
    d.line([kx + 5 * u, ky + 5 * u, kx + 16 * u, ky + 16 * u],
           fill=(255, 217, 119, 255), width=int(3.4 * u))
    d.line([kx + 12 * u, ky + 16 * u, kx + 16 * u, ky + 12 * u],
           fill=(255, 217, 119, 255), width=int(3 * u))
    d.line([kx + 16 * u, ky + 16 * u, kx + 20 * u, ky + 12 * u],
           fill=(255, 217, 119, 255), width=int(3 * u))
    # Coins.
    for cx, cy, r in [(24, 84, 4), (32, 87, 3)]:
        d.ellipse([(cx - r) * u, (cy - r) * u, (cx + r) * u, (cy + r) * u],
                  fill=(232, 184, 75, 255))
    return img.resize((size, size), Image.LANCZOS)


for folder, size in SIZES.items():
    path = os.path.join(ROOT, "android/app/src/main/res", folder,
                        "ic_launcher.png")
    draw_icon(size).save(path)
    print(path, size)
# A large copy for store / docs use.
draw_icon(512).save(os.path.join(ROOT, "assets", "icon_512.png"))
print("assets/icon_512.png 512")
