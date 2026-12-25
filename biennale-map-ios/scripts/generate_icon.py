#!/usr/bin/env python3
"""Generate the full iPhone icon set for Biennale Map.

The mark is the app in miniature: an ember map pin with a paper centre,
sitting on warm paper with faint contour rings, like a printed venue map.
Every size in AppIcon.appiconset/Contents.json is written, because a lone
1024 entry produces no home-screen icon. PNGs are generated in CI and are
not stored in git.
"""

import math
import struct
import sys
import zlib
from pathlib import Path

SIZE = 1024
PAPER = (250, 246, 238)
HAIRLINE = (227, 217, 200)
INK = (33, 29, 22)
EMBER = (217, 79, 38)

ICON_SET = {
    "AppIcon-20@2x.png": 40,
    "AppIcon-20@3x.png": 60,
    "AppIcon-29@2x.png": 58,
    "AppIcon-29@3x.png": 87,
    "AppIcon-40@2x.png": 80,
    "AppIcon-40@3x.png": 120,
    "AppIcon-60@2x.png": 120,
    "AppIcon-60@3x.png": 180,
    "AppIcon-1024.png": 1024,
}

# Pin geometry in master coordinates.
HEAD = (512.0, 425.0)
HEAD_R = 195.0
TAIL = (512.0, 845.0)
TAIL_HALF_WIDTH = 150.0
TAIL_TOP_Y = 545.0
INNER_R = 80.0


def render_pil():
    """Fast path with Pillow, drawn at 2x and downscaled for clean edges."""
    from PIL import Image, ImageDraw

    s = 2
    size = SIZE * s
    image = Image.new("RGB", (size, size), PAPER)
    draw = ImageDraw.Draw(image, "RGBA")

    # Contour rings around the pin, like a printed map.
    cx, cy = HEAD[0] * s, 500 * s
    for radius in (300, 400, 500, 610):
        r = radius * s
        draw.ellipse([cx - r, cy - r * 0.82, cx + r, cy + r * 0.82],
                     outline=HAIRLINE + (255,), width=5 * s)

    # Pin tail, then head, then the paper centre.
    draw.polygon(
        [(512 - TAIL_HALF_WIDTH) * s, TAIL_TOP_Y * s,
         (512 + TAIL_HALF_WIDTH) * s, TAIL_TOP_Y * s,
         TAIL[0] * s, TAIL[1] * s],
        fill=EMBER + (255,),
    )
    hx, hy, hr = HEAD[0] * s, HEAD[1] * s, HEAD_R * s
    draw.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=EMBER + (255,))
    ir = INNER_R * s
    draw.ellipse([hx - ir, hy - ir, hx + ir, hy + ir], fill=PAPER + (255,))
    # Small ink dot at the very centre, the "you are here" point.
    dr = 26 * s
    draw.ellipse([hx - dr, hy - dr, hx + dr, hy + dr], fill=INK + (255,))
    return image


def _in_triangle(px, py):
    ax, ay = 512 - TAIL_HALF_WIDTH, TAIL_TOP_Y
    bx, by = 512 + TAIL_HALF_WIDTH, TAIL_TOP_Y
    cx, cy = TAIL

    def sign(x1, y1, x2, y2, x3, y3):
        return (x1 - x3) * (y2 - y3) - (x2 - x3) * (y1 - y3)

    d1 = sign(px, py, ax, ay, bx, by)
    d2 = sign(px, py, bx, by, cx, cy)
    d3 = sign(px, py, cx, cy, ax, ay)
    has_neg = (d1 < 0) or (d2 < 0) or (d3 < 0)
    has_pos = (d1 > 0) or (d2 > 0) or (d3 > 0)
    return not (has_neg and has_pos)


def _pixel(x, y):
    color = PAPER
    # Contour rings (elliptical, matching the PIL path).
    dx = x - HEAD[0]
    dy = (y - 500) / 0.82
    dist = math.hypot(dx, dy)
    for radius in (300, 400, 500, 610):
        if abs(dist - radius) < 3:
            color = HAIRLINE
    head_dist = math.hypot(x - HEAD[0], y - HEAD[1])
    if head_dist <= HEAD_R or _in_triangle(x, y):
        color = EMBER
    if head_dist <= INNER_R:
        color = PAPER
    if head_dist <= 26:
        color = INK
    return color


def write_png(path, size):
    """Dependency-free fallback renderer with supersampling."""
    samples = 3 if size < SIZE else 2
    raw = bytearray()
    for y in range(size):
        raw.append(0)
        for x in range(size):
            totals = [0, 0, 0]
            for sy in range(samples):
                for sx in range(samples):
                    px = (x + (sx + 0.5) / samples) * SIZE / size
                    py = (y + (sy + 0.5) / samples) * SIZE / size
                    r, g, b = _pixel(px, py)
                    totals[0] += r
                    totals[1] += g
                    totals[2] += b
            count = samples * samples
            raw.extend(round(t / count) for t in totals)

    def chunk(kind, data):
        return (
            struct.pack(">I", len(data))
            + kind
            + data
            + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
        )

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    Path(path).write_bytes(png)


if __name__ == "__main__":
    output = Path(sys.argv[1] if len(sys.argv) > 1 else
                  "BiennaleMap/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
    directory = output.parent
    directory.mkdir(parents=True, exist_ok=True)
    try:
        from PIL import Image

        master = render_pil()
        for filename, size in ICON_SET.items():
            master.resize((size, size), Image.LANCZOS).save(directory / filename, "PNG")
    except Exception:
        for filename, size in ICON_SET.items():
            write_png(directory / filename, size)
    for filename, size in ICON_SET.items():
        print(f"Wrote {directory / filename} ({size}x{size})")
