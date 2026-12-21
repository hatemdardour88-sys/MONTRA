#!/usr/bin/env python3
"""Generate MONTRA's branded iOS App Store icon set using only macOS/Python tools."""

from __future__ import annotations

import json
import math
import struct
import subprocess
import tempfile
import zlib
from pathlib import Path

SIZE = 1024
BG_TOP = (48, 35, 28)
BG_BOTTOM = (31, 23, 19)
CREAM = (246, 235, 216)
GOLD = (202, 158, 96)


def png_chunk(kind: bytes, data: bytes) -> bytes:
    return (
        struct.pack(">I", len(data))
        + kind
        + data
        + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    )


def segment_distance(px: float, py: float, a: tuple[float, float], b: tuple[float, float]) -> float:
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    length_sq = dx * dx + dy * dy
    if length_sq == 0:
        return math.hypot(px - ax, py - ay)
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / length_sq))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def blend(base: tuple[int, int, int], over: tuple[int, int, int], alpha: float) -> tuple[int, int, int]:
    alpha = max(0.0, min(1.0, alpha))
    return tuple(round(base[i] * (1.0 - alpha) + over[i] * alpha) for i in range(3))


def make_master_png(path: Path) -> None:
    points = [(300.0, 700.0), (300.0, 330.0), (512.0, 555.0), (724.0, 330.0), (724.0, 700.0)]
    segments = list(zip(points, points[1:]))
    half_stroke = 39.0
    rows = bytearray()

    for y in range(SIZE):
        t = y / (SIZE - 1)
        bg = tuple(round(BG_TOP[i] * (1.0 - t) + BG_BOTTOM[i] * t) for i in range(3))
        for x in range(SIZE):
            pixel = bg
            d = min(segment_distance(x + 0.5, y + 0.5, a, b) for a, b in segments)
            alpha = max(0.0, min(1.0, half_stroke + 0.9 - d))
            if alpha:
                pixel = blend(pixel, CREAM, alpha)

            dot_d = math.hypot(x + 0.5 - 790.0, y + 0.5 - 265.0)
            dot_alpha = max(0.0, min(1.0, 24.0 + 0.9 - dot_d))
            if dot_alpha:
                pixel = blend(pixel, GOLD, dot_alpha)

            line_d = segment_distance(x + 0.5, y + 0.5, (414.0, 778.0), (610.0, 778.0))
            line_alpha = max(0.0, min(1.0, 5.5 + 0.9 - line_d))
            if line_alpha:
                pixel = blend(pixel, GOLD, line_alpha)

            rows.extend(pixel)

    raw = bytearray()
    stride = SIZE * 3
    for y in range(SIZE):
        raw.append(0)
        raw.extend(rows[y * stride : (y + 1) * stride])

    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", header)
        + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + png_chunk(b"IEND", b"")
    )


def main() -> None:
    asset_dir = Path("ios/Runner/Assets.xcassets/AppIcon.appiconset")
    asset_dir.mkdir(parents=True, exist_ok=True)

    specs: list[tuple[str, str, str, int]] = []
    for point_size in ("20x20", "29x29", "40x40"):
        for scale in ("2x", "3x"):
            specs.append(("iphone", point_size, scale, round(float(point_size.split("x")[0]) * int(scale[0]))))
    for point_size in ("60x60",):
        for scale in ("2x", "3x"):
            specs.append(("iphone", point_size, scale, 60 * int(scale[0])))
    for point_size in ("20x20", "29x29", "40x40", "76x76"):
        for scale in ("1x", "2x"):
            specs.append(("ipad", point_size, scale, round(float(point_size.split("x")[0]) * int(scale[0]))))
    specs.append(("ipad", "83.5x83.5", "2x", 167))
    specs.append(("ios-marketing", "1024x1024", "1x", 1024))

    images = []
    with tempfile.TemporaryDirectory(prefix="montra-icon-") as temp:
        master = Path(temp) / "MONTRA-master.png"
        make_master_png(master)

        for idiom, point_size, scale, pixel_size in specs:
            filename = f"Icon-App-{point_size}@{scale}.png"
            output = asset_dir / filename
            if pixel_size == SIZE:
                output.write_bytes(master.read_bytes())
            else:
                subprocess.run(
                    ["sips", "-z", str(pixel_size), str(pixel_size), str(master), "--out", str(output)],
                    check=True,
                    stdout=subprocess.DEVNULL,
                )
            images.append(
                {
                    "size": point_size,
                    "idiom": idiom,
                    "filename": filename,
                    "scale": scale,
                }
            )

    (asset_dir / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Generated {len(images)} MONTRA iOS app icon assets in {asset_dir}")


if __name__ == "__main__":
    main()
