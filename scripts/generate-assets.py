#!/usr/bin/env python3
"""Generate Roku Projector UI PNG, 9-patch (.9.png), and SDF vector icon assets using only Python stdlib."""
import math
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
            row[i] = max(0, min(255, int(r)))
            row[i + 1] = max(0, min(255, int(g)))
            row[i + 2] = max(0, min(255, int(b)))
            row[i + 3] = max(0, min(255, int(a)))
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


# ---------------------------------------------------------------------------
# SDF Math Primitives (24x24 canonical space & general float box SDFs)
# ---------------------------------------------------------------------------

def _rounded_rect_sdf(x: float, y: float, w: int, h: int, r: float) -> float:
    """Signed distance to rounded box (negative inside, positive outside)."""
    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    r_eff = min(r, cx, cy)
    bx = cx - r_eff
    by = cy - r_eff
    dx = abs(x - cx) - bx
    dy = abs(y - cy) - by
    outside = math.hypot(max(dx, 0.0), max(dy, 0.0))
    inside = min(max(dx, dy), 0.0)
    return outside + inside - r_eff


def _sd_centered_box(dx: float, dy: float, hw: float, hh: float, r: float) -> float:
    r_eff = min(r, hw, hh)
    qx = abs(dx) - (hw - r_eff)
    qy = abs(dy) - (hh - r_eff)
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r_eff


def sd_circle(u: float, v: float, cx: float, cy: float, r: float) -> float:
    return math.hypot(u - cx, v - cy) - r


def sd_ring(u: float, v: float, cx: float, cy: float, r: float, t: float = 1.7) -> float:
    return abs(math.hypot(u - cx, v - cy) - r) - t * 0.5


def sd_box(u: float, v: float, cx: float, cy: float, hw: float, hh: float, r: float = 0.0) -> float:
    r_eff = min(r, hw, hh)
    dx = abs(u - cx) - (hw - r_eff)
    dy = abs(v - cy) - (hh - r_eff)
    return math.hypot(max(dx, 0.0), max(dy, 0.0)) + min(max(dx, dy), 0.0) - r_eff


def sd_rect(u: float, v: float, x0: float, y0: float, x1: float, y1: float, r: float = 0.0) -> float:
    return sd_box(u, v, (x0 + x1) * 0.5, (y0 + y1) * 0.5, (x1 - x0) * 0.5, (y1 - y0) * 0.5, r)


def sd_hollow_rect(u: float, v: float, x0: float, y0: float, x1: float, y1: float, r: float = 0.0, t: float = 1.7) -> float:
    outer = sd_rect(u, v, x0, y0, x1, y1, r)
    inner = sd_rect(u, v, x0 + t, y0 + t, x1 - t, y1 - t, max(0.0, r - t))
    return max(outer, -inner)


def sd_seg(u: float, v: float, ax: float, ay: float, bx: float, by: float, r: float = 0.85) -> float:
    pax, pay = u - ax, v - ay
    bax, bay = bx - ax, by - ay
    denom = bax * bax + bay * bay
    h = max(0.0, min(1.0, (pax * bax + pay * bay) / denom)) if denom > 1e-12 else 0.0
    return math.hypot(pax - bax * h, pay - bay * h) - r


def sd_poly(u: float, v: float, pts: list[tuple[float, float]]) -> float:
    n = len(pts)
    d2 = (u - pts[0][0]) ** 2 + (v - pts[0][1]) ** 2
    s = 1.0
    j = n - 1
    for i in range(n):
        xi, yi = pts[i]
        xj, yj = pts[j]
        ex, ey = xj - xi, yj - yi
        wx, wy = u - xi, v - yi
        denom = ex * ex + ey * ey
        t = max(0.0, min(1.0, (wx * ex + wy * ey) / denom)) if denom > 1e-12 else 0.0
        bx = wx - ex * t
        by = wy - ey * t
        d2 = min(d2, bx * bx + by * by)
        c1 = v >= yi
        c2 = v < yj
        c3 = ex * wy > ey * wx
        if (c1 and c2 and c3) or ((not c1) and (not c2) and (not c3)):
            s = -s
        j = i
    return s * math.sqrt(d2)


def sd_arc(u: float, v: float, cx: float, cy: float, r: float, a0: float, a1: float, t: float = 1.7) -> float:
    a_mid = 0.5 * (a0 + a1)
    half_span = 0.5 * (a1 - a0)
    ca = math.cos(-a_mid)
    sa = math.sin(-a_mid)
    dx = u - cx
    dy = v - cy
    px = dx * ca - dy * sa
    py = abs(dx * sa + dy * ca)
    sc_x = math.cos(half_span)
    sc_y = math.sin(half_span)
    if sc_y * px >= sc_x * py:
        dist = abs(math.hypot(px, py) - r)
    else:
        dist = math.hypot(px - r * sc_x, py - r * sc_y)
    return dist - t * 0.5


def op_u(*ds: float) -> float:
    return min(ds)


def op_sub(a: float, b: float) -> float:
    return max(a, -b)


def op_int(a: float, b: float) -> float:
    return max(a, b)


def _star_poly(cx: float, cy: float, points: int, r_outer: float, r_inner: float, angle_offset: float = -math.pi * 0.5) -> list[tuple[float, float]]:
    pts = []
    step = math.pi / points
    for i in range(points * 2):
        ang = angle_offset + i * step
        rad = r_outer if (i % 2 == 0) else r_inner
        pts.append((cx + rad * math.cos(ang), cy + rad * math.sin(ang)))
    return pts


# ---------------------------------------------------------------------------
# Root Manifest & Splash Artwork (Section 6.1)
# ---------------------------------------------------------------------------

def _sdf_tv_gen(u: float, v: float) -> float:
    bezel = sd_hollow_rect(u, v, 2.5, 4.0, 21.5, 17.5, r=2.0, t=1.7)
    stand = sd_seg(u, v, 8.0, 20.0, 16.0, 20.0, 0.9)
    stem = sd_seg(u, v, 12.0, 17.5, 12.0, 20.0, 0.9)
    play = sd_poly(u, v, [(10.0, 8.2), (15.4, 10.8), (10.0, 13.4)]) - 0.3
    return op_u(bezel, stand, stem, play)


def _blend_rgb(base: tuple[float, float, float], overlay: tuple[float, float, float], alpha: float) -> tuple[float, float, float]:
    inv = 1.0 - alpha
    return (
        base[0] * inv + overlay[0] * alpha,
        base[1] * inv + overlay[1] * alpha,
        base[2] * inv + overlay[2] * alpha,
    )


def banner_icon_pixel(x: int, y: int, w: int, h: int):
    s = min(w, h) / 405.0
    frame_w = max(1, int(round(2.0 * s)))
    if x < frame_w or y < frame_w or x >= w - frame_w or y >= h - frame_w:
        return (27, 34, 50, 255)

    nx = x / max(1, w - 1)
    ny = y / max(1, h - 1)
    bt = 0.4 * nx + 0.6 * ny
    r = 9.0 + bt * (14.0 - 9.0)
    g = 11.0 + bt * (18.0 - 11.0)
    b = 16.0 + bt * (27.0 - 16.0)

    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    dx = x - cx
    dy = y - cy
    dist2 = dx * dx + dy * dy
    r1 = 170.0 * s
    if dist2 < r1 * r1:
        dist = math.sqrt(dist2)
        g1 = 0.22 * ((1.0 - dist / r1) ** 1.6)
        r, g, b = _blend_rgb((r, g, b), (108.0, 140.0, 255.0), g1)
        r2 = 105.0 * s
        if dist < r2:
            g2 = 0.14 * ((1.0 - dist / r2) ** 1.6)
            r, g, b = _blend_rgb((r, g, b), (225.0, 29.0, 72.0), g2)

    tile_hw = 64.0 * s
    if abs(dx) <= tile_hw + 2.0 and abs(dy) <= tile_hw + 2.0:
        d_tile = _sd_centered_box(dx, dy, tile_hw, tile_hw, 28.0 * s)
        cov = max(0.0, min(1.0, 0.5 - d_tile))
        if cov > 0.001:
            vt = max(0.0, min(1.0, (dy + tile_hw) / max(1e-6, 2.0 * tile_hw)))
            tr = 225.0 + vt * (244.0 - 225.0)
            tg = 29.0 + vt * (63.0 - 29.0)
            tb = 72.0 + vt * (94.0 - 72.0)

            rim_w = 1.5 * s
            if d_tile > -rim_w:
                rt = max(0.0, min(1.0, (d_tile + rim_w) / max(0.5, rim_w)))
                rt = min(1.0, rt * 1.25) * (220.0 / 255.0)
                tr, tg, tb = _blend_rgb((tr, tg, tb), (251.0, 113.0, 133.0), rt)

            icon_sz = 74.0 * s
            if abs(dx) <= icon_sz * 0.52 and abs(dy) <= icon_sz * 0.52:
                u = (dx / icon_sz + 0.5) * 24.0
                v = (dy / icon_sz + 0.5) * 24.0
                d_icon = _sdf_tv_gen(u, v)
                icov = max(0.0, min(1.0, 0.5 - d_icon * (icon_sz / 24.0)))
                if icov > 0.001:
                    tr, tg, tb = _blend_rgb((tr, tg, tb), (255.0, 255.0, 255.0), icov)

            r, g, b = _blend_rgb((r, g, b), (tr, tg, tb), cov)

    return (int(round(r)), int(round(g)), int(round(b)), 255)


