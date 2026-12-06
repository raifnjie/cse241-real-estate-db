#!/usr/bin/env python3
"""
Draw simple placeholder house pictures as PNG files (standard library only,
no Pillow needed). Writes data/images/house_<property_id>.png.

These are cartoons, not photos of real houses (the assignment says the
images need not be real).
"""
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "data", "images")
W, H = 320, 220

# property_id -> (wall colour, roof colour, sky colour, has_pool, stories)
HOUSES = {
    1:  ((236, 226, 208), (90, 60, 50),   (150, 200, 245), True,  2),  # most expensive
    2:  ((170, 200, 225), (70, 70, 85),   (175, 215, 240), False, 1),  # Bethlehem, active listing
    19: ((210, 170, 140), (110, 50, 40),  (160, 205, 235), False, 2),  # Orefield, sold 2004
}


def png(path, pixels):
    raw = b"".join(b"\x00" + bytes(c for px in row for c in px) for row in pixels)

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n")
        fh.write(chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0)))
        fh.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        fh.write(chunk(b"IEND", b""))


def draw(wall, roof, sky, pool, stories):
    img = [[sky] * W for _ in range(H)]

    def rect(x0, y0, x1, y1, col):
        for y in range(max(0, y0), min(H, y1)):
            for x in range(max(0, x0), min(W, x1)):
                img[y][x] = col

    rect(0, 165, W, H, (95, 160, 80))                       # lawn
    rect(255, 20, 285, 50, (250, 220, 90))                  # sun
    top = 105 if stories == 1 else 70
    left, right = 70, 250 if stories == 2 else 220
    rect(left, top, right, 170, wall)                       # walls
    apex_x, apex_y = (left + right) // 2, top - 50
    for y in range(apex_y, top):                            # roof triangle
        half = int((y - apex_y) / (top - apex_y) * ((right - left) // 2 + 15))
        rect(apex_x - half, y, apex_x + half, y + 1, roof)
    rect(apex_x - 13, 125, apex_x + 13, 170, (120, 75, 45))  # door
    win = (200, 230, 250)
    for wx in (left + 15, right - 45):
        rect(wx, 120, wx + 30, 145, win)
        if stories == 2:
            rect(wx, 82, wx + 30, 104, win)
    if pool:
        rect(262, 178, 314, 205, (70, 170, 220))            # pool
    return img


os.makedirs(OUT, exist_ok=True)
for pid, spec in HOUSES.items():
    p = os.path.join(OUT, "house_%d.png" % pid)
    png(p, draw(*spec))
    print("wrote", os.path.relpath(p))
