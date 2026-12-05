#!/usr/bin/env python3
"""生成书架图标（纯标准库，不依赖 PIL）。

用法：python3 tool/make_icon.py
输出：app/res/mipmap-*/ic_launcher.png 覆盖旧图标。

图标 = 蓝底圆角方块 + 白色书架。3x3 超采样做抗锯齿，颜色取 Ui.ACCENT。
"""
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "app" / "res"
BG = (0x19, 0x76, 0xD2)
FG = (0xFF, 0xFF, 0xFF)
SS = 3  # 超采样倍数

SIZES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}

# 书架几何（24 x 24 网格，FUSION.md 里图标系统统一用这个坐标系）
POSTS = [(4.0, 3.0, 5.2, 21.0), (18.8, 3.0, 20.0, 21.0)]
SHELVES = [(4.0, 3.0, 20.0, 4.3), (4.0, 10.5, 20.0, 11.8), (4.0, 19.7, 20.0, 21.0)]
BOOKS = [
    # 上层
    (6.0, 4.8, 7.9, 10.5), (8.3, 5.6, 10.1, 10.5), (10.5, 4.8, 12.3, 10.5),
    (12.7, 6.4, 14.5, 10.5), (15.3, 7.6, 18.4, 8.7), (15.5, 9.0, 18.2, 10.1),
    # 下层
    (6.0, 13.0, 7.8, 19.7), (8.2, 12.6, 10.2, 19.7), (10.6, 13.4, 12.5, 19.7),
    (13.6, 16.2, 18.1, 17.4), (13.8, 17.7, 17.9, 18.9),
]


def in_round_rect(x, y, x1, y1, x2, y2, r):
    if x < x1 or x > x2 or y < y1 or y > y2:
        return False
    cx = min(max(x, x1 + r), x2 - r)
    cy = min(max(y, y1 + r), y2 - r)
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def in_shelf(x, y):
    for (a, b, c, d) in POSTS + SHELVES + BOOKS:
        if in_round_rect(x, y, a, b, c, d, 0.45):
            return True
    return False


def coverage(size):
    """返回 size*size 的三通道像素（已按超采样平均）。"""
    n = size * SS
    # 24 单位网格缩放到图标中央 60% 区域
    span = n * 0.70
    off = (n - span) / 2.0
    radius = n * 0.20
    rows = []
    for py in range(n):
        uy = (py + 0.5 - off) / span * 24.0
        row = bytearray(n)
        for px in range(n):
            ux = (px + 0.5 - off) / span * 24.0
            if in_shelf(ux, uy):
                row[px] = 2
            elif in_round_rect(px + 0.5, py + 0.5, 0, 0, n, n, radius):
                row[px] = 1
        rows.append(row)

    out = bytearray()
    for y in range(size):
        for x in range(size):
            bg_hits = 0
            fg_hits = 0
            for dy in range(SS):
                row = rows[y * SS + dy]
                for dx in range(SS):
                    v = row[x * SS + dx]
                    if v == 1:
                        bg_hits += 1
                    elif v == 2:
                        fg_hits += 1
            total = SS * SS
            fg = fg_hits / total
            bg = bg_hits / total
            alpha = fg + bg
            if alpha <= 0:
                out += b"\x00\x00\x00\x00"
                continue
            r = round((BG[0] * bg + FG[0] * fg) / alpha)
            g = round((BG[1] * bg + FG[1] * fg) / alpha)
            b = round((BG[2] * bg + FG[2] * fg) / alpha)
            out += bytes((r, g, b, round(255 * alpha)))
    return out


def write_png(path, size, pixels):
    raw = bytearray()
    for y in range(size):
        raw.append(0)
        raw += pixels[y * size * 4:(y + 1) * size * 4]

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def main():
    for folder, size in SIZES.items():
        target = RES / ("mipmap-" + folder) / "ic_launcher.png"
        write_png(target, size, coverage(size))
        print("写入", target, size)


if __name__ == "__main__":
    main()
