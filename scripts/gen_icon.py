#!/usr/bin/env python3
"""
Generates the app icon and the launch background colourset.

No Pillow on this machine, so the PNG is written by hand with zlib + struct.
That is ~40 lines and removes a build-time dependency entirely.

Icon: dark rounded-square field, a lime "fruit" made of stacked arcs, and a
cyan seed dot. Reads at 40 px because it is one shape plus one accent.

Run:  python3 scripts/gen_icon.py
"""
from __future__ import annotations

import math
import pathlib
import struct
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
ICONSET = ROOT / "ShosFruits/Resources/Assets.xcassets/AppIcon.appiconset"
COLORSETS = ROOT / "ShosFruits/Resources/Assets.xcassets"

SIZE = 1024

BG_TOP = (0x14, 0x1A, 0x21)
BG_BOTTOM = (0x0A, 0x0D, 0x11)
LIME = (0xB6, 0xF0, 0x9C)
CYAN = (0x7F, 0xD1, 0xE8)
DEEP = (0x2F, 0x6B, 0x5A)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def blend(base, top, alpha):
    return tuple(int(round(base[i] * (1 - alpha) + top[i] * alpha)) for i in range(3))


def smoothstep(edge0, edge1, x):
    if edge1 == edge0:
        return 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3 - 2 * t)


def pixel(x: int, y: int) -> tuple[int, int, int]:
    nx = x / SIZE
    ny = y / SIZE

    # Background: vertical gradient with a soft radial lift behind the fruit.
    color = lerp(BG_TOP, BG_BOTTOM, ny)
    dx, dy = nx - 0.5, ny - 0.48
    glow = max(0.0, 1.0 - math.hypot(dx, dy) / 0.60)
    color = blend(color, DEEP, 0.45 * glow * glow)

    # --- fruit body: circle with one bite taken out of the right edge ---------
    cx, cy, r = 0.478, 0.560, 0.238
    d = math.hypot(nx - cx, ny - cy)

    # Bite is a circle whose centre sits just outside the body, so it carves a
    # crescent instead of punching a hole in the middle.
    bite_r = 0.098
    bite_d = math.hypot(nx - 0.735, ny - 0.470)

    body_mask = smoothstep(r + 0.004, r - 0.004, d)
    if body_mask > 0:
        bite = smoothstep(bite_r + 0.004, bite_r - 0.004, bite_d)
        alpha = body_mask * (1.0 - bite)
        sheen = lerp(LIME, (0xFF, 0xFF, 0xFF),
                     0.20 * max(0.0, 1.0 - (ny - 0.30) / 0.46))
        color = blend(color, sheen, alpha * 0.97)

    # Inner ring, drawn only where the body exists so it follows the bite.
    ring_alpha = smoothstep(0.011, 0.0, abs(d - (r - 0.030))) * body_mask
    ring_alpha *= 1.0 - smoothstep(bite_r + 0.004, bite_r - 0.004, bite_d)
    if ring_alpha > 0:
        color = blend(color, LIME, ring_alpha * 0.28)

    # --- seed ---------------------------------------------------------------
    seed = math.hypot(nx - 0.478, ny - 0.585)
    seed_alpha = smoothstep(0.050, 0.038, seed) * body_mask
    if seed_alpha > 0:
        color = blend(color, CYAN, seed_alpha)

    # --- stem: thick segment anchored *inside* the body so it cannot detach ---
    # Distance from a point to a segment, the standard way to rasterise a stroke.
    def seg_dist(px, py, ax, ay, bx, by):
        abx, aby = bx - ax, by - ay
        apx, apy = px - ax, py - ay
        denom = abx * abx + aby * aby
        t = 0.0 if denom == 0 else max(0.0, min(1.0, (apx * abx + apy * aby) / denom))
        return math.hypot(px - (ax + abx * t), py - (ay + aby * t))

    stem_w = 0.0085
    stem_d = seg_dist(nx, ny, 0.545, 0.330, 0.640, 0.222)
    stem_alpha = smoothstep(stem_w + 0.003, stem_w - 0.003, stem_d)
    if stem_alpha > 0:
        color = blend(color, LIME, stem_alpha * 0.92)

    # --- leaf: rotated ellipse overlapping the stem tip -----------------------
    lx, ly = nx - 0.680, ny - 0.212
    ca, sa = math.cos(math.radians(-24)), math.sin(math.radians(-24))
    rx = lx * ca + ly * sa
    ry = -lx * sa + ly * ca
    leaf = (rx / 0.098) ** 2 + (ry / 0.039) ** 2
    leaf_alpha = smoothstep(1.10, 0.94, leaf)
    if leaf_alpha > 0:
        color = blend(color, LIME, leaf_alpha * 0.90)

    return color


def write_png(path: pathlib.Path, rows: list[list[tuple[int, int, int]]]) -> None:
    height = len(rows)
    width = len(rows[0])

    raw = bytearray()
    for row in rows:
        raw.append(0)  # filter type: none
        for r, g, b in row:
            raw += bytes((r, g, b))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + chunk(b"IEND", b"")
    )
    path.write_bytes(png)


def write_colorset(name: str, hex_value: int) -> None:
    folder = COLORSETS / f"{name}.colorset"
    folder.mkdir(parents=True, exist_ok=True)
    r = ((hex_value >> 16) & 0xFF) / 255
    g = ((hex_value >> 8) & 0xFF) / 255
    b = (hex_value & 0xFF) / 255
    (folder / "Contents.json").write_text(
        "{\n"
        '  "colors" : [\n'
        "    {\n"
        '      "color" : {\n'
        '        "color-space" : "srgb",\n'
        '        "components" : {\n'
        f'          "alpha" : "1.000",\n'
        f'          "blue" : "{b:.3f}",\n'
        f'          "green" : "{g:.3f}",\n'
        f'          "red" : "{r:.3f}"\n'
        "        }\n"
        "      },\n"
        '      "idiom" : "universal"\n'
        "    }\n"
        "  ],\n"
        '  "info" : {\n'
        '    "author" : "xcode",\n'
        '    "version" : 1\n'
        "  }\n"
        "}\n"
    )


def main() -> None:
    ICONSET.mkdir(parents=True, exist_ok=True)

    rows: list[list[tuple[int, int, int]]] = []
    for y in range(SIZE):
        rows.append([pixel(x, y) for x in range(SIZE)])

    icon = ICONSET / "AppIcon-1024.png"
    write_png(icon, rows)
    print("wrote", icon, f"{icon.stat().st_size / 1024:.1f} KiB")

    # Xcode 15 single-size icon manifest: the 1024 asset is enough for iOS 17.
    (ICONSET / "Contents.json").write_text(
        "{\n"
        '  "images" : [\n'
        "    {\n"
        '      "filename" : "AppIcon-1024.png",\n'
        '      "idiom" : "universal",\n'
        '      "platform" : "ios",\n'
        '      "size" : "1024x1024"\n'
        "    }\n"
        "  ],\n"
        '  "info" : {\n'
        '    "author" : "xcode",\n'
        '    "version" : 1\n'
        "  }\n"
        "}\n"
    )

    write_colorset("LaunchBackground", 0x0B0E12)
    write_colorset("WidgetBackground", 0x0C1014)
    print("wrote coloursets and icon manifest")


if __name__ == "__main__":
    main()