def splash_fhd_pixel(x: int, y: int, w: int, h: int):
    r, g, b = 9.0, 11.0, 16.0

    # Top-center #6C8CFF glow centered at (960, 120), radius 620px, max 16%
    dx1 = x - 960.0
    dy1 = y - 120.0
    if -620.0 <= dx1 <= 620.0 and -620.0 <= dy1 <= 620.0:
        d1_sq = dx1 * dx1 + dy1 * dy1
        if d1_sq < 384400.0:
            g1 = 0.16 * ((1.0 - math.sqrt(d1_sq) / 620.0) ** 1.6)
            inv1 = 1.0 - g1
            r = r * inv1 + 108.0 * g1
            g = g * inv1 + 140.0 * g1
            b = b * inv1 + 255.0 * g1

    # Center #E11D48 glow centered at (960, 540), radius 240px, max 14%
    dx2 = x - 959.5
    dy2 = y - 539.5
    if -240.0 <= dx2 <= 240.0 and -240.0 <= dy2 <= 240.0:
        d2_sq = dx2 * dx2 + dy2 * dy2
        if d2_sq < 57600.0:
            g2 = 0.14 * ((1.0 - math.sqrt(d2_sq) / 240.0) ** 1.6)
            inv2 = 1.0 - g2
            r = r * inv2 + 225.0 * g2
            g = g * inv2 + 29.0 * g2
            b = b * inv2 + 72.0 * g2

    # Fast bounding-box guard for centered 76x76 rose emblem
    if 920 <= x <= 1000 and 500 <= y <= 580:
        d_tile = _sd_centered_box(dx2, dy2, 38.0, 38.0, 20.0)
        cov = max(0.0, min(1.0, 0.5 - d_tile))
        if cov > 0.001:
            vt = max(0.0, min(1.0, (dy2 + 38.0) / 76.0))
            tr = 225.0 + vt * 19.0
            tg = 29.0 + vt * 34.0
            tb = 72.0 + vt * 22.0

            if d_tile > -1.5:
                rt = min(1.0, max(0.0, (d_tile + 1.5) / 1.5) * 1.25) * (220.0 / 255.0)
                invr = 1.0 - rt
                tr = tr * invr + 251.0 * rt
                tg = tg * invr + 113.0 * rt
                tb = tb * invr + 133.0 * rt

            if 936 <= x <= 984 and 516 <= y <= 564:
                u = (dx2 / 44.0 + 0.5) * 24.0
                v = (dy2 / 44.0 + 0.5) * 24.0
                d_icon = _sdf_tv_gen(u, v)
                icov = max(0.0, min(1.0, 0.5 - d_icon * (44.0 / 24.0)))
                if icov > 0.001:
                    invi = 1.0 - icov
                    tr = tr * invi + 255.0 * icov
                    tg = tg * invi + 255.0 * icov
                    tb = tb * invi + 255.0 * icov

            invc = 1.0 - cov
            r = r * invc + tr * cov
            g = g * invc + tg * cov
            b = b * invc + tb * cov

    return (int(round(r)), int(round(g)), int(round(b)), 255)


def poster_placeholder_pixel(x: int, y: int, w: int, h: int):
    if x == 0 or y == 0 or x == w - 1 or y == h - 1:
        return (35, 43, 62, 255)

    ny = y / max(1, h - 1)
    r = 14.0 + ny * 7.0
    g = 18.0 + ny * 9.0
    b = 27.0 + ny * 13.0

    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    dx = x - cx
    dy = y - cy
    if abs(dx) <= 46.0 and abs(dy) <= 46.0:
        d_badge = _sd_centered_box(dx, dy, 44.0, 44.0, 20.0)
        cov = max(0.0, min(1.0, 0.5 - d_badge))
        if cov > 0.001:
            br, bg, bb = 21.0, 27.0, 40.0
            if d_badge > -1.2:
                bt = min(1.0, max(0.0, (d_badge + 1.2) / 1.2) * 1.2)
                br, bg, bb = _blend_rgb((br, bg, bb), (35.0, 43.0, 62.0), bt)
            if abs(dx) <= 32.0 and abs(dy) <= 32.0:
                u = (dx / 64.0 + 0.5) * 24.0
                v = (dy / 64.0 + 0.5) * 24.0
                frame = sd_hollow_rect(u, v, 3.0, 4.5, 21.0, 19.5, r=2.2, t=1.6)
                play = sd_poly(u, v, [(9.5, 8.2), (16.5, 12.0), (9.5, 15.8)]) - 0.35
                d_mark = op_u(frame, play)
                mcov = max(0.0, min(1.0, 0.5 - d_mark * (64.0 / 24.0))) * (180.0 / 255.0)
                if mcov > 0.001:
                    br, bg, bb = _blend_rgb((br, bg, bb), (108.0, 140.0, 255.0), mcov)
            r, g, b = _blend_rgb((r, g, b), (br, bg, bb), cov)

    return (int(round(r)), int(round(g)), int(round(b)), 255)


# ---------------------------------------------------------------------------
# 9-Patch & Multi-Stop Scrim Generators (Section 6.2)
# ---------------------------------------------------------------------------

def write_ninepatch_rounded(
    path: str,
    inner_w: int,
    inner_h: int,
    radius: float,
    fill_top: tuple[int, int, int, int],
    fill_bottom: tuple[int, int, int, int],
    border_rgba: tuple[int, int, int, int] | None = None,
    border_width: float = 1.5,
    hollow: bool = False,
    left_bar_rgba: tuple[int, int, int, int] | None = None,
    left_bar_w: int = 0,
    content_pad: tuple[int, int, int, int] | None = None,
):
    sx0, sx1 = int(radius) + 2, inner_w - int(radius) - 2
    sy0, sy1 = int(radius) + 2, inner_h - int(radius) - 2
    if sx1 <= sx0:
        sx0, sx1 = inner_w // 2, inner_w // 2 + 1
    if sy1 <= sy0:
        sy0, sy1 = inner_h // 2, inner_h // 2 + 1

    if content_pad is not None:
        pl, pt, pr, pb = content_pad
        cx0, cx1 = max(1, pl), max(2, inner_w - pr)
        cy0, cy1 = max(1, pt), max(2, inner_h - pb)
    else:
        cx0 = cx1 = cy0 = cy1 = -1

    def px(x: int, y: int, tw: int, th: int):
        if (x == 0 or x == tw - 1) and (y == 0 or y == th - 1):
            return (0, 0, 0, 0)
        if y == 0:
            return (0, 0, 0, 255) if (sx0 <= x - 1 < sx1) else (0, 0, 0, 0)
        if x == 0:
            return (0, 0, 0, 255) if (sy0 <= y - 1 < sy1) else (0, 0, 0, 0)
        if y == th - 1:
            if content_pad is not None and (cx0 <= x - 1 < cx1):
                return (0, 0, 0, 255)
            return (0, 0, 0, 0)
        if x == tw - 1:
            if content_pad is not None and (cy0 <= y - 1 < cy1):
                return (0, 0, 0, 255)
            return (0, 0, 0, 0)

        ix, iy = x - 1, y - 1
        d = _rounded_rect_sdf(ix, iy, inner_w, inner_h, radius)
        outer_cov = max(0.0, min(1.0, 0.5 - d))
        if outer_cov <= 0.001:
            return (0, 0, 0, 0)

        if hollow and border_rgba is not None:
            inner_cov = max(0.0, min(1.0, 0.5 - (d + border_width)))
            ring = max(0.0, outer_cov - inner_cov)
            return (
                border_rgba[0],
                border_rgba[1],
                border_rgba[2],
                int(round(border_rgba[3] * ring)),
            )

        t = iy / max(1, inner_h - 1)
        r = fill_top[0] * (1.0 - t) + fill_bottom[0] * t
        g = fill_top[1] * (1.0 - t) + fill_bottom[1] * t
        b = fill_top[2] * (1.0 - t) + fill_bottom[2] * t
        a = fill_top[3] * (1.0 - t) + fill_bottom[3] * t

        if left_bar_rgba is not None and ix < left_bar_w:
            r, g, b, a = left_bar_rgba
        elif border_rgba is not None and d > -border_width:
            bt = max(0.0, min(1.0, (d + border_width) / max(border_width, 0.5)))
            bt = min(1.0, bt * 1.4)
            r = r * (1.0 - bt) + border_rgba[0] * bt
            g = g * (1.0 - bt) + border_rgba[1] * bt
            b = b * (1.0 - bt) + border_rgba[2] * bt
            a = a * (1.0 - bt) + border_rgba[3] * bt

        return (
            max(0, min(255, int(round(r)))),
            max(0, min(255, int(round(g)))),
            max(0, min(255, int(round(b)))),
            max(0, min(255, int(round(a * outer_cov)))),
        )

    write_png(path, inner_w + 2, inner_h + 2, px)


def shadow_ninepatch(path: str, inner_w: int = 40, inner_h: int = 40, radius: float = 16.0):
    sx0, sx1 = int(radius) + 3, inner_w - int(radius) - 3
    sy0, sy1 = int(radius) + 3, inner_h - int(radius) - 3
    if sx1 <= sx0:
        sx0, sx1 = inner_w // 2, inner_w // 2 + 1
    if sy1 <= sy0:
        sy0, sy1 = inner_h // 2, inner_h // 2 + 1

    def px(x: int, y: int, tw: int, th: int):
        if (x == 0 or x == tw - 1) and (y == 0 or y == th - 1):
            return (0, 0, 0, 0)
        if y == 0:
            return (0, 0, 0, 255) if (sx0 <= x - 1 < sx1) else (0, 0, 0, 0)
        if x == 0:
            return (0, 0, 0, 255) if (sy0 <= y - 1 < sy1) else (0, 0, 0, 0)
        if x == tw - 1 or y == th - 1:
            return (0, 0, 0, 0)
        d = _rounded_rect_sdf((x - 1) - 4, (y - 1) - 4, inner_w - 8, inner_h - 8, radius - 3.0)
        if d <= 0.0:
            return (0, 0, 0, 145)
        fade = max(0.0, 1.0 - d / 5.5) ** 1.6
        return (0, 0, 0, int(round(fade * 140)))

    write_png(path, inner_w + 2, inner_h + 2, px)


