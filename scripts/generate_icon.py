#!/usr/bin/env python3
"""Generate Dayloop's full iPhone app icon set.

The icon is the app in miniature: warm paper with a faint dot grid, an ink
loop ring with a gap, and an ember check mark. Icons are generated in CI
because the repository is pushed as text; the PNGs are not stored in git.

Every size listed in AppIcon.appiconset/Contents.json is written next to the
1024 marketing icon: a single 1024 entry with idiom "iphone" is not a valid
slot and produces no home-screen icon at all, so the full set is generated.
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
    # Warm paper, slightly deeper toward the bottom edge.
    paper_top = (0.980, 0.965, 0.933)   # #FAF6EE
    paper_bottom = (0.949, 0.914, 0.855)
    color = mix(paper_top, paper_bottom, clamp01(y / (SIZE - 1)))

    # Faint dot grid, like the notebook page in the app.
    spacing = 64
    nearest_x = round(x / spacing) * spacing
    nearest_y = round(y / spacing) * spacing
    dot_dist = math.hypot(x - nearest_x, y - nearest_y)
    dot = (1.0 - smoothstep(2.5, 4.5, dot_dist)) * 0.5
    color = blend(color, (0.890, 0.851, 0.784), dot)  # hairline #E3D9C8

    # Very soft warm glow behind the loop, barely there.
    glow_dist = math.hypot(x - 512, y - 470) / 560.0
    color = blend(color, (0.851, 0.310, 0.149), 0.07 * (1.0 - smoothstep(0.0, 1.0, glow_dist)))

    # Ink loop ring with a gap at the top right, like an open loop.
    ink = (0.129, 0.114, 0.086)  # #211D16
    cx, cy = 512.0, 512.0
    radius = math.hypot(x - cx, y - cy)
    ring = 1.0 - smoothstep(52.0, 60.0, abs(radius - 300.0))
    angle = math.degrees(math.atan2(cy - y, x - cx))  # 0 = right, 90 = top
    gap = smoothstep(38.0, 52.0, angle) * (1.0 - smoothstep(78.0, 92.0, angle))
    ring *= 1.0 - gap
    # Rounded caps at the gap ends.
    for cap_angle in (45.0, 85.0):
        cap_x = cx + 300.0 * math.cos(math.radians(cap_angle))
        cap_y = cy - 300.0 * math.sin(math.radians(cap_angle))
        cap = 1.0 - smoothstep(52.0, 60.0, math.hypot(x - cap_x, y - cap_y))
        ring = max(ring, cap)
    color = blend(color, ink, ring)

    # Ember check mark inside the loop.
    ember = (0.851, 0.310, 0.149)  # #D94F26
    check_dist = min(
        distance_to_segment(x, y, 380, 525, 478, 625),
        distance_to_segment(x, y, 478, 625, 665, 405),
    )
    check = 1.0 - smoothstep(38.0, 46.0, check_dist)
    color = blend(color, ember, check)

    return tuple(int(round(clamp01(c) * 255)) for c in color)


def render_master_pil():
    """Fast path when Pillow is available; draws the icon at 2x master size."""
    from PIL import Image, ImageDraw

    scale = 2
    size = SIZE * scale
    paper = (250, 246, 238)      # #FAF6EE
    hairline = (227, 217, 200)   # #E3D9C8
    ink = (33, 29, 22)           # #211D16
    ember = (217, 79, 38)        # #D94F26

    image = Image.new("RGB", (size, size), paper)
    draw = ImageDraw.Draw(image, "RGBA")

    # Faint dot grid.
    spacing = 64 * scale
    dot_r = 3 * scale
    for gx in range(spacing, size, spacing):
        for gy in range(spacing, size, spacing):
            draw.ellipse(
                [gx - dot_r, gy - dot_r, gx + dot_r, gy + dot_r],
                fill=hairline + (140,),
            )

    # Ink loop ring with a gap at the top right: PIL angles run clockwise
    # from 3 o'clock.
    cx = cy = size // 2
    radius = 300 * scale
    ring_width = 112 * scale
    outer = radius + ring_width // 2
    bbox = [cx - outer, cy - outer, cx + outer, cy + outer]
    draw.arc(bbox, start=315, end=275, fill=ink + (255,), width=ring_width)
    for cap_angle in (315, 275):
        cap_x = cx + radius * math.cos(math.radians(cap_angle))
        cap_y = cy + radius * math.sin(math.radians(cap_angle))
        r = ring_width // 2
        draw.ellipse([cap_x - r, cap_y - r, cap_x + r, cap_y + r], fill=ink + (255,))

    # Ember check mark.
    check_points = [(380 * scale, 525 * scale), (478 * scale, 625 * scale), (665 * scale, 405 * scale)]
    draw.line(check_points, fill=ember + (255,), width=84 * scale, joint="curve")
    for px, py in (check_points[0], check_points[2]):
        r = 42 * scale
        draw.ellipse([px - r, py - r, px + r, py + r], fill=ember + (255,))

    return image


def write_png(path, size=SIZE):
    raw = bytearray()
    samples = 3 if size < SIZE else 1
    for y in range(size):
        raw.append(0)  # filter: none
        for x in range(size):
            totals = [0, 0, 0]
            for sy in range(samples):
                for sx in range(samples):
                    px = (x + (sx + 0.5) / samples) * SIZE / size
                    py = (y + (sy + 0.5) / samples) * SIZE / size
                    r, g, b = pixel(px, py)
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
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_bytes(png)


# filename -> pixel size, matching AppIcon.appiconset/Contents.json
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


if __name__ == "__main__":
    output = Path(sys.argv[1] if len(sys.argv) > 1 else (
        "Dayloop/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
    ))
    directory = output.parent
    directory.mkdir(parents=True, exist_ok=True)
    try:
        from PIL import Image

        master = render_master_pil()
        for filename, size in ICON_SET.items():
            master.resize((size, size), Image.LANCZOS).save(directory / filename, "PNG")
    except Exception:
        for filename, size in ICON_SET.items():
            write_png(directory / filename, size)
    for filename, size in ICON_SET.items():
        print(f"Wrote {directory / filename} ({size}x{size})")
