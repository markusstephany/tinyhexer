# Tiny Hexer - draws the pictures of the installer
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# The program icon in a rain of hex digits. Read downwards, every trace is a
# piece of "Tiny Hexer " as bytes. dialog.bmp is the background of the first and
# the last page (left: the rain, right: white, for the text of the wizard),
# banner.bmp the head of the others. The sizes are those of WixUI.
#
#   python -I tools/installerart.py       writes tools/installer/dialog.bmp and banner.bmp
#
# Needs Pillow and the fonts Consolas and Bahnschrift of Windows.

import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ICON = os.path.join(HERE, '..', 'src', 'res', 'tinyhexer.ico')
OUT = os.path.join(HERE, 'installer')

K = 4  # drawn larger, then scaled down
DIALOG = (493, 312)
DIALOG_RAIN = 164  # width of the left part
BANNER = (493, 58)
BANNER_RAIN = 93   # width of the right part

WHITE = (255, 255, 255)
BACK = (0x0C, 0x0C, 0x0E)
RAIN = (0x86, 0xA9, 0xB8)
TIP = (0xDC, 0xF2, 0xFA)
GLOW = (0x50, 0x90, 0xB0)
NAME = (0x8E, 0x9C, 0xC9)

DIGITS = ''.join('%02X' % ord(c) for c in 'Tiny Hexer ')
MONO = 'C:/Windows/Fonts/consola.ttf'
NARROW = 'C:/Windows/Fonts/bahnschrift.ttf'


def mix(a, b, part):
    return tuple(int(a[i] + (b[i] - a[i]) * part) for i in range(3))


def rain(w, h, seed, step, size, fill):
    # traces of digits: dark at the top, a glowing tip at the lower end
    rnd = random.Random(seed)  # the same picture on every run
    im = Image.new('RGB', (w * K, h * K), BACK)
    glow = Image.new('RGB', im.size, (0, 0, 0))
    d = ImageDraw.Draw(im)
    g = ImageDraw.Draw(glow)
    font = ImageFont.truetype(MONO, size * K)
    high = size * 0.86
    for x in range(2, w - step // 2, step):
        if rnd.random() > fill:
            continue
        y = rnd.uniform(-0.5, 0.3) * h
        while y < h:
            n = rnd.randint(9, 22)
            first = rnd.randrange(len(DIGITS))
            power = rnd.choice([0.35, 0.55, 0.8, 1])
            shift = rnd.uniform(-1.5, 1.5)
            for i in range(n):
                if i == n - 1:
                    col = mix(BACK, TIP, power)
                else:
                    col = mix(BACK, RAIN, ((i + 1) / n) ** 1.7 * power * 0.75)
                at = ((x + shift) * K, (y + i * high) * K)
                digit = DIGITS[(first + i) % len(DIGITS)]
                d.text(at, digit, font=font, fill=col)
                if i > n - 4:
                    g.text(at, digit, font=font,
                           fill=mix((0, 0, 0), GLOW, power * 0.25 * (i - n + 5)))
            y += n * high + rnd.uniform(0.15, 0.5) * h
    return ImageChops.add(im, glow.filter(ImageFilter.GaussianBlur(3 * K)))


def clear(im, box, radius, blur, alpha):
    # a soft dark place behind the face and the name
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([v * K for v in box], radius * K, fill=alpha)
    im.paste(Image.new('RGB', im.size, BACK), (0, 0),
             mask.filter(ImageFilter.GaussianBlur(blur * K)))


def face(im, x, y, size):
    ico = Image.open(ICON)
    ico.size = (256, 256)
    ico = ico.convert('RGBA').resize((size * K, size * K), Image.LANCZOS)
    im.paste(ico, (x * K, y * K), ico)


def dialog():
    part = rain(DIALOG_RAIN, DIALOG[1], 11, 11, 13, 0.9)
    clear(part, (22, 60, 142, 180), 58, 5, 255)
    clear(part, (14, 196, 150, 232), 6, 6, 225)
    face(part, 24, 62, 116)
    font = ImageFont.truetype(NARROW, 25 * K)
    font.set_variation_by_name('Bold SemiCondensed')
    d = ImageDraw.Draw(part)
    text = 'TINY HEXER'
    d.text(((DIALOG_RAIN * K - d.textlength(text, font=font)) / 2, 200 * K), text,
           font=font, fill=NAME)
    im = Image.new('RGB', (DIALOG[0] * K, DIALOG[1] * K), WHITE)
    im.paste(part, (0, 0))
    return im.resize(DIALOG, Image.LANCZOS)


def banner():
    part = rain(BANNER_RAIN, BANNER[1], 5, 9, 10, 1)
    clear(part, (23, 6, 69, 52), 22, 3, 255)
    face(part, 24, 7, 44)
    im = Image.new('RGB', (BANNER[0] * K, BANNER[1] * K), WHITE)
    im.paste(part, ((BANNER[0] - BANNER_RAIN) * K, 0))
    return im.resize(BANNER, Image.LANCZOS)


for name, picture in (('dialog', dialog()), ('banner', banner())):
    picture.save(os.path.join(OUT, name + '.bmp'))
    print(name + '.bmp', picture.size)
