#!/usr/bin/env python3
"""Generate clean PNG and ICO icons/splash artwork using only Python stdlib."""
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def write_png(path: str, width: int, height: int, pixel_fn):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # filter type 0
        row = bytearray(width * 4)
        for x in range(width):
            r, g, b, a = pixel_fn(x, y, width, height)
            i = x * 4
            row[i] = r
            row[i + 1] = g
            row[i + 2] = b
            row[i + 3] = a
        raw.extend(row)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    return png


def write_ico(path: str, png_bytes: bytes, size: int = 256):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    # ICONDIR (6 bytes) + ICONDIRENTRY (16 bytes) + PNG payload
    w = 0 if size >= 256 else size
    h = 0 if size >= 256 else size
    icondir = struct.pack("<HHH", 0, 1, 1)
    entry = struct.pack("<BBBBHHII", w, h, 0, 0, 1, 32, len(png_bytes), 22)
    with open(path, "wb") as f:
        f.write(icondir + entry + png_bytes)


def izuko_banner_pixel(x: int, y: int, w: int, h: int):
    # Deep cinema gradient with glowing indigo-pink accent bar & stylized play triangle
    nx = x / max(1, w - 1)
    ny = y / max(1, h - 1)
    r = int(14 + nx * 24 + ny * 10)
    g = int(17 + nx * 16 + ny * 14)
    b = int(28 + nx * 52 + (1 - ny) * 20)

    # Subtle outer frame
    if x < 6 or y < 6 or x >= w - 6 or y >= h - 6:
        return (72, 118, 255, 255)

    # Center rounded badge + play triangle
    cx, cy = w * 0.5, h * 0.5
    rad = min(w, h) * 0.24
    dx, dy = x - cx, y - cy
    dist2 = dx * dx + dy * dy
    if dist2 <= rad * rad:
        # Play triangle inside circle
        tx = dx / rad
        ty = dy / rad
        if -0.28 <= tx <= 0.48 and abs(ty) <= (0.48 - tx) * 0.72:
            return (255, 255, 255, 255)
        # Gradient badge
        t = (tx + 1.0) * 0.5
        br = int(91 * (1 - t) + 255 * t)
        bg = int(140 * (1 - t) + 107 * t)
        bb = int(255 * (1 - t) + 157 * t)
        return (br, bg, bb, 255)

    return (min(255, r), min(255, g), min(255, b), 255)


def poster_placeholder_pixel(x: int, y: int, w: int, h: int):
    nx = x / max(1, w - 1)
    ny = y / max(1, h - 1)
    r = int(24 + nx * 16)
    g = int(29 + ny * 18)
    b = int(46 + (1 - nx) * 24)
    if abs(x - w // 2) < 2 and abs(y - h // 2) < 24:
        return (91, 140, 255, 255)
    if abs(y - h // 2) < 2 and abs(x - w // 2) < 24:
        return (91, 140, 255, 255)
    return (r, g, b, 255)


def app_icon_pixel(x: int, y: int, w: int, h: int):
    cx, cy = w * 0.5, h * 0.5
    nx = (x - cx) / (w * 0.5)
    ny = (y - cy) / (h * 0.5)
    # Rounded square mask
    ax, ay = abs(nx), abs(ny)
    corner = 0.72
    if ax > corner and ay > corner:
        if (ax - corner) ** 2 + (ay - corner) ** 2 > (1.0 - corner) ** 2:
            return (0, 0, 0, 0)

    t = (nx + ny + 2.0) * 0.25
    r = int(28 + t * 65)
    g = int(34 + t * 50)
    b = int(78 + t * 145)

    # Inner glowing play diamond
    if -0.26 <= nx <= 0.42 and abs(ny) <= (0.42 - nx) * 0.75:
        return (255, 255, 255, 255)
    if (nx * nx + ny * ny) <= 0.64 * 0.64 and (nx * nx + ny * ny) >= 0.54 * 0.54:
        return (255, 107, 157, 255)

    return (min(255, r), min(255, g), min(255, b), 255)


def main():
    roku_img = os.path.join(ROOT, "roku-channel", "images")
    write_png(os.path.join(roku_img, "icon_focus_fhd.png"), 540, 405, izuko_banner_pixel)
    write_png(os.path.join(roku_img, "icon_side_hd.png"), 290, 218, izuko_banner_pixel)
    write_png(os.path.join(roku_img, "splash_fhd.png"), 1920, 1080, izuko_banner_pixel)
    write_png(os.path.join(roku_img, "poster_placeholder.png"), 300, 420, poster_placeholder_pixel)

    tauri_icons = os.path.join(ROOT, "companion-app", "src-tauri", "icons")
    write_png(os.path.join(tauri_icons, "32x32.png"), 32, 32, app_icon_pixel)
    write_png(os.path.join(tauri_icons, "128x128.png"), 128, 128, app_icon_pixel)
    png_256 = write_png(os.path.join(tauri_icons, "128x128@2x.png"), 256, 256, app_icon_pixel)
    write_png(os.path.join(tauri_icons, "icon.png"), 512, 512, app_icon_pixel)
    write_ico(os.path.join(tauri_icons, "icon.ico"), png_256, 256)
    print("Generated all Roku and Tauri PNG/ICO assets successfully.")


if __name__ == "__main__":
    main()