def glow_ninepatch(path: str, inner_w: int = 56, inner_h: int = 56, pad: float = 14.0, radius: float = 16.0):
    sx0, sx1 = inner_w // 2 - 2, inner_w // 2 + 2
    sy0, sy1 = inner_h // 2 - 2, inner_h // 2 + 2

    def px(x: int, y: int, tw: int, th: int):
        if (x == 0 or x == tw - 1) and (y == 0 or y == th - 1):
            return (0, 0, 0, 0)
        if y == 0:
            return (0, 0, 0, 255) if (sx0 <= x - 1 < sx1) else (0, 0, 0, 0)
        if x == 0:
            return (0, 0, 0, 255) if (sy0 <= y - 1 < sy1) else (0, 0, 0, 0)
        if x == tw - 1 or y == th - 1:
            return (0, 0, 0, 0)
        ix, iy = x - 1, y - 1
        d = _rounded_rect_sdf(ix - pad, iy - pad, int(inner_w - pad * 2), int(inner_h - pad * 2), radius)
        if d <= 0.0:
            return (108, 140, 255, 42)
        fade = max(0.0, 1.0 - d / pad) ** 2.1
        ny = iy / max(1, inner_h - 1)
        r = int(round(108 * (1.0 - ny) + 56 * ny))
        g = int(round(140 * (1.0 - ny) + 189 * ny))
        b = int(round(255 * (1.0 - ny) + 248 * ny))
        return (r, g, b, int(round(fade * 188)))

    write_png(path, inner_w + 2, inner_h + 2, px)


def hero_scrim_pixel(x: int, y: int, w: int, h: int):
    nx = x / max(1, w - 1)
    ny = y / max(1, h - 1)

    if nx <= 0.45:
        left_a = 1.0 - 0.15 * (nx / 0.45)
    else:
        left_a = 0.85 * ((1.0 - (nx - 0.45) / 0.55) ** 1.3)

    d_bot = 1.0 - ny
    if d_bot <= 0.30:
        bot_a = 1.0 - 0.40 * (d_bot / 0.30)
    else:
        bot_a = 0.60 * ((1.0 - (d_bot - 0.30) / 0.70) ** 1.4)

    dark_a = 1.0 - (1.0 - left_a) * (1.0 - bot_a)
    dist = math.hypot((1.0 - nx) / 0.70, ny / 0.70)
    glow_a = 0.18 * (max(0.0, 1.0 - dist) ** 1.5)

    out_a = 1.0 - (1.0 - dark_a) * (1.0 - glow_a)
    if out_a <= 1e-6:
        return (0, 0, 0, 0)

    r = (108.0 * glow_a + 9.0 * dark_a * (1.0 - glow_a)) / out_a
    g = (140.0 * glow_a + 11.0 * dark_a * (1.0 - glow_a)) / out_a
    b = (255.0 * glow_a + 16.0 * dark_a * (1.0 - glow_a)) / out_a
    return (int(round(r)), int(round(g)), int(round(b)), int(round(out_a * 255.0)))


def card_scrim_pixel(x: int, y: int, w: int, h: int):
    ny = y / max(1, h - 1)
    fade = max(0.0, min(1.0, (ny - 0.42) / 0.58)) ** 1.55
    return (9, 11, 16, int(round(fade * 235)))


def osd_top_pixel(x: int, y: int, w: int, h: int):
    ny = y / max(1, h - 1)
    fade = (1.0 - ny) ** 1.45
    return (9, 11, 16, int(round(fade * 230)))


def osd_bottom_pixel(x: int, y: int, w: int, h: int):
    ny = y / max(1, h - 1)
    fade = ny ** 1.35
    return (9, 11, 16, int(round(fade * 242)))


def card_sheen_pixel(x: int, y: int, w: int, h: int):
    nx = x / max(1, w - 1)
    ny = y / max(1, h - 1)
    diag = nx * 0.58 + ny * 0.72
    if diag >= 0.78:
        return (0, 0, 0, 0)
    top_corner = max(0.0, 1.0 - diag / 0.78) ** 1.9
    edge_soft = min(1.0, (0.04 + nx) * 5.0) * min(1.0, (0.04 + ny) * 5.0)
    alpha = int(round(top_corner * edge_soft * 78))
    return (215, 228, 255, alpha)


def generate_roku_ui_assets(roku_img_dir: str):
    ui_dir = os.path.join(roku_img_dir, "ui")
    os.makedirs(ui_dir, exist_ok=True)

    # 5 Non-9-patch scrims & sheen
    write_png(os.path.join(ui_dir, "hero_scrim.png"), 480, 270, hero_scrim_pixel)
    write_png(os.path.join(ui_dir, "card_scrim.png"), 32, 128, card_scrim_pixel)
    write_png(os.path.join(ui_dir, "card_sheen.png"), 190, 252, card_sheen_pixel)
    write_png(os.path.join(ui_dir, "osd_top.png"), 32, 160, osd_top_pixel)
    write_png(os.path.join(ui_dir, "osd_bottom.png"), 32, 260, osd_bottom_pixel)

    # 24 Nine-patch containers
    shadow_ninepatch(os.path.join(ui_dir, "shadow_poster.9.png"), 40, 40, 16.0)
    glow_ninepatch(os.path.join(ui_dir, "card_glow.9.png"), 56, 56, 14.0, 16.0)

    write_ninepatch_rounded(
        os.path.join(ui_dir, "card_idle.9.png"),
        40, 40, 16.0,
        (14, 18, 27, 255), (14, 18, 27, 255),
        border_rgba=(35, 43, 62, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "card_ring.9.png"),
        40, 40, 16.0,
        (0, 0, 0, 0), (0, 0, 0, 0),
        border_rgba=(108, 140, 255, 255), border_width=2.5,
        hollow=True,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "panel_dark.9.png"),
        56, 56, 24.0,
        (14, 18, 27, 242), (14, 18, 27, 242),
        border_rgba=(35, 43, 62, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "section_bg.9.png"),
        40, 40, 16.0,
        (21, 27, 40, 255), (21, 27, 40, 255),
        border_rgba=(35, 43, 62, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "section_focus.9.png"),
        40, 40, 16.0,
        (30, 37, 54, 255), (30, 37, 54, 255),
        border_rgba=(108, 140, 255, 255), border_width=2.0,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "rail_focus.9.png"),
        40, 40, 16.0,
        (21, 27, 40, 255), (21, 27, 40, 255),
        border_rgba=(35, 43, 62, 255), border_width=1.2,
        left_bar_rgba=(108, 140, 255, 255), left_bar_w=4,
        content_pad=(20, 8, 12, 8),
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "list_focus.9.png"),
        40, 40, 14.0,
        (30, 37, 54, 255), (30, 37, 54, 255),
        border_rgba=(108, 140, 255, 255), border_width=1.5,
        content_pad=(16, 8, 12, 8),
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_accent.9.png"),
        36, 36, 18.0,
        (108, 140, 255, 255), (108, 140, 255, 255),
        border_rgba=(133, 161, 255, 230), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_accent_focus.9.png"),
        36, 36, 18.0,
        (133, 161, 255, 255), (133, 161, 255, 255),
        border_rgba=(220, 225, 255, 255), border_width=2.0,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_surface.9.png"),
        36, 36, 18.0,
        (21, 27, 40, 242), (21, 27, 40, 242),
        border_rgba=(35, 43, 62, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_surface_focus.9.png"),
        36, 36, 18.0,
        (30, 37, 54, 255), (30, 37, 54, 255),
        border_rgba=(108, 140, 255, 255), border_width=2.0,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_glass.9.png"),
        32, 32, 16.0,
        (14, 18, 27, 242), (14, 18, 27, 242),
        border_rgba=(31, 39, 58, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_emerald.9.png"),
        32, 32, 16.0,
        (14, 18, 27, 242), (14, 18, 27, 242),
        border_rgba=(52, 211, 153, 255), border_width=1.5,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_amber.9.png"),
        32, 32, 16.0,
        (14, 18, 27, 242), (14, 18, 27, 242),
        border_rgba=(245, 158, 11, 255), border_width=1.5,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "pill_rose.9.png"),
        48, 48, 16.0,
        (225, 29, 72, 255), (244, 63, 94, 255),
        border_rgba=(251, 113, 133, 220), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "key_idle.9.png"),
        28, 28, 12.0,
        (21, 27, 40, 255), (21, 27, 40, 255),
        border_rgba=(35, 43, 62, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "key_focus.9.png"),
        28, 28, 12.0,
        (108, 140, 255, 255), (108, 140, 255, 255),
        border_rgba=(133, 161, 255, 255), border_width=1.5,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "keycap_return.9.png"),
        24, 24, 12.0,
        (26, 32, 44, 255), (26, 32, 44, 255),
        border_rgba=(45, 55, 72, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "keycap_ok.9.png"),
        20, 20, 4.0,
        (108, 140, 255, 255), (108, 140, 255, 255),
        border_rgba=None,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "ep_idle.9.png"),
        36, 36, 16.0,
        (14, 18, 27, 230), (14, 18, 27, 230),
        border_rgba=(35, 43, 62, 255), border_width=1.2,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "ep_focus.9.png"),
        36, 36, 16.0,
        (21, 27, 40, 255), (21, 27, 40, 255),
        border_rgba=(108, 140, 255, 255), border_width=2.0,
    )
    write_ninepatch_rounded(
        os.path.join(ui_dir, "ep_cached.9.png"),
        36, 36, 16.0,
        (21, 27, 40, 153), (21, 27, 40, 153),
        border_rgba=(52, 211, 153, 255), border_width=1.5,
    )


