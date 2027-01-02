# Tiny Hexer - sample stl.bin: the icon of the program as a coin
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# The 128 pixel image of src/res/tinyhexer.ico is the height map: the light
# parts (rim and face) stand out. Another icon gives another coin. Needs Pillow.

import os
from PIL import Image
from common import P, w

N = 128
DIAM = 40.0     # mm, like the others
CELL = DIAM / N
BASE = 2.0
RELIEF = 0.8

icon = Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                               '..', '..', '..', 'src', 'res', 'tinyhexer.ico'))
icon.size = (N, N)
px = icon.convert('RGBA').load()


def height(x, y):
    if not (0 <= x < N and 0 <= y < N) or px[x, y][3] < 128:
        return 0.0
    return BASE + (RELIEF if max(px[x, y][:3]) > 110 else 0.0)


H = {(x, y): height(x, y) for x in range(-1, N + 1) for y in range(-1, N + 1)}
tris = []


def mx(i):
    return i * CELL - DIAM / 2


def my(j):      # the rows of the image go down
    return DIAM / 2 - j * CELL


def quad(a, b, c, d):   # counter-clockwise, seen from outside
    tris.append((a, b, c))
    tris.append((a, c, d))


def runs(key):
    """(start, end, key) of the runs of equal keys in 0..N-1"""
    i = 0
    while i < N:
        k = i
        while k + 1 < N and key(k + 1) == key(i):
            k += 1
        yield i, k + 1, key(i)
        i = k + 1


# top and bottom, row by row
for j in range(N):
    for i, k, z in runs(lambda n: H[n, j]):
        if z > 0:
            x0, x1, y0, y1 = mx(i), mx(k), my(j + 1), my(j)
            quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z))
            quad((x0, y0, 0), (x0, y1, 0), (x1, y1, 0), (x1, y0, 0))

# the walls between two columns
for i in range(N + 1):
    for j, k, (left, right) in runs(lambda n: (H[i - 1, n], H[i, n])):
        x, ya, yb = mx(i), my(k), my(j)
        if left > right:
            quad((x, ya, right), (x, yb, right), (x, yb, left), (x, ya, left))
        elif left < right:
            quad((x, ya, left), (x, ya, right), (x, yb, right), (x, yb, left))

# the walls between two rows
for j in range(N + 1):
    for i, k, (up, down) in runs(lambda n: (H[n, j - 1], H[n, j])):
        y, xa, xb = my(j), mx(i), mx(k)
        if down > up:
            quad((xa, y, up), (xa, y, down), (xb, y, down), (xb, y, up))
        elif down < up:
            quad((xa, y, down), (xb, y, down), (xb, y, up), (xa, y, up))


def normal(a, b, c):
    ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    vx, vy, vz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    length = (nx * nx + ny * ny + nz * nz) ** 0.5 or 1
    return nx / length, ny / length, nz / length


w('stl.bin', b'Tiny Hexer coin, made from the program icon'.ljust(80, b' ') + P('<I', len(tris)) +
  b''.join(P('<12fH', *normal(*t), *t[0], *t[1], *t[2], 0) for t in tris))
