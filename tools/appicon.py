# Tiny Hexer - builds the program icon and the script icon
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# The program icon is the author's face (dark circle, raised brows, crooked
# smile) with a blue ring; the eyes are "0x", the "0" under the blue block
# cursor of the hex editor. Below 32 pixels the eyes become a cursor block and
# a dot, the digits would not be readable. The script icon is a sheet with the
# face. Everything is drawn with Pillow at a large size and scaled down.
#
#   python -I tools/appicon.py            writes src/res/tinyhexer.ico and thscript.ico
#   python -I tools/appicon.py preview    also writes PNG previews to the folder given

import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, '..', 'src', 'res')
SIZES = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
WORK = 1024  # drawing size, scaled down to every icon size

FACE = (0x26, 0x26, 0x26, 255)
WHITE = (255, 255, 255, 255)
BLUE = (0x37, 0x8A, 0xDD, 255)
PAPER = (0xFF, 0xFF, 0xFF, 255)
PAPER_EDGE = (0x87, 0x87, 0x87, 255)
FOLD = (0xE6, 0xE6, 0xE6, 255)
LINE = (0xB3, 0xB3, 0xB3, 255)

FONT = 'C:/Windows/Fonts/consolab.ttf'


def line(d, s, p1, p2, w, col):
    # a line with round ends; points and width in units of 100
    k = s / 100.0
    a = (p1[0] * k, p1[1] * k)
    b = (p2[0] * k, p2[1] * k)
    r = w * k / 2
    d.line([a, b], fill=col, width=int(round(w * k)))
    for x, y in (a, b):
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)


def bezier(d, s, p0, p1, p2, w, col, steps=64):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    for i in range(steps):
        line(d, s, pts[i], pts[i + 1], w, col)


def face(img, ox, oy, size, small):
    # the face into the square ox, oy, size (pixels of img)
    s = size
    layer = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    k = s / 100.0
    d.ellipse([2 * k, 2 * k, 98 * k, 98 * k], fill=BLUE)
    ring = 7 if small else 5
    d.ellipse([(2 + ring) * k, (2 + ring) * k, (98 - ring) * k, (98 - ring) * k], fill=FACE)
    line(d, s, (26, 30), (42, 36), 6.5 if small else 6, WHITE)
    line(d, s, (74, 30), (58, 36), 6.5 if small else 6, WHITE)
    bezier(d, s, (27, 64), (50, 84), (74, 60), 6.5 if small else 6, WHITE)
    line(d, s, (74, 60), (79, 56), 5.5 if small else 5, WHITE)
    if small:
        d.rounded_rectangle([30 * k, 39 * k, 42 * k, 53 * k], radius=1 * k, fill=BLUE)
        d.ellipse([58 * k, 40 * k, 70 * k, 52 * k], fill=WHITE)
    else:
        d.rounded_rectangle([26 * k, 38 * k, 46 * k, 60 * k], radius=2 * k, fill=BLUE)
        f = ImageFont.truetype(FONT, int(24 * k))
        # both characters on one base line, like text in the editor
        d.text((36 * k, 56.5 * k), '0', font=f, fill=FACE, anchor='ms')
        d.text((64 * k, 56.5 * k), 'x', font=f, fill=WHITE, anchor='ms')
    img.alpha_composite(layer, (ox, oy))


def program_icon(size):
    big = Image.new('RGBA', (WORK, WORK), (0, 0, 0, 0))
    face(big, 0, 0, WORK, size < 32)
    return big.resize((size, size), Image.LANCZOS)


def script_icon(size):
    big = Image.new('RGBA', (WORK, WORK), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    k = WORK / 100.0
    small = size < 32
    # a sheet with a folded corner, the face over its lower right part
    edge = 4 if small else 3
    x0, y0, x1, y1, f = 12, 2, 80, 98, 20
    sheet = [(x0 * k, y0 * k), ((x1 - f) * k, y0 * k), (x1 * k, (y0 + f) * k),
             (x1 * k, y1 * k), (x0 * k, y1 * k)]
    d.polygon(sheet, fill=PAPER_EDGE)
    e = edge
    inner = [((x0 + e) * k, (y0 + e) * k), ((x1 - f - e * 0.4) * k, (y0 + e) * k),
             ((x1 - e) * k, (y0 + f + e * 0.4) * k), ((x1 - e) * k, (y1 - e) * k),
             ((x0 + e) * k, (y1 - e) * k)]
    d.polygon(inner, fill=PAPER)
    d.polygon([((x1 - f) * k, y0 * k), ((x1 - f) * k, (y0 + f) * k), (x1 * k, (y0 + f) * k)],
              fill=PAPER_EDGE)
    d.polygon([((x1 - f + e) * k, (y0 + e * 2) * k), ((x1 - f + e) * k, (y0 + f - e) * k),
               ((x1 - e * 2) * k, (y0 + f - e) * k)], fill=FOLD)
    if not small:
        for y, x2 in ((30, 56), (40, 64), (50, 48)):
            d.rounded_rectangle([(x0 + 10) * k, (y - 2) * k, x2 * k, (y + 2) * k],
                                radius=2 * k, fill=LINE)
    fs = int(WORK * (0.66 if small else 0.58))
    face(big, WORK - fs, WORK - fs, fs, size < 48)
    return big.resize((size, size), Image.LANCZOS)


def write_ico(path, maker):
    imgs = [maker(s) for s in SIZES]
    # classic 32 bit bitmaps: the lcl reads no png inside an icon
    imgs[-1].save(path, format='ICO', sizes=[(s, s) for s in SIZES],
                  append_images=imgs[:-1], bitmap_format='bmp')
    return imgs


def main():
    prog = write_ico(os.path.join(RES, 'tinyhexer.ico'), program_icon)
    scr = write_ico(os.path.join(RES, 'thscript.ico'), script_icon)
    if len(sys.argv) > 2 and sys.argv[1] == 'preview':
        out = sys.argv[2]
        for name, imgs in (('program', prog), ('script', scr)):
            for bg, tag in (((245, 245, 245, 255), 'light'), ((31, 31, 31, 255), 'dark')):
                w = sum(i.width for i in imgs) + 12 * (len(imgs) + 1)
                sheet = Image.new('RGBA', (w, 256 + 24), bg)
                x = 12
                for i in reversed(imgs):
                    sheet.alpha_composite(i, (x, 12 + 256 - i.height))
                    x += i.width + 12
                sheet.save(os.path.join(out, '%s-%s.png' % (name, tag)))


if __name__ == '__main__':
    main()
