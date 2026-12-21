#!/usr/bin/env python3
"""Generate My Books app icons (open book + small camera) with pure stdlib PNG writing.

No Pillow dependency: renders each icon size directly and writes PNG files
into My-Books/Assets.xcassets/AppIcon.appiconset/.
"""
import json
import struct
import zlib
from pathlib import Path

# (points, scale, idiom)
SIZES = [
    (20, 2, "iphone"), (20, 3, "iphone"),
    (29, 2, "iphone"), (29, 3, "iphone"),
    (32, 2, "ipad"), (32, 3, "ipad"),
    (40, 2, "iphone"), (40, 3, "iphone"),
    (58, 2, "iphone"), (58, 3, "iphone"),
    (60, 2, "iphone"), (60, 3, "iphone"),
    (64, 2, "iphone"), (64, 3, "iphone"),
    (68, 2, "ipad"), (68, 3, "ipad"),
    (76, 2, "ipad"), (76, 3, "ipad"),
    (83.5, 2, "ipad"),
    (1024, 1, "ios-marketing"),
]

OUT = Path(__file__).resolve().parent.parent / "My-Books" / "Assets.xcassets" / "AppIcon.appiconset"


def write_png(path: Path, pixels: bytes, size: int) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + pixels[y * size * 4:(y + 1) * size * 4] for y in range(size))
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw))
    png += chunk(b"IEND", b"")
    path.write_bytes(png)


def render(size: int) -> bytes:
    px = bytearray(size * size * 4)
    def set_px(x, y, rgb):
        if 0 <= x < size and 0 <= y < size:
            i = (y * size + x) * 4
            px[i:i + 3] = bytes(rgb); px[i + 3] = 255
    # Diagonal orange -> red gradient.
    for y in range(size):
        for x in range(size):
            t = (x + y) / max(1, 2 * size - 2)
            set_px(x, y, (int(245 + (239 - 245) * t), int(158 + (68 - 158) * t), int(11 + (68 - 11) * t)))
    # Open book: two white page shapes meeting at a centre spine.
    cx, top, bot = size // 2, int(size * 0.24), int(size * 0.80)
    for y in range(top, bot + 1):
        width = int(size * 0.34 * (1 - (y - top) / max(1, bot - top) * 0.12))
        for x in range(cx - width, cx + width + 1):
            if abs(x - cx) <= 2:
                set_px(x, y, (220, 190, 150))  # spine
            else:
                set_px(x, y, (255, 255, 255))
    # Page lines.
    for frac in (0.32, 0.44, 0.56, 0.68):
        y = int(top + (bot - top) * frac)
        for x in range(cx - int(size * 0.26), cx - 6):
            set_px(x, y, (190, 190, 200))
        for x in range(cx + 6, cx + int(size * 0.26) + 1):
            set_px(x, y, (190, 190, 200))
    # Small camera badge, bottom-right.
    r = int(size * 0.11)
    bx, by = int(size * 0.76), int(size * 0.76)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                set_px(bx + dx, by + dy, (255, 255, 255))
    lr = max(2, int(size * 0.045))
    for dy in range(-lr, lr + 1):
        for dx in range(-lr, lr + 1):
            if dx * dx + dy * dy <= lr * lr:
                set_px(bx + dx, by + dy, (59, 130, 246))
    return bytes(px)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    images = []
    for points, scale, idiom in SIZES:
        size = int(round(points * scale))
        name = f"icon-{int(points)}@{scale}x.png" if float(points).is_integer() else f"icon-{int(points*2)}@{scale}x.png"
        write_png(OUT / name, render(size), size)
        images.append({"size": f"{points:g}x{points:g}", "idiom": idiom, "scale": f"{scale}x", "filename": name})
    (OUT / "Contents.json").write_text(json.dumps({"images": images, "info": {"version": 1, "author": "xcode"}}, indent=2) + "\n")
    print(f"Wrote {len(images)} icons to {OUT}")


if __name__ == "__main__":
    main()