# ---------------------------------------------------------------------------
# Vector Icon SDF Definitions (86 icons @ 48x48 + 3 UI Primitives = 89 files)
# ---------------------------------------------------------------------------

def _sdf_explore(u: float, v: float) -> float:
    ring = sd_ring(u, v, 12.0, 12.0, 9.2, 1.7)
    needle = sd_poly(u, v, [(15.8, 8.2), (13.4, 13.4), (8.2, 15.8), (10.6, 10.6)])
    hole = sd_circle(u, v, 12.0, 12.0, 1.1)
    return op_u(ring, op_sub(needle, hole))


def _sdf_calendar_today(u: float, v: float) -> float:
    body = sd_hollow_rect(u, v, 3.5, 4.5, 20.5, 20.5, r=2.0, t=1.7)
    bar = sd_rect(u, v, 3.5, 4.5, 20.5, 9.0, r=1.5)
    p1 = sd_seg(u, v, 8.0, 2.5, 8.0, 5.5, 0.9)
    p2 = sd_seg(u, v, 16.0, 2.5, 16.0, 5.5, 0.9)
    return op_u(body, bar, p1, p2)


def _sdf_calendar_month(u: float, v: float) -> float:
    base = _sdf_calendar_today(u, v)
    dots = [
        sd_circle(u, v, dx, dy, 0.95)
        for dx in (7.8, 12.0, 16.2)
        for dy in (12.5, 16.2)
    ]
    return op_u(base, *dots)


def _sdf_search(u: float, v: float) -> float:
    return op_u(
        sd_ring(u, v, 10.2, 10.2, 5.8, 1.8),
        sd_seg(u, v, 14.5, 14.5, 20.2, 20.2, 1.1),
    )


def _sdf_bookmark(u: float, v: float) -> float:
    return sd_poly(u, v, [(5.5, 3.5), (18.5, 3.5), (18.5, 20.5), (12.0, 16.8), (5.5, 20.5)]) - 0.5


def _sdf_bookmark_add(u: float, v: float) -> float:
    outer = sd_poly(u, v, [(5.0, 3.5), (15.5, 3.5), (15.5, 20.5), (10.25, 17.2), (5.0, 20.5)]) - 0.3
    inner = sd_poly(u, v, [(6.7, 5.2), (13.8, 5.2), (13.8, 17.6), (10.25, 15.3), (6.7, 17.6)])
    ribbon = op_sub(op_sub(outer, inner), sd_circle(u, v, 18.5, 6.5, 3.8))
    plus = op_u(sd_seg(u, v, 16.0, 6.5, 21.0, 6.5, 0.9), sd_seg(u, v, 18.5, 4.0, 18.5, 9.0, 0.9))
    return op_u(ribbon, plus)


def _sdf_bookmark_added(u: float, v: float) -> float:
    rib = sd_poly(u, v, [(5.5, 3.5), (18.5, 3.5), (18.5, 20.5), (12.0, 16.8), (5.5, 20.5)]) - 0.4
    chk = op_u(sd_seg(u, v, 8.2, 11.0, 10.8, 13.5, 0.9), sd_seg(u, v, 10.8, 13.5, 15.8, 8.5, 0.9))
    return op_sub(rib, chk)


def _sdf_download(u: float, v: float) -> float:
    shaft = sd_seg(u, v, 12.0, 3.8, 12.0, 14.8, 1.1)
    head = sd_poly(u, v, [(7.2, 11.2), (16.8, 11.2), (12.0, 16.5)]) - 0.3
    tray = op_u(
        sd_seg(u, v, 5.0, 19.2, 19.0, 19.2, 1.0),
        sd_seg(u, v, 5.0, 16.5, 5.0, 19.2, 1.0),
        sd_seg(u, v, 19.0, 16.5, 19.0, 19.2, 1.0),
    )
    return op_u(shaft, head, tray)


def _sdf_settings(u: float, v: float) -> float:
    ring = sd_ring(u, v, 12.0, 12.0, 6.0, 2.4)
    teeth = [
        sd_seg(
            u, v,
            12.0 + 6.5 * math.cos(k * math.pi / 4.0),
            12.0 + 6.5 * math.sin(k * math.pi / 4.0),
            12.0 + 9.2 * math.cos(k * math.pi / 4.0),
            12.0 + 9.2 * math.sin(k * math.pi / 4.0),
            1.35,
        )
        for k in range(8)
    ]
    return op_sub(op_u(ring, *teeth), sd_circle(u, v, 12.0, 12.0, 3.1))


def _sdf_memory(u: float, v: float) -> float:
    frame = sd_hollow_rect(u, v, 6.5, 6.5, 17.5, 17.5, r=1.5, t=1.6)
    core = sd_rect(u, v, 9.5, 9.5, 14.5, 14.5, r=0.6)
    pins = []
    for pos in (8.5, 12.0, 15.5):
        pins.append(sd_seg(u, v, pos, 3.5, pos, 6.5, 0.75))
        pins.append(sd_seg(u, v, pos, 17.5, pos, 20.5, 0.75))
        pins.append(sd_seg(u, v, 3.5, pos, 6.5, pos, 0.75))
        pins.append(sd_seg(u, v, 17.5, pos, 20.5, pos, 0.75))
    return op_u(frame, core, *pins)


def _sdf_person(u: float, v: float) -> float:
    head = sd_circle(u, v, 12.0, 7.8, 3.6)
    shoulders = op_int(sd_circle(u, v, 12.0, 21.5, 8.0), sd_rect(u, v, 4.0, 13.5, 20.0, 20.5, r=2.0))
    return op_u(head, shoulders)


def _sdf_wifi(u: float, v: float) -> float:
    dot = sd_circle(u, v, 12.0, 18.8, 1.6)
    a1 = sd_arc(u, v, 12.0, 19.0, 5.0, -0.75 * math.pi, -0.25 * math.pi, 1.7)
    a2 = sd_arc(u, v, 12.0, 19.0, 8.8, -0.75 * math.pi, -0.25 * math.pi, 1.7)
    a3 = sd_arc(u, v, 12.0, 19.0, 12.6, -0.75 * math.pi, -0.25 * math.pi, 1.7)
    return op_u(dot, a1, a2, a3)


def _sdf_play_arrow(u: float, v: float) -> float:
    return sd_poly(u, v, [(7.0, 4.8), (19.5, 12.0), (7.0, 19.2)]) - 0.5


def _sdf_pause(u: float, v: float) -> float:
    return op_u(sd_rect(u, v, 6.2, 5.0, 10.2, 19.0, r=0.9), sd_rect(u, v, 13.8, 5.0, 17.8, 19.0, r=0.9))


def _sdf_skip_next(u: float, v: float) -> float:
    tri = sd_poly(u, v, [(5.2, 5.8), (14.4, 12.0), (5.2, 18.2)]) - 0.4
    bar = sd_rect(u, v, 16.2, 5.8, 18.8, 18.2, r=0.6)
    return op_u(tri, bar)


def _sdf_skip_previous(u: float, v: float) -> float:
    bar = sd_rect(u, v, 5.2, 5.8, 7.8, 18.2, r=0.6)
    tri = sd_poly(u, v, [(18.8, 5.8), (9.6, 12.0), (18.8, 18.2)]) - 0.4
    return op_u(bar, tri)


def _sdf_volume_up(u: float, v: float) -> float:
    cone = sd_poly(u, v, [(3.5, 9.2), (7.5, 9.2), (12.5, 5.0), (12.5, 19.0), (7.5, 14.8), (3.5, 14.8)]) - 0.3
    a1 = sd_arc(u, v, 12.5, 12.0, 3.8, -math.pi / 3.0, math.pi / 3.0, 1.6)
    a2 = sd_arc(u, v, 12.5, 12.0, 7.0, -math.pi / 3.0, math.pi / 3.0, 1.6)
    return op_u(cone, a1, a2)


def _sdf_subtitles(u: float, v: float) -> float:
    box = sd_hollow_rect(u, v, 3.0, 5.0, 21.0, 19.0, r=2.0, t=1.6)
    l1 = sd_seg(u, v, 6.0, 12.0, 9.0, 12.0, 0.8)
    l2 = sd_seg(u, v, 11.5, 12.0, 18.0, 12.0, 0.8)
    l3 = sd_seg(u, v, 6.0, 15.2, 13.5, 15.2, 0.8)
    l4 = sd_seg(u, v, 16.0, 15.2, 18.0, 15.2, 0.8)
    return op_u(box, l1, l2, l3, l4)


def _sdf_comment(u: float, v: float) -> float:
    bubble = sd_hollow_rect(u, v, 3.2, 4.0, 20.8, 16.5, r=2.0, t=1.6)
    tail = sd_poly(u, v, [(5.5, 16.2), (5.5, 20.5), (10.0, 16.2)])
    # Clear inner corner where tail meets bubble stroke
    l1 = sd_seg(u, v, 6.8, 8.6, 17.2, 8.6, 0.75)
    l2 = sd_seg(u, v, 6.8, 11.8, 14.0, 11.8, 0.75)
    return op_u(bubble, tail, l1, l2)


def _sdf_auto_awesome(u: float, v: float) -> float:
    s1 = sd_poly(u, v, _star_poly(10.5, 12.0, 4, 8.2, 2.2)) - 0.15
    s2 = sd_poly(u, v, _star_poly(18.5, 6.0, 4, 3.5, 1.0)) - 0.1
    s3 = sd_poly(u, v, _star_poly(18.0, 18.0, 4, 2.8, 0.8)) - 0.1
    return op_u(s1, s2, s3)


