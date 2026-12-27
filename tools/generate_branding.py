import math
import os
import struct
import zlib

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "branding")

# Crisp 5x7 geometric stencil bitmap font for fallback stdlib rendering
FONT_5X7: dict[str, list[str]] = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def blend_pixel(buf: bytearray, w: int, h: int, x: int, y: int, r: int, g: int, b: int, a: float) -> None:
    if x < 0 or y < 0 or x >= w or y >= h or a <= 0.0:
        return
    idx = (y * w + x) * 4
    sa = min(1.0, a)
    da = buf[idx + 3] / 255.0
    out_a = sa + da * (1.0 - sa)
    if out_a <= 1e-6:
        return
    buf[idx] = clamp_u8((r * sa + buf[idx] * da * (1.0 - sa)) / out_a)
    buf[idx + 1] = clamp_u8((g * sa + buf[idx + 1] * da * (1.0 - sa)) / out_a)
    buf[idx + 2] = clamp_u8((b * sa + buf[idx + 2] * da * (1.0 - sa)) / out_a)
    buf[idx + 3] = clamp_u8(out_a * 255.0)


def encode_png(w: int, h: int, rgba: bytes) -> bytes:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)  # filter type None
        raw.extend(rgba[y * stride : (y + 1) * stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")


def downsample_box(src: bytearray, sw: int, sh: int, dw: int, dh: int) -> bytearray:
    dst = bytearray(dw * dh * 4)
    sx_ratio = sw / dw
    sy_ratio = sh / dh
    for y in range(dh):
        y0 = int(y * sy_ratio)
        y1 = min(sh, max(y0 + 1, int(math.ceil((y + 1) * sy_ratio))))
        for x in range(dw):
            x0 = int(x * sx_ratio)
            x1 = min(sw, max(x0 + 1, int(math.ceil((x + 1) * sx_ratio))))
            r = g = b = a = 0.0
            cnt = 0
            for yy in range(y0, y1):
                for xx in range(x0, x1):
                    idx = (yy * sw + xx) * 4
                    alpha = src[idx + 3]
                    r += src[idx] * alpha
                    g += src[idx + 1] * alpha
                    b += src[idx + 2] * alpha
                    a += alpha
                    cnt += 1
            oidx = (y * dw + x) * 4
            if a > 0:
                dst[oidx] = clamp_u8(r / a)
                dst[oidx + 1] = clamp_u8(g / a)
                dst[oidx + 2] = clamp_u8(b / a)
                dst[oidx + 3] = clamp_u8(a / cnt)
    return dst


def write_ico(path: str, src_rgba: bytearray, sw: int, sh: int) -> None:
    sizes = [16, 32, 48, 64, 128, 256]
    png_blobs: list[bytes] = []
    for s in sizes:
        scaled = downsample_box(src_rgba, sw, sh, s, s)
        png_blobs.append(encode_png(s, s, bytes(scaled)))

    header = struct.pack("<HHH", 0, 1, len(sizes))
    entries = bytearray()
    offset = 6 + 16 * len(sizes)
    for s, blob in zip(sizes, png_blobs):
        w_b = 0 if s >= 256 else s
        h_b = 0 if s >= 256 else s
        entries.extend(struct.pack("<BBBBHHII", w_b, h_b, 0, 0, 1, 32, len(blob), offset))
        offset += len(blob)
    with open(path, "wb") as f:
        f.write(header + bytes(entries) + b"".join(png_blobs))


def dist_to_segment(px: float, py: float, x1: float, y1: float, x2: float, y2: float) -> float:
    dx = x2 - x1
    dy = y2 - y1
    l2 = dx * dx + dy * dy
    if l2 < 1e-9:
        return math.hypot(px - x1, py - y1)
    t = max(0.0, min(1.0, ((px - x1) * dx + (py - y1) * dy) / l2))
    return math.hypot(px - (x1 + t * dx), py - (y1 + t * dy))


def hash_noise(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0 - 0.5


def draw_emblem(buf: bytearray, w: int, h: int, cx: float, cy: float, radius: float) -> None:
    y0 = max(0, int(cy - radius * 1.4))
    y1 = min(h, int(cy + radius * 1.4))
    x0 = max(0, int(cx - radius * 1.4))
    x1 = min(w, int(cx + radius * 1.4))
    ring_w = radius * 0.165
    for y in range(y0, y1):
        for x in range(x0, x1):
            dx = (x - cx) / radius
            dy = (y - cy) / radius
            # Tall octagonal corridor ring (slashed zero silhouette)
            adx = abs(dx)
            ady = abs(dy)
            # Outer chamfered rect SDF
            rx = 0.72
            ry = 0.90
            chamfer = 0.24
            d_box = max(adx - rx, ady - ry)
            d_diag = (adx + ady - (rx + ry - chamfer)) / math.sqrt(2.0)
            outer = max(d_box, d_diag)
            ring_dist = abs(outer + ring_w / (2.0 * radius)) * radius - ring_w * 0.5
            if ring_dist < 1.5:
                alpha = max(0.0, min(1.0, 1.0 - ring_dist / 1.5))
                blend_pixel(buf, w, h, x, y, 224, 231, 240, alpha)

            # Diagonal slash tucked cleanly inside zero ring
            sd = dist_to_segment(x, y, cx + radius * 0.48, cy - radius * 0.64, cx - radius * 0.48, cy + radius * 0.64)
            slash_w = radius * 0.085
            if sd < slash_w + 1.5:
                blend_pixel(buf, w, h, x, y, 224, 231, 240, max(0.0, min(1.0, (slash_w + 1.5 - sd) / 1.5)) * 0.92)

            # Glowing crimson horizontal optical slit (#e62222)
            slit_half_w = radius * 0.62
            slit_half_h = radius * 0.068
            sdx = max(0.0, abs(x - cx) - slit_half_w)
            sdy = max(0.0, abs(y - cy) - slit_half_h)
            sdist = math.hypot(sdx, sdy)
            glow = math.exp(-((sdist / (radius * 0.22)) ** 2))
            if glow > 0.01:
                blend_pixel(buf, w, h, x, y, 230, 34, 34, glow * 0.72)
            if sdist < 1.2:
                blend_pixel(buf, w, h, x, y, 255, 76, 68, max(0.0, min(1.0, 1.2 - sdist / 1.2)))
                if abs(y - cy) < slit_half_h * 0.42 and abs(x - cx) < slit_half_w * 0.94:
                    blend_pixel(buf, w, h, x, y, 255, 220, 212, 0.92)


def generate_icon() -> bytearray:
    w = h = 512
    buf = bytearray(w * h * 4)
    for y in range(h):
        for x in range(w):
            # Dark steel base #0b0e14 with subtle industrial grain + vignette
            nx = (x - w * 0.5) / (w * 0.5)
            ny = (y - h * 0.5) / (h * 0.5)
            vig = max(0.32, 1.0 - 0.52 * (nx * nx + ny * ny))
            grain = hash_noise(x, y) * 14.0
            r = 11 * vig + grain
            g = 14 * vig + grain
            b = 20 * vig + grain
            idx = (y * w + x) * 4
            buf[idx] = clamp_u8(r)
            buf[idx + 1] = clamp_u8(g)
            buf[idx + 2] = clamp_u8(b)
            buf[idx + 3] = 255

            # Amber diagonal warning stripes along bottom k = 456..498
            if 454 <= y < 498 and 14 <= x < 498:
                stripe = ((x + y) // 22) % 2
                if stripe == 0:
                    blend_pixel(buf, w, h, x, y, 217, 155, 38, 0.96)
                else:
                    blend_pixel(buf, w, h, x, y, 16, 19, 24, 0.96)

            # Thin beveled frame #2d3440
            margin = 14
            thick = 6
            in_outer = margin <= x < w - margin and margin <= y < h - margin
            in_inner = (margin + thick) <= x < (w - margin - thick) and (margin + thick) <= y < (h - margin - thick)
            if in_outer and not in_inner:
                blend_pixel(buf, w, h, x, y, 45, 52, 64, 1.0)
            if 452 <= y < 454 and margin <= x < w - margin:
                blend_pixel(buf, w, h, x, y, 64, 73, 88, 1.0)

    draw_emblem(buf, w, h, 256.0, 232.0, 148.0)
    return buf


def draw_text(buf: bytearray, w: int, h: int, text: str, x0: int, y0: int, scale: int, r: int, g: int, b: int, tracking: int = 1) -> None:
    cursor_x = x0
    for ch in text:
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "1":
                    for dy in range(scale):
                        for dx in range(scale):
                            blend_pixel(buf, w, h, cursor_x + gx * scale + dx, y0 + gy * scale + dy, r, g, b, 1.0)
        cursor_x += (5 + tracking) * scale


def generate_logo() -> bytearray:
    w, h = 1024, 256
    buf = bytearray(w * h * 4)  # Transparent background
    draw_emblem(buf, w, h, 128.0, 128.0, 92.0)

    # Crisp cold steel white title "AISLE ZERO" (#e6ebf2)
    draw_text(buf, w, h, "AISLE ZERO", 268, 62, 12, 230, 235, 242, 1)

    # Thin crimson divider line (#d92626)
    for y in range(160, 165):
        for x in range(268, 976):
            fade = 1.0 if x < 910 else max(0.0, (976 - x) / 66.0)
            blend_pixel(buf, w, h, x, y, 217, 38, 38, fade)

    # Technical subtitle "SUB-LEVEL 09"
    draw_text(buf, w, h, "SUB-LEVEL 09", 268, 178, 5, 168, 178, 194, 2)
    return buf


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    icon_rgba = generate_icon()
    icon_path = os.path.join(OUT_DIR, "aisle_zero_icon.png")
    with open(icon_path, "wb") as f:
        f.write(encode_png(512, 512, bytes(icon_rgba)))
    ico_path = os.path.join(OUT_DIR, "aisle_zero.ico")
    write_ico(ico_path, icon_rgba, 512, 512)
    logo_rgba = generate_logo()
    logo_path = os.path.join(OUT_DIR, "aisle_zero_logo.png")
    with open(logo_path, "wb") as f:
        f.write(encode_png(1024, 256, bytes(logo_rgba)))
    print("Generated branding assets in", OUT_DIR)


if __name__ == "__main__":
    main()
