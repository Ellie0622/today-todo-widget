#!/usr/bin/env python3
"""Generate the Today app icon (1024px master + iconset)."""
from __future__ import annotations

import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

S = 2  # supersample factor
FULL = 1024 * S
OUT = sys.argv[1] if len(sys.argv) > 1 else "build"


def rounded_mask(size: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return mask


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def make_gradient(size: int, top: tuple[int, int, int], bottom: tuple[int, int, int],
                  top_right: tuple[int, int, int] | None = None) -> Image.Image:
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x * 0.35 + y * 0.65) / size
            r = lerp(top[0], bottom[0], t)
            g = lerp(top[1], bottom[1], t)
            b = lerp(top[2], bottom[2], t)
            if top_right is not None:
                # radial warm glow in the upper-right corner
                d = math.hypot((x - size * 0.84) / size, (y - size * 0.15) / size)
                w = max(0.0, 1.0 - d / 0.72) ** 2 * 0.42
                r = lerp(r, top_right[0], w)
                g = lerp(g, top_right[1], w)
                b = lerp(b, top_right[2], w)
            px[x, y] = (int(r), int(g), int(b))
    return img


# Canvas with the classic macOS-style margin.
canvas = Image.new("RGBA", (FULL, FULL), (0, 0, 0, 0))

margin = 88 * S
side = FULL - 2 * margin
radius = int(side * 0.225)
body_mask = rounded_mask(side, radius)

# Drop shadow under the squircle.
shadow = Image.new("RGBA", (FULL, FULL), (0, 0, 0, 0))
shadow_alpha = Image.new("L", (FULL, FULL), 0)
shadow_alpha.paste(body_mask, (margin, margin + 18 * S))
shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(22 * S))
shadow.putalpha(shadow_alpha.point(lambda v: int(v * 0.55)))
canvas.alpha_composite(shadow)

# Dark teal glass body.
body = make_gradient(side, top=(26, 50, 44), bottom=(8, 20, 18), top_right=(74, 132, 82)).convert("RGBA")
body.putalpha(body_mask)
canvas.alpha_composite(body, (margin, margin))

# Subtle bevel stroke.
bevel = Image.new("RGBA", (FULL, FULL), (0, 0, 0, 0))
bd = ImageDraw.Draw(bevel)
bd.rounded_rectangle(
    (margin, margin, margin + side - 1, margin + side - 1),
    radius=radius,
    outline=(255, 255, 255, 42),
    width=2 * S,
)
canvas.alpha_composite(bevel)

# Green check tile.
tile = 430 * S
tx = (FULL - tile) // 2
ty = (FULL - tile) // 2 - 4 * S
tile_radius = 104 * S

tile_shadow_alpha = Image.new("L", (FULL, FULL), 0)
ImageDraw.Draw(tile_shadow_alpha).rounded_rectangle(
    (tx, ty + 16 * S, tx + tile, ty + tile + 16 * S), radius=tile_radius, fill=150
)
tile_shadow_alpha = tile_shadow_alpha.filter(ImageFilter.GaussianBlur(24 * S))
tile_shadow = Image.new("RGBA", (FULL, FULL), (0, 0, 0, 0))
tile_shadow.putalpha(tile_shadow_alpha.point(lambda v: int(v * 0.55)))
canvas.alpha_composite(tile_shadow)

tile_mask = rounded_mask(tile, tile_radius)
tile_img = make_gradient(tile, top=(126, 245, 106), bottom=(44, 176, 68)).convert("RGBA")
tile_img.putalpha(tile_mask)
canvas.alpha_composite(tile_img, (tx, ty))

# White checkmark with rounded caps.
check = ImageDraw.Draw(canvas)
p1 = (tx + tile * 0.25, ty + tile * 0.53)
p2 = (tx + tile * 0.43, ty + tile * 0.71)
p3 = (tx + tile * 0.76, ty + tile * 0.35)
width = int(64 * S)
check.line([p1, p2, p3], fill=(250, 255, 248, 255), width=width, joint="curve")
for p in (p1, p2, p3):
    r = width // 2
    check.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=(250, 255, 248, 255))

# Inner rim on the tile.
rim = Image.new("RGBA", (FULL, FULL), (0, 0, 0, 0))
rd = ImageDraw.Draw(rim)
rd.rounded_rectangle(
    (tx + S, ty + S, tx + tile - S, ty + tile - S),
    radius=tile_radius - S,
    outline=(255, 255, 255, 52),
    width=2 * S,
)
canvas.alpha_composite(rim)

# Downsample and save master.
master = canvas.resize((1024, 1024), Image.LANCZOS)
os.makedirs(OUT, exist_ok=True)
master.save(os.path.join(OUT, "icon_1024.png"))

iconset = os.path.join(OUT, "AppIcon.iconset")
os.makedirs(iconset, exist_ok=True)
for size in (16, 32, 64, 128, 256, 512, 1024):
    img = master.resize((size, size), Image.LANCZOS)
    if size in (32, 128, 256, 512, 1024):
        img.save(os.path.join(iconset, f"icon_{size // 2}x{size // 2}@2x.png"))
    if size in (16, 32, 128, 256, 512):
        img.save(os.path.join(iconset, f"icon_{size}x{size}.png"))

print("wrote", os.path.join(OUT, "icon_1024.png"))