def _sdf_video_settings(u: float, v: float) -> float:
    frame = sd_hollow_rect(u, v, 3.0, 4.5, 19.5, 16.5, r=1.8, t=1.6)
    play = sd_poly(u, v, [(9.0, 7.8), (14.2, 10.5), (9.0, 13.2)]) - 0.3
    gx, gy = 18.0, 17.5
    gear_ring = sd_ring(u, v, gx, gy, 2.8, 1.4)
    teeth = [
        sd_seg(
            u, v,
            gx + 2.8 * math.cos(k * math.pi / 3.0),
            gy + 2.8 * math.sin(k * math.pi / 3.0),
            gx + 4.3 * math.cos(k * math.pi / 3.0),
            gy + 4.3 * math.sin(k * math.pi / 3.0),
            0.7,
        )
        for k in range(6)
    ]
    gear = op_sub(op_u(gear_ring, *teeth), sd_circle(u, v, gx, gy, 1.2))
    cleared_frame = op_sub(frame, sd_circle(u, v, gx, gy, 4.8))
    return op_u(cleared_frame, play, gear)


def _sdf_movie_filter(u: float, v: float) -> float:
    top_bar = sd_rect(u, v, 3.5, 5.0, 20.5, 8.5, r=0.8)
    s1 = sd_poly(u, v, [(6.5, 4.5), (9.0, 4.5), (7.5, 8.8), (5.0, 8.8)])
    s2 = sd_poly(u, v, [(11.2, 4.5), (13.7, 4.5), (12.2, 8.8), (9.7, 8.8)])
    s3 = sd_poly(u, v, [(15.9, 4.5), (18.4, 4.5), (16.9, 8.8), (14.4, 8.8)])
    clapper = op_sub(top_bar, op_u(s1, s2, s3))
    body = sd_hollow_rect(u, v, 3.5, 8.5, 20.5, 19.5, r=1.5, t=1.6)
    spark = sd_poly(u, v, _star_poly(12.0, 14.0, 4, 3.8, 1.1))
    return op_u(clapper, body, spark)


def _sdf_hd(u: float, v: float) -> float:
    box = sd_hollow_rect(u, v, 3.0, 5.0, 21.0, 19.0, r=2.0, t=1.6)
    h_left = sd_seg(u, v, 6.5, 8.5, 6.5, 15.5, 0.85)
    h_right = sd_seg(u, v, 10.5, 8.5, 10.5, 15.5, 0.85)
    h_mid = sd_seg(u, v, 6.5, 12.0, 10.5, 12.0, 0.85)
    d_stem = sd_seg(u, v, 13.5, 8.5, 13.5, 15.5, 0.85)
    d_arc = sd_arc(u, v, 14.0, 12.0, 3.5, -math.pi * 0.5, math.pi * 0.5, 1.7)
    return op_u(box, h_left, h_right, h_mid, d_stem, d_arc)


def _sdf_speed(u: float, v: float) -> float:
    arc = sd_arc(u, v, 12.0, 14.5, 8.5, -math.pi * 0.95, -math.pi * 0.05, 1.8)
    needle = sd_seg(u, v, 12.0, 14.5, 16.8, 9.2, 0.9)
    hub = sd_circle(u, v, 12.0, 14.5, 1.8)
    return op_u(arc, needle, hub)


def _sdf_star(u: float, v: float) -> float:
    return sd_poly(u, v, _star_poly(12.0, 12.3, 5, 9.4, 4.0)) - 0.35


def _sdf_arrow_back(u: float, v: float) -> float:
    return op_u(
        sd_seg(u, v, 5.5, 12.0, 19.2, 12.0, 1.0),
        sd_seg(u, v, 11.2, 6.2, 5.2, 12.0, 1.0),
        sd_seg(u, v, 5.2, 12.0, 11.2, 17.8, 1.0),
    )


def _sdf_arrow_forward(u: float, v: float) -> float:
    return op_u(
        sd_seg(u, v, 4.8, 12.0, 18.5, 12.0, 1.0),
        sd_seg(u, v, 12.8, 6.2, 18.8, 12.0, 1.0),
        sd_seg(u, v, 18.8, 12.0, 12.8, 17.8, 1.0),
    )


def _sdf_check_circle(u: float, v: float) -> float:
    circ = sd_circle(u, v, 12.0, 12.0, 9.5)
    chk = op_u(sd_seg(u, v, 7.6, 12.2, 10.6, 15.2, 1.0), sd_seg(u, v, 10.6, 15.2, 16.6, 9.0, 1.0))
    return op_sub(circ, chk)


def _sdf_check(u: float, v: float) -> float:
    return op_u(sd_seg(u, v, 5.0, 12.5, 9.8, 17.2, 1.15), sd_seg(u, v, 9.8, 17.2, 19.2, 7.2, 1.15))


def _sdf_close(u: float, v: float) -> float:
    return op_u(sd_seg(u, v, 6.0, 6.0, 18.0, 18.0, 1.1), sd_seg(u, v, 18.0, 6.0, 6.0, 18.0, 1.1))


def _sdf_warning(u: float, v: float) -> float:
    tri = sd_poly(u, v, [(12.0, 3.5), (21.2, 19.5), (2.8, 19.5)]) - 0.7
    ex_bar = sd_seg(u, v, 12.0, 9.0, 12.0, 13.5, 0.95)
    ex_dot = sd_circle(u, v, 12.0, 16.5, 1.05)
    return op_sub(tri, op_u(ex_bar, ex_dot))


def _sdf_info(u: float, v: float) -> float:
    return op_u(
        sd_ring(u, v, 12.0, 12.0, 9.2, 1.7),
        sd_circle(u, v, 12.0, 7.6, 1.1),
        sd_seg(u, v, 12.0, 10.6, 12.0, 16.5, 1.0),
    )


def _sdf_delete_forever(u: float, v: float) -> float:
    lid = sd_seg(u, v, 5.5, 6.2, 18.5, 6.2, 0.95)
    handle = sd_seg(u, v, 9.5, 4.2, 14.5, 4.2, 0.85)
    bin_body = sd_poly(u, v, [(6.5, 7.5), (17.5, 7.5), (16.5, 20.2), (7.5, 20.2)]) - 0.5
    x_mark = op_u(sd_seg(u, v, 9.5, 11.0, 14.5, 16.5, 0.9), sd_seg(u, v, 14.5, 11.0, 9.5, 16.5, 0.9))
    return op_u(lid, handle, op_sub(bin_body, x_mark))


def _sdf_sync(u: float, v: float) -> float:
    a1 = sd_arc(u, v, 12.0, 12.0, 7.2, -0.85 * math.pi, -0.15 * math.pi, 1.7)
    a2 = sd_arc(u, v, 12.0, 12.0, 7.2, 0.15 * math.pi, 0.85 * math.pi, 1.7)
    h1 = sd_poly(u, v, [(18.4, 5.2), (19.2, 10.0), (14.4, 9.2)]) - 0.25
    h2 = sd_poly(u, v, [(5.6, 18.8), (4.8, 14.0), (9.6, 14.8)]) - 0.25
    return op_u(a1, a2, h1, h2)


def _sdf_refresh(u: float, v: float) -> float:
    arc = sd_arc(u, v, 12.0, 12.0, 7.2, -0.75 * math.pi, 0.85 * math.pi, 1.8)
    head = sd_poly(u, v, [(17.8, 4.8), (19.0, 9.8), (14.0, 9.2)]) - 0.3
    return op_u(arc, head)


def _sdf_desktop_windows(u: float, v: float) -> float:
    return op_u(
        sd_hollow_rect(u, v, 3.0, 4.0, 21.0, 16.5, r=1.8, t=1.7),
        sd_seg(u, v, 12.0, 16.5, 12.0, 20.0, 1.1),
        sd_seg(u, v, 7.5, 20.0, 16.5, 20.0, 0.95),
    )


def _sdf_smartphone(u: float, v: float) -> float:
    return op_u(
        sd_hollow_rect(u, v, 6.8, 2.8, 17.2, 21.2, r=1.8, t=1.6),
        sd_seg(u, v, 10.5, 5.2, 13.5, 5.2, 0.55),
        sd_circle(u, v, 12.0, 18.6, 0.9),
    )


def _sdf_hard_drive(u: float, v: float) -> float:
    return op_u(
        sd_hollow_rect(u, v, 4.0, 5.0, 20.0, 19.0, r=2.0, t=1.6),
        sd_seg(u, v, 4.5, 14.5, 19.5, 14.5, 0.8),
        sd_circle(u, v, 16.8, 16.8, 0.95),
        sd_ring(u, v, 12.0, 9.8, 2.8, 1.2),
    )


def _sdf_cloud_shape(u: float, v: float) -> float:
    return op_u(
        sd_circle(u, v, 9.2, 12.2, 4.2),
        sd_circle(u, v, 12.5, 9.5, 4.5),
        sd_circle(u, v, 16.0, 12.8, 3.6),
        sd_rect(u, v, 6.5, 12.0, 17.5, 16.4, r=2.0),
    )


def _sdf_cloud_hollow(u: float, v: float, t: float = 1.7) -> float:
    outer = _sdf_cloud_shape(u, v)
    return op_sub(outer, outer + t)


def _sdf_cloud_download(u: float, v: float) -> float:
    cloud = _sdf_cloud_hollow(u, v, 1.6)
    shaft = sd_seg(u, v, 12.0, 10.5, 12.0, 17.8, 0.95)
    head = sd_poly(u, v, [(8.6, 15.2), (15.4, 15.2), (12.0, 19.2)]) - 0.2
    clear = op_u(sd_seg(u, v, 12.0, 10.5, 12.0, 18.0, 1.8), sd_circle(u, v, 12.0, 16.8, 3.2))
    return op_u(op_sub(cloud, clear), shaft, head)


def _sdf_phonelink_off(u: float, v: float) -> float:
    desk = sd_hollow_rect(u, v, 3.5, 5.5, 16.5, 15.5, r=1.5, t=1.5)
    phone = sd_hollow_rect(u, v, 15.0, 9.5, 20.5, 18.5, r=1.2, t=1.4)
    slash_mask = sd_seg(u, v, 3.5, 4.0, 20.5, 20.0, 2.2)
    slash = sd_seg(u, v, 3.5, 4.0, 20.5, 20.0, 1.1)
    return op_u(op_sub(op_u(desk, phone), slash_mask), slash)


