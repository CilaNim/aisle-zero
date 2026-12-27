"""Generate Android and iOS icons + mobile splash screen from aisle_zero_icon.png (stdlib only)."""

import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_ICON = os.path.join(ROOT, "assets", "branding", "aisle_zero_icon.png")
OUT_DIR = os.path.join(ROOT, "assets", "branding", "mobile")


def _chunk(ctype: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)


def _decode_png(path: str) -> tuple[int, int, bytearray]:
    with open(path, "rb") as f:
        raw = f.read()
    pos = 8
    w = h = bd = ct = 0
    idats: list[bytes] = []
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        ctype = raw[pos + 4:pos + 8]
        data = raw[pos + 8:pos + 8 + ln]
        if ctype == b"IHDR":
            w, h, bd, ct = struct.unpack(">IIBB", data[:10])
        elif ctype == b"IDAT":
            idats.append(data)
        elif ctype == b"IEND":
            break
        pos += 12 + ln
    bpp = 4 if ct == 6 else 3
    stride = w * bpp
    inflated = zlib.decompress(b"".join(idats))
    rgba = bytearray(w * h * 4)
    prev = bytearray(stride)
    for y in range(h):
        flt = inflated[y * (stride + 1)]
        row_raw = inflated[y * (stride + 1) + 1:(y + 1) * (stride + 1)]
        row = bytearray(stride)
        for x in range(stride):
            a = row[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if flt == 0:
                row[x] = row_raw[x]
            elif flt == 1:
                row[x] = (row_raw[x] + a) & 0xFF
            elif flt == 2:
                row[x] = (row_raw[x] + b) & 0xFF
            elif flt == 3:
                row[x] = (row_raw[x] + ((a + b) >> 1)) & 0xFF
            elif flt == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[x] = (row_raw[x] + pr) & 0xFF
        prev = row
        for px in range(w):
            di = (y * w + px) * 4
            rgba[di:di + 3] = row[px * bpp:px * bpp + 3]
            rgba[di + 3] = row[px * bpp + 3] if bpp == 4 else 255
    return w, h, rgba


def _write_png(path: str, w: int, h: int, buf: bytes, alpha: bool) -> None:
    bpp = 4 if alpha else 3
    stride = w * bpp
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(buf[y * stride:(y + 1) * stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6 if alpha else 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", ihdr) + _chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + _chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def _resample(src_w: int, src_h: int, rgba: bytearray, dst_w: int, dst_h: int) -> bytearray:
    out = bytearray(dst_w * dst_h * 4)
    for y in range(dst_h):
        sy = (y + 0.5) * (src_h / dst_h) - 0.5
        y0 = max(0, min(src_h - 1, int(sy)))
        y1 = max(0, min(src_h - 1, y0 + 1))
        fy = max(0.0, min(1.0, sy - y0))
        for x in range(dst_w):
            sx = (x + 0.5) * (src_w / dst_w) - 0.5
            x0 = max(0, min(src_w - 1, int(sx)))
            x1 = max(0, min(src_w - 1, x0 + 1))
            fx = max(0.0, min(1.0, sx - x0))
            i00 = (y0 * src_w + x0) * 4
            i10 = (y0 * src_w + x1) * 4
            i01 = (y1 * src_w + x0) * 4
            i11 = (y1 * src_w + x1) * 4
            di = (y * dst_w + x) * 4
            for c in range(4):
                top = rgba[i00 + c] * (1.0 - fx) + rgba[i10 + c] * fx
                bot = rgba[i01 + c] * (1.0 - fx) + rgba[i11 + c] * fx
                out[di + c] = round(top * (1.0 - fy) + bot * fy)
    return out


def _compose_rgb(dw: int, dh: int, bg: tuple[int, int, int], fg: bytearray, fw: int, fh: int) -> bytearray:
    out = bytearray(dw * dh * 3)
    for i in range(dw * dh):
        out[i * 3:i * 3 + 3] = bytes(bg)
    ox, oy = (dw - fw) // 2, (dh - fh) // 2
    for y in range(fh):
        for x in range(fw):
            si = (y * fw + x) * 4
            a = fg[si + 3] / 255.0
            di = ((oy + y) * dw + (ox + x)) * 3
            for c in range(3):
                out[di + c] = round(bg[c] * (1.0 - a) + fg[si + c] * a)
    return out


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    sw, sh, rgba = _decode_png(SRC_ICON)
    _write_png(os.path.join(OUT_DIR, "android_icon_192.png"), 192, 192, _resample(sw, sh, rgba, 192, 192), True)
    fg_sz = round(432 * 0.66)
    fg_scaled = _resample(sw, sh, rgba, fg_sz, fg_sz)
    fg_canvas = bytearray(432 * 432 * 4)
    ox = oy = (432 - fg_sz) // 2
    for y in range(fg_sz):
        di = ((oy + y) * 432 + ox) * 4
        si = y * fg_sz * 4
        fg_canvas[di:di + fg_sz * 4] = fg_scaled[si:si + fg_sz * 4]
    _write_png(os.path.join(OUT_DIR, "android_adaptive_fg.png"), 432, 432, fg_canvas, True)
    _write_png(os.path.join(OUT_DIR, "android_adaptive_bg.png"), 432, 432, bytes((0x0B, 0x0E, 0x13)) * (432 * 432), False)
    ios = _resample(sw, sh, rgba, 1024, 1024)
    _write_png(os.path.join(OUT_DIR, "ios_icon_1024.png"), 1024, 1024, _compose_rgb(1024, 1024, (0x0B, 0x0E, 0x13), ios, 1024, 1024), False)
    sp = _resample(sw, sh, rgba, 420, 420)
    _write_png(os.path.join(OUT_DIR, "boot_splash_mobile.png"), 1920, 1080, _compose_rgb(1920, 1080, (0x07, 0x0A, 0x0F), sp, 420, 420), False)


if __name__ == "__main__":
    main()
