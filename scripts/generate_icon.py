#!/usr/bin/env python3
"""Generate Dayloop's 1024x1024 app icon using only the Python standard library.

The icon is a vibrant indigo-to-teal gradient with a soft orange glow, a bold
white loop ring, and an orange check mark. It is generated in CI because the
repository is pushed as text; the PNG itself is not stored in git.
"""

import math
import struct
import sys
import zlib
from pathlib import Path

SIZE = 1024


def clamp01(value):
    return max(0.0, min(1.0, value))


def smoothstep(edge0, edge1, value):
    t = clamp01((value - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def blend(base, color, alpha):
    return mix(base, color, clamp01(alpha))


def distance_to_segment(px, py, ax, ay, bx, by):
    dx = bx - ax
    dy = by - ay
    length_sq = dx * dx + dy * dy
    if length_sq == 0:
        return math.hypot(px - ax, py - ay)
    t = clamp01(((px - ax) * dx + (py - ay) * dy) / length_sq)
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def pixel(x, y):
    u = x / (SIZE - 1)
    v = y / (SIZE - 1)

    # Diagonal indigo -> violet -> teal gradient.
    indigo = (0.16, 0.13, 0.55)
    violet = (0.45, 0.22, 0.85)
    teal = (0.02, 0.62, 0.62)
    t = clamp01((u + v) / 2.0)
    if t < 0.5:
        color = mix(indigo, violet, t * 2.0)
    else:
        color = mix(violet, teal, (t - 0.5) * 2.0)

    # Soft orange glow, top right.
    glow_dist = math.hypot(x - 800, y - 190) / 620.0
    color = blend(color, (1.0, 0.48, 0.10), 0.42 * (1.0 - smoothstep(0.0, 1.0, glow_dist)))

    # Soft pink glow, bottom left.
    glow_dist = math.hypot(x - 150, y - 880) / 560.0
    color = blend(color, (0.96, 0.25, 0.55), 0.26 * (1.0 - smoothstep(0.0, 1.0, glow_dist)))

    # White loop ring with a gap at the top right, like an open loop.
    cx, cy = 512.0, 512.0
    radius = math.hypot(x - cx, y - cy)
    ring = 1.0 - smoothstep(58.0, 66.0, abs(radius - 300.0))
    angle = math.degrees(math.atan2(cy - y, x - cx))  # 0 = right, 90 = top
    gap = smoothstep(38.0, 52.0, angle) * (1.0 - smoothstep(78.0, 92.0, angle))
    ring *= 1.0 - gap
    # Rounded caps at the gap ends.
    for cap_angle in (45.0, 85.0):
        cap_x = cx + 300.0 * math.cos(math.radians(cap_angle))
        cap_y = cy - 300.0 * math.sin(math.radians(cap_angle))
        cap = 1.0 - smoothstep(58.0, 66.0, math.hypot(x - cap_x, y - cap_y))
        ring = max(ring, cap)
    color = blend(color, (1.0, 1.0, 1.0), ring)

    # Orange check mark inside the loop.
    check_dist = min(
        distance_to_segment(x, y, 380, 525, 478, 625),
        distance_to_segment(x, y, 478, 625, 665, 405),
    )
    check = 1.0 - smoothstep(42.0, 50.0, check_dist)
    # Slight shadow under the check for depth.
    shadow_dist = min(
        distance_to_segment(x, y, 380, 537, 478, 637),
        distance_to_segment(x, y, 478, 637, 665, 417),
    )
    shadow = (1.0 - smoothstep(42.0, 56.0, shadow_dist)) * 0.25
    color = blend(color, (0.05, 0.04, 0.20), shadow)
    color = blend(color, (1.0, 0.55, 0.08), check)

    return tuple(int(round(clamp01(c) * 255)) for c in color)


def write_png_pil(path):
    """Fast path when Pillow is available; draws the same icon with shapes."""
    from PIL import Image, ImageDraw, ImageFilter

    scale = 2
    size = SIZE * scale

    # Diagonal gradient from a small tile, smoothly upscaled.
    tile = Image.new("RGB", (256, 256))

    def gradient_pixel(x, y):
        u = x / 255.0
        v = y / 255.0
        indigo = (0.16, 0.13, 0.55)
        violet = (0.45, 0.22, 0.85)
        teal = (0.02, 0.62, 0.62)
        t = clamp01((u + v) / 2.0)
        color = mix(indigo, violet, t * 2.0) if t < 0.5 else mix(violet, teal, (t - 0.5) * 2.0)
        glow = 0.42 * (1.0 - smoothstep(0.0, 1.0, math.hypot(x - 200, y - 47) / 155.0))
        color = blend(color, (1.0, 0.48, 0.10), glow)
        glow = 0.26 * (1.0 - smoothstep(0.0, 1.0, math.hypot(x - 37, y - 220) / 140.0))
        color = blend(color, (0.96, 0.25, 0.55), glow)
        return tuple(int(round(clamp01(c) * 255)) for c in color)

    tile.putdata([gradient_pixel(x, y) for y in range(256) for x in range(256)])
    image = tile.resize((size, size), Image.BICUBIC)
    draw = ImageDraw.Draw(image, "RGBA")

    cx = cy = size // 2
    radius = 300 * scale
    ring_width = 124 * scale
    outer = radius + ring_width // 2
    bbox = [cx - outer, cy - outer, cx + outer, cy + outer]
    # Gap at the top right: PIL angles run clockwise from 3 o'clock.
    draw.arc(bbox, start=315, end=275, fill=(255, 255, 255, 255), width=ring_width)
    for cap_angle in (315, 275):
        cap_x = cx + radius * math.cos(math.radians(cap_angle))
        cap_y = cy + radius * math.sin(math.radians(cap_angle))
        r = ring_width // 2
        draw.ellipse([cap_x - r, cap_y - r, cap_x + r, cap_y + r], fill=(255, 255, 255, 255))

    check_points = [(380 * scale, 525 * scale), (478 * scale, 625 * scale), (665 * scale, 405 * scale)]
    shadow_points = [(x, y + 12 * scale) for x, y in check_points]
    draw.line(shadow_points, fill=(13, 10, 51, 64), width=92 * scale, joint="curve")
    draw.line(check_points, fill=(255, 140, 20, 255), width=92 * scale, joint="curve")
    for px, py in (check_points[0], check_points[2]):
        r = 46 * scale
        draw.ellipse([px - r, py - r, px + r, py + r], fill=(255, 140, 20, 255))

    image = image.resize((SIZE, SIZE), Image.LANCZOS)
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "PNG")


def write_png(path):
    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)  # filter: none
        for x in range(SIZE):
            raw.extend(pixel(x, y))

    def chunk(kind, data):
        return (
            struct.pack(">I", len(data))
            + kind
            + data
            + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
        )

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_bytes(png)


if __name__ == "__main__":
    output = sys.argv[1] if len(sys.argv) > 1 else (
        "Dayloop/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
    )
    try:
        write_png_pil(output)
    except ImportError:
        write_png(output)
    print(f"Wrote {output}")