def _sdf_power_settings_new(u: float, v: float) -> float:
    arc = sd_arc(u, v, 12.0, 12.5, 7.2, -0.28 * math.pi, 1.28 * math.pi, 1.8)
    bar = sd_seg(u, v, 12.0, 3.8, 12.0, 12.0, 1.1)
    return op_u(arc, bar)


def _sdf_radar(u: float, v: float) -> float:
    return op_u(
        sd_ring(u, v, 12.0, 12.0, 8.8, 1.5),
        sd_ring(u, v, 12.0, 12.0, 5.0, 1.4),
        sd_circle(u, v, 12.0, 12.0, 1.6),
        sd_seg(u, v, 12.0, 12.0, 18.2, 5.8, 0.9),
    )


def _sdf_schedule(u: float, v: float) -> float:
    return op_u(
        sd_ring(u, v, 12.0, 12.0, 9.0, 1.7),
        sd_seg(u, v, 12.0, 12.0, 12.0, 6.8, 0.95),
        sd_seg(u, v, 12.0, 12.0, 16.2, 14.4, 0.95),
    )


def _sdf_tune(u: float, v: float) -> float:
    items = []
    for ky, kx in ((6.5, 8.5), (12.0, 15.5), (17.5, 10.0)):
        track = sd_seg(u, v, 4.0, ky, 20.0, ky, 0.75)
        gap = sd_rect(u, v, kx - 2.1, ky - 2.5, kx + 2.1, ky + 2.5)
        knob = sd_rect(u, v, kx - 1.1, ky - 2.3, kx + 1.1, ky + 2.3, r=0.6)
        items.append(op_u(op_sub(track, gap), knob))
    return op_u(*items)


def _sdf_key(u: float, v: float) -> float:
    return op_u(
        sd_ring(u, v, 7.5, 12.0, 4.0, 1.7),
        sd_seg(u, v, 11.2, 12.0, 20.5, 12.0, 1.0),
        sd_seg(u, v, 16.5, 12.0, 16.5, 15.8, 1.0),
        sd_seg(u, v, 19.5, 12.0, 19.5, 15.8, 1.0),
    )


def _sdf_link(u: float, v: float) -> float:
    left = sd_hollow_rect(u, v, 3.2, 8.2, 11.8, 15.8, r=3.8, t=1.6)
    right = sd_hollow_rect(u, v, 12.2, 8.2, 20.8, 15.8, r=3.8, t=1.6)
    bridge = sd_seg(u, v, 8.5, 12.0, 15.5, 12.0, 1.0)
    return op_u(left, right, bridge)


def _sdf_edit(u: float, v: float) -> float:
    body = sd_poly(u, v, [(15.8, 4.2), (19.8, 8.2), (8.8, 19.2), (4.8, 15.2)])
    tip = sd_poly(u, v, [(4.8, 15.2), (8.8, 19.2), (3.8, 20.2)])
    collar = sd_seg(u, v, 14.2, 5.8, 18.2, 9.8, 0.55)
    return op_sub(op_u(body, tip), collar)


def _sdf_backspace(u: float, v: float) -> float:
    tag = sd_poly(u, v, [(8.5, 5.5), (20.5, 5.5), (20.5, 18.5), (8.5, 18.5), (3.5, 12.0)]) - 0.5
    x_mark = op_u(sd_seg(u, v, 11.2, 9.2, 16.4, 14.8, 0.95), sd_seg(u, v, 16.4, 9.2, 11.2, 14.8, 0.95))
    return op_sub(tag, x_mark)


def _sdf_keyboard(u: float, v: float) -> float:
    frame = sd_hollow_rect(u, v, 2.8, 5.5, 21.2, 18.5, r=1.8, t=1.6)
    dots = [
        sd_circle(u, v, kx, ky, 0.9)
        for kx in (6.5, 9.25, 12.0, 14.75, 17.5)
        for ky in (9.2, 12.0)
    ]
    space = sd_seg(u, v, 7.8, 15.2, 16.2, 15.2, 0.85)
    return op_u(frame, space, *dots)


def _sdf_keyboard_capslock(u: float, v: float) -> float:
    arrow = sd_poly(u, v, [(12.0, 4.5), (19.2, 11.8), (15.2, 11.8), (15.2, 15.5), (8.8, 15.5), (8.8, 11.8), (4.8, 11.8)]) - 0.4
    bar = sd_seg(u, v, 8.5, 18.5, 15.5, 18.5, 1.0)
    return op_u(arrow, bar)


def _sdf_space_bar(u: float, v: float) -> float:
    return op_u(
        sd_seg(u, v, 4.0, 10.5, 4.0, 15.5, 1.05),
        sd_seg(u, v, 4.0, 15.5, 20.0, 15.5, 1.05),
        sd_seg(u, v, 20.0, 10.5, 20.0, 15.5, 1.05),
    )


def _sdf_language(u: float, v: float) -> float:
    outer = sd_ring(u, v, 12.0, 12.0, 9.0, 1.6)
    m_left = sd_arc(u, v, 5.0, 12.0, 11.4, -0.91, 0.91, 1.35)
    m_right = sd_arc(u, v, 19.0, 12.0, 11.4, math.pi - 0.91, math.pi + 0.91, 1.35)
    m_center = sd_seg(u, v, 12.0, 3.2, 12.0, 20.8, 0.75)
    eq = sd_seg(u, v, 3.5, 12.0, 20.5, 12.0, 0.8)
    p1 = sd_seg(u, v, 4.6, 7.8, 19.4, 7.8, 0.75)
    p2 = sd_seg(u, v, 4.6, 16.2, 19.4, 16.2, 0.75)
    return op_u(outer, m_left, m_right, m_center, eq, p1, p2)


def _sdf_expand_less(u: float, v: float) -> float:
    return op_u(sd_seg(u, v, 5.8, 15.2, 12.0, 8.8, 1.15), sd_seg(u, v, 12.0, 8.8, 18.2, 15.2, 1.15))


def _sdf_expand_more(u: float, v: float) -> float:
    return op_u(sd_seg(u, v, 5.8, 8.8, 12.0, 15.2, 1.15), sd_seg(u, v, 12.0, 15.2, 18.2, 8.8, 1.15))


def _sdf_swap_vert(u: float, v: float) -> float:
    up_stem = sd_seg(u, v, 8.5, 5.5, 8.5, 15.0, 0.95)
    up_l = sd_seg(u, v, 5.2, 8.8, 8.5, 5.5, 0.95)
    up_r = sd_seg(u, v, 8.5, 5.5, 11.8, 8.8, 0.95)
    dn_stem = sd_seg(u, v, 15.5, 9.0, 15.5, 18.5, 0.95)
    dn_l = sd_seg(u, v, 12.2, 15.2, 15.5, 18.5, 0.95)
    dn_r = sd_seg(u, v, 15.5, 18.5, 18.8, 15.2, 0.95)
    return op_u(up_stem, up_l, up_r, dn_stem, dn_l, dn_r)


# Group E: 31 additional Stitch HTML icons
def _sdf_auto_fix_high(u: float, v: float) -> float:
    wand = sd_seg(u, v, 4.8, 19.2, 15.2, 8.8, 1.2)
    s1 = sd_poly(u, v, _star_poly(17.5, 6.5, 4, 4.2, 1.2)) - 0.1
    s2 = sd_poly(u, v, _star_poly(10.0, 5.5, 4, 2.4, 0.7))
    s3 = sd_poly(u, v, _star_poly(19.0, 14.0, 4, 2.4, 0.7))
    return op_u(wand, s1, s2, s3)


def _sdf_bolt(u: float, v: float) -> float:
    return sd_poly(u, v, [(13.5, 3.0), (6.2, 13.0), (11.5, 13.0), (10.2, 21.0), (17.8, 10.5), (12.5, 10.5)]) - 0.35


def _sdf_cloud(u: float, v: float) -> float:
    return _sdf_cloud_shape(u, v)


def _sdf_cloud_done(u: float, v: float) -> float:
    chk = op_u(sd_seg(u, v, 9.0, 12.5, 11.2, 14.8, 0.9), sd_seg(u, v, 11.2, 14.8, 15.6, 10.2, 0.9))
    return op_sub(_sdf_cloud_shape(u, v), chk)


def _sdf_cloud_queue(u: float, v: float) -> float:
    return _sdf_cloud_hollow(u, v, 1.7)


def _sdf_cloud_sync(u: float, v: float) -> float:
    cloud = _sdf_cloud_hollow(u, v, 1.55)
    a1 = sd_arc(u, v, 12.0, 13.0, 2.7, -0.8 * math.pi, -0.15 * math.pi, 1.2)
    a2 = sd_arc(u, v, 12.0, 13.0, 2.7, 0.2 * math.pi, 0.85 * math.pi, 1.2)
    h1 = sd_poly(u, v, [(14.6, 10.8), (15.0, 13.2), (12.8, 12.6)])
    h2 = sd_poly(u, v, [(9.4, 15.2), (9.0, 12.8), (11.2, 13.4)])
    return op_u(cloud, a1, a2, h1, h2)


def _sdf_delete(u: float, v: float) -> float:
    lid = sd_seg(u, v, 5.5, 6.2, 18.5, 6.2, 0.95)
    handle = sd_seg(u, v, 9.5, 4.2, 14.5, 4.2, 0.85)
    bin_body = sd_poly(u, v, [(6.5, 7.5), (17.5, 7.5), (16.5, 20.2), (7.5, 20.2)]) - 0.5
    flutes = op_u(sd_seg(u, v, 10.0, 10.5, 10.0, 17.2, 0.75), sd_seg(u, v, 14.0, 10.5, 14.0, 17.2, 0.75))
    return op_u(lid, handle, op_sub(bin_body, flutes))


def _sdf_dns(u: float, v: float) -> float:
    r1 = sd_hollow_rect(u, v, 3.5, 4.5, 20.5, 10.8, r=1.5, t=1.5)
    r2 = sd_hollow_rect(u, v, 3.5, 13.2, 20.5, 19.5, r=1.5, t=1.5)
    d1 = sd_circle(u, v, 7.0, 7.6, 1.0)
    d2 = sd_circle(u, v, 7.0, 16.4, 1.0)
    return op_u(r1, r2, d1, d2)


def _sdf_download_done(u: float, v: float) -> float:
    chk = op_u(sd_seg(u, v, 5.5, 10.8, 9.8, 15.0, 1.1), sd_seg(u, v, 9.8, 15.0, 18.5, 6.2, 1.1))
    bar = sd_seg(u, v, 5.5, 19.0, 18.5, 19.0, 1.05)
    return op_u(chk, bar)


def _sdf_downloading(u: float, v: float) -> float:
    main_arc = sd_arc(u, v, 12.0, 12.0, 9.0, -0.15 * math.pi, 1.15 * math.pi, 1.6)
    dash1 = sd_arc(u, v, 12.0, 12.0, 9.0, -0.80 * math.pi, -0.62 * math.pi, 1.6)
    dash2 = sd_arc(u, v, 12.0, 12.0, 9.0, -0.55 * math.pi, -0.37 * math.pi, 1.6)
    dash3 = sd_arc(u, v, 12.0, 12.0, 9.0, -0.32 * math.pi, -0.22 * math.pi, 1.6)
    shaft = sd_seg(u, v, 12.0, 7.2, 12.0, 15.2, 1.0)
    head = sd_poly(u, v, [(8.6, 12.6), (15.4, 12.6), (12.0, 16.8)]) - 0.25
    return op_u(main_arc, dash1, dash2, dash3, shaft, head)


def _sdf_edit_road(u: float, v: float) -> float:
    left_lane = sd_seg(u, v, 4.5, 4.5, 4.5, 19.5, 0.9)
    right_lane = sd_seg(u, v, 10.5, 4.5, 10.5, 12.5, 0.9)
    d1 = sd_seg(u, v, 7.5, 5.2, 7.5, 7.8, 0.8)
    d2 = sd_seg(u, v, 7.5, 10.8, 7.5, 13.4, 0.8)
    d3 = sd_seg(u, v, 7.5, 16.4, 7.5, 19.0, 0.8)
    pen_body = sd_poly(u, v, [(18.5, 11.0), (20.5, 13.0), (15.0, 18.5), (13.0, 16.5)])
    pen_tip = sd_poly(u, v, [(13.0, 16.5), (15.0, 18.5), (12.2, 19.5)])
    return op_u(left_lane, right_lane, d1, d2, d3, pen_body, pen_tip)


def _sdf_folder_special(u: float, v: float) -> float:
    folder = sd_poly(u, v, [(3.0, 5.5), (9.5, 5.5), (11.5, 7.5), (21.0, 7.5), (21.0, 19.0), (3.0, 19.0)]) - 0.5
    star = sd_poly(u, v, _star_poly(15.0, 13.2, 5, 3.6, 1.5)) - 0.15
    return op_sub(folder, star)


def _sdf_font_download(u: float, v: float) -> float:
    box = sd_hollow_rect(u, v, 3.5, 3.5, 20.5, 20.5, r=2.0, t=1.6)
    a_l = sd_seg(u, v, 8.2, 16.5, 12.0, 7.2, 0.95)
    a_r = sd_seg(u, v, 12.0, 7.2, 15.8, 16.5, 0.95)
    a_bar = sd_seg(u, v, 9.5, 13.5, 14.5, 13.5, 0.9)
    return op_u(box, a_l, a_r, a_bar)


def _sdf_format_list_numbered(u: float, v: float) -> float:
    items = []
    for y_row in (6.5, 12.0, 17.5):
        items.append(sd_seg(u, v, 3.8, y_row, 5.8, y_row, 0.85))
        items.append(sd_seg(u, v, 9.0, y_row, 20.0, y_row, 0.9))
    return op_u(*items)


def _sdf_graphic_eq(u: float, v: float) -> float:
    bars = [
        sd_seg(u, v, x_pos, 12.0 - half_h, x_pos, 12.0 + half_h, 0.95)
        for x_pos, half_h in ((5.0, 2.5), (8.5, 5.2), (12.0, 8.2), (15.5, 5.2), (19.0, 2.5))
    ]
    return op_u(*bars)


def _sdf_high_quality(u: float, v: float) -> float:
    box = sd_hollow_rect(u, v, 3.0, 5.0, 21.0, 19.0, r=2.0, t=1.6)
    h_l = sd_seg(u, v, 6.2, 8.8, 6.2, 15.2, 0.8)
    h_r = sd_seg(u, v, 9.8, 8.8, 9.8, 15.2, 0.8)
    h_m = sd_seg(u, v, 6.2, 12.0, 9.8, 12.0, 0.8)
    q_ring = sd_ring(u, v, 15.2, 12.0, 2.8, 1.4)
    q_tail = sd_seg(u, v, 16.0, 13.2, 18.0, 15.8, 0.75)
    return op_u(box, h_l, h_r, h_m, q_ring, q_tail)


def _sdf_history(u: float, v: float) -> float:
    arc = sd_arc(u, v, 12.5, 12.0, 8.2, -0.75 * math.pi, 0.90 * math.pi, 1.6)
    head = sd_poly(u, v, [(4.2, 6.2), (4.0, 11.2), (8.8, 9.8)]) - 0.25
    h1 = sd_seg(u, v, 12.5, 12.0, 12.5, 7.5, 0.9)
    h2 = sd_seg(u, v, 12.5, 12.0, 16.0, 14.2, 0.9)
    return op_u(arc, head, h1, h2)


def _sdf_keyboard_double_arrow_up(u: float, v: float) -> float:
    c1 = op_u(sd_seg(u, v, 6.2, 11.2, 12.0, 5.6, 1.1), sd_seg(u, v, 12.0, 5.6, 17.8, 11.2, 1.1))
    c2 = op_u(sd_seg(u, v, 6.2, 17.2, 12.0, 11.6, 1.1), sd_seg(u, v, 12.0, 11.6, 17.8, 17.2, 1.1))
    return op_u(c1, c2)


def _sdf_lan(u: float, v: float) -> float:
    n_top = sd_rect(u, v, 9.0, 3.5, 15.0, 8.0, r=0.8)
    n_l = sd_rect(u, v, 4.0, 16.0, 10.0, 20.5, r=0.8)
    n_r = sd_rect(u, v, 14.0, 16.0, 20.0, 20.5, r=0.8)
    b1 = sd_seg(u, v, 12.0, 8.0, 12.0, 12.0, 0.85)
    b2 = sd_seg(u, v, 7.0, 12.0, 17.0, 12.0, 0.85)
    b3 = sd_seg(u, v, 7.0, 12.0, 7.0, 16.0, 0.85)
    b4 = sd_seg(u, v, 17.0, 12.0, 17.0, 16.0, 0.85)
    return op_u(n_top, n_l, n_r, b1, b2, b3, b4)


def _sdf_movie(u: float, v: float) -> float:
    outer = sd_rect(u, v, 3.5, 4.5, 20.5, 19.5, r=1.6)
    s1 = sd_poly(u, v, [(6.0, 4.3), (8.5, 4.3), (7.2, 8.8), (4.7, 8.8)])
    s2 = sd_poly(u, v, [(10.7, 4.3), (13.2, 4.3), (11.9, 8.8), (9.4, 8.8)])
    s3 = sd_poly(u, v, [(15.4, 4.3), (17.9, 4.3), (16.6, 8.8), (14.1, 8.8)])
    inner = sd_rect(u, v, 5.2, 10.2, 18.8, 17.8, r=0.6)
    return op_sub(outer, op_u(s1, s2, s3, inner))


def _sdf_play_circle(u: float, v: float) -> float:
    circ = sd_circle(u, v, 12.0, 12.0, 9.5)
    tri = sd_poly(u, v, [(9.5, 7.8), (16.8, 12.0), (9.5, 16.2)]) - 0.3
    return op_sub(circ, tri)


def _sdf_progress_activity(u: float, v: float) -> float:
    return sd_arc(u, v, 12.0, 12.0, 8.2, -0.5 * math.pi, 0.95 * math.pi, 2.4)


def _sdf_restore(u: float, v: float) -> float:
    arc = sd_arc(u, v, 12.5, 12.0, 8.2, -0.75 * math.pi, 0.90 * math.pi, 1.6)
    head = sd_poly(u, v, [(4.2, 6.2), (4.0, 11.2), (8.8, 9.8)]) - 0.25
    dot = sd_circle(u, v, 12.5, 12.0, 2.0)
    return op_u(arc, head, dot)


def _sdf_router(u: float, v: float) -> float:
    box = sd_hollow_rect(u, v, 3.5, 13.0, 20.5, 19.5, r=1.8, t=1.6)
    ant1 = sd_seg(u, v, 14.5, 13.0, 14.5, 6.0, 0.9)
    ant2 = sd_seg(u, v, 18.0, 13.0, 18.0, 7.5, 0.9)
    leds = [sd_circle(u, v, lx, 16.2, 0.85) for lx in (6.8, 9.5, 12.2)]
    return op_u(box, ant1, ant2, *leds)


def _sdf_sensors(u: float, v: float) -> float:
    core = sd_circle(u, v, 12.0, 12.0, 2.2)
    r1 = sd_arc(u, v, 12.0, 12.0, 5.4, -0.28 * math.pi, 0.28 * math.pi, 1.6)
    r2 = sd_arc(u, v, 12.0, 12.0, 8.6, -0.28 * math.pi, 0.28 * math.pi, 1.6)
    l1 = sd_arc(u, v, 12.0, 12.0, 5.4, 0.72 * math.pi, 1.28 * math.pi, 1.6)
    l2 = sd_arc(u, v, 12.0, 12.0, 8.6, 0.72 * math.pi, 1.28 * math.pi, 1.6)
    return op_u(core, r1, r2, l1, l2)


def _sdf_storage(u: float, v: float) -> float:
    bars = []
    for y0, y1 in ((4.0, 8.0), (10.0, 14.0), (16.0, 20.0)):
        b = sd_rect(u, v, 3.5, y0, 20.5, y1, r=1.0)
        led = sd_circle(u, v, 6.0, (y0 + y1) * 0.5, 0.85)
        bars.append(op_sub(b, led))
    return op_u(*bars)


def _sdf_translate(u: float, v: float) -> float:
    a1 = sd_seg(u, v, 4.2, 17.5, 7.5, 8.0, 0.85)
    a2 = sd_seg(u, v, 7.5, 8.0, 10.8, 17.5, 0.85)
    a3 = sd_seg(u, v, 5.4, 14.2, 9.6, 14.2, 0.8)
    w1 = sd_seg(u, v, 15.5, 5.0, 15.5, 7.5, 0.8)
    w2 = sd_seg(u, v, 12.0, 8.2, 19.8, 8.2, 0.8)
    w3 = sd_seg(u, v, 18.2, 8.5, 12.5, 17.8, 0.85)
    w4 = sd_seg(u, v, 13.5, 10.5, 19.8, 18.2, 0.85)
    return op_u(a1, a2, a3, w1, w2, w3, w4)


def _sdf_unfold_more(u: float, v: float) -> float:
    top = op_u(sd_seg(u, v, 8.0, 9.5, 12.0, 5.5, 1.05), sd_seg(u, v, 12.0, 5.5, 16.0, 9.5, 1.05))
    bot = op_u(sd_seg(u, v, 8.0, 14.5, 12.0, 18.5, 1.05), sd_seg(u, v, 12.0, 18.5, 16.0, 14.5, 1.05))
    return op_u(top, bot)


def _sdf_videocam(u: float, v: float) -> float:
    body = sd_rect(u, v, 3.5, 6.5, 15.2, 17.5, r=1.8)
    cone = sd_poly(u, v, [(15.2, 10.2), (20.5, 6.8), (20.5, 17.2), (15.2, 13.8)]) - 0.3
    return op_u(body, cone)


def _sdf_wifi_tethering(u: float, v: float) -> float:
    core = sd_circle(u, v, 12.0, 12.5, 1.8)
    a1 = sd_arc(u, v, 12.0, 12.5, 5.2, -1.22 * math.pi, 0.22 * math.pi, 1.6)
    a2 = sd_arc(u, v, 12.0, 12.5, 8.6, -1.22 * math.pi, 0.22 * math.pi, 1.6)
    return op_u(core, a1, a2)


ICON_SDFS = {
    # Group A: Rail & Shell (12)
    "tv_gen": _sdf_tv_gen,
    "explore": _sdf_explore,
    "calendar_today": _sdf_calendar_today,
    "search": _sdf_search,
    "bookmark": _sdf_bookmark,
    "bookmark_add": _sdf_bookmark_add,
    "bookmark_added": _sdf_bookmark_added,
    "download": _sdf_download,
    "settings": _sdf_settings,
    "memory": _sdf_memory,
    "person": _sdf_person,
    "wifi": _sdf_wifi,
    # Group B: Player & Media (12)
    "play_arrow": _sdf_play_arrow,
    "pause": _sdf_pause,
    "skip_next": _sdf_skip_next,
    "skip_previous": _sdf_skip_previous,
    "volume_up": _sdf_volume_up,
    "subtitles": _sdf_subtitles,
    "comment": _sdf_comment,
    "auto_awesome": _sdf_auto_awesome,
    "video_settings": _sdf_video_settings,
    "movie_filter": _sdf_movie_filter,
    "hd": _sdf_hd,
    "speed": _sdf_speed,
    # Group C: Status & Actions (23)
    "star": _sdf_star,
    "arrow_back": _sdf_arrow_back,
    "arrow_forward": _sdf_arrow_forward,
    "check_circle": _sdf_check_circle,
    "check": _sdf_check,
    "close": _sdf_close,
    "warning": _sdf_warning,
    "info": _sdf_info,
    "delete_forever": _sdf_delete_forever,
    "sync": _sdf_sync,
    "refresh": _sdf_refresh,
    "desktop_windows": _sdf_desktop_windows,
    "smartphone": _sdf_smartphone,
    "hard_drive": _sdf_hard_drive,
    "cloud_download": _sdf_cloud_download,
    "phonelink_off": _sdf_phonelink_off,
    "power_settings_new": _sdf_power_settings_new,
    "radar": _sdf_radar,
    "schedule": _sdf_schedule,
    "tune": _sdf_tune,
    "key": _sdf_key,
    "link": _sdf_link,
    "edit": _sdf_edit,
    # Group D: Keyboard & Expanders (8)
    "backspace": _sdf_backspace,
    "keyboard": _sdf_keyboard,
    "keyboard_capslock": _sdf_keyboard_capslock,
    "space_bar": _sdf_space_bar,
    "language": _sdf_language,
    "expand_less": _sdf_expand_less,
    "expand_more": _sdf_expand_more,
    "swap_vert": _sdf_swap_vert,
    # Group E: 31 Additional Stitch HTML Icons
    "auto_fix_high": _sdf_auto_fix_high,
    "bolt": _sdf_bolt,
    "calendar_month": _sdf_calendar_month,
    "cloud": _sdf_cloud,
    "cloud_done": _sdf_cloud_done,
    "cloud_queue": _sdf_cloud_queue,
    "cloud_sync": _sdf_cloud_sync,
    "delete": _sdf_delete,
    "dns": _sdf_dns,
    "download_done": _sdf_download_done,
    "downloading": _sdf_downloading,
    "edit_road": _sdf_edit_road,
    "folder_special": _sdf_folder_special,
    "font_download": _sdf_font_download,
    "format_list_numbered": _sdf_format_list_numbered,
    "graphic_eq": _sdf_graphic_eq,
    "high_quality": _sdf_high_quality,
    "history": _sdf_history,
    "keyboard_double_arrow_up": _sdf_keyboard_double_arrow_up,
    "lan": _sdf_lan,
    "movie": _sdf_movie,
    "play_circle": _sdf_play_circle,
    "progress_activity": _sdf_progress_activity,
    "restore": _sdf_restore,
    "router": _sdf_router,
    "sensors": _sdf_sensors,
    "storage": _sdf_storage,
    "translate": _sdf_translate,
    "unfold_more": _sdf_unfold_more,
    "videocam": _sdf_videocam,
    "wifi_tethering": _sdf_wifi_tethering,
}


def generate_roku_icons(roku_img_dir: str):
    icons_dir = os.path.join(roku_img_dir, "icons")
    os.makedirs(icons_dir, exist_ok=True)

    for name, sdf_fn in ICON_SDFS.items():
        def make_px(fn):
            def px(x: int, y: int, w: int, h: int):
                u = (x + 0.5) / 48.0 * 24.0
                v = (y + 0.5) / 48.0 * 24.0
                d24 = fn(u, v)
                alpha = int(round(max(0.0, min(1.0, 0.5 - d24 * 2.0)) * 255.0))
                return (255, 255, 255, alpha)
            return px
        write_png(os.path.join(icons_dir, f"{name}.png"), 48, 48, make_px(sdf_fn))

    # 3 UI Primitives
    def dot_16_px(x: int, y: int, w: int, h: int):
        d = math.hypot(x - 7.5, y - 7.5) - 6.0
        alpha = int(round(max(0.0, min(1.0, 0.5 - d)) * 255.0))
        return (255, 255, 255, alpha)

    def bar_pill_px(x: int, y: int, w: int, h: int):
        d = _sd_centered_box(x - 5.5, y - 13.5, 4.5, 12.5, 4.5)
        alpha = int(round(max(0.0, min(1.0, 0.5 - d)) * 255.0))
        return (255, 255, 255, alpha)

    def circle_56_px(x: int, y: int, w: int, h: int):
        d = math.hypot(x - 27.5, y - 27.5) - 26.5
        alpha = int(round(max(0.0, min(1.0, 0.5 - d)) * 255.0))
        return (255, 255, 255, alpha)

    write_png(os.path.join(icons_dir, "dot_16.png"), 16, 16, dot_16_px)
    write_png(os.path.join(icons_dir, "bar_pill_12x28.png"), 12, 28, bar_pill_px)
    write_png(os.path.join(icons_dir, "circle_56.png"), 56, 56, circle_56_px)


def main():
    roku_img = os.path.join(ROOT, "roku-channel", "images")
    write_png(os.path.join(roku_img, "icon_focus_fhd.png"), 540, 405, banner_icon_pixel)
    write_png(os.path.join(roku_img, "icon_side_hd.png"), 290, 218, banner_icon_pixel)
    write_png(os.path.join(roku_img, "splash_fhd.png"), 1920, 1080, splash_fhd_pixel)
    write_png(os.path.join(roku_img, "poster_placeholder.png"), 296, 444, poster_placeholder_pixel)
    generate_roku_ui_assets(roku_img)
    generate_roku_icons(roku_img)
    print(f"Generated 4 root images, 29 ui assets, and {len(ICON_SDFS) + 3} icon assets in {roku_img}.")


if __name__ == "__main__":
    main()
