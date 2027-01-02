# Tiny Hexer - test data for the probes
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# Makes the data files that gen_err.py, gen14.py and gen15.py do not make.
# Usage: python -I gen_data.py <target folder>
import os
import random
import struct
import sys

FOLDER = sys.argv[1]


def w(name, data):
    with open(os.path.join(FOLDER, name), 'wb') as f:
        f.write(data)


# probes 7, 10 and 12: two files with some differences
a = b'0123456789abcdef' + bytes(range(16)) + b'the same end, longer'
b = bytearray(a)
b[3] = 0x58
b[10:13] = b'XYZ'
b[20] = 0xff
w('cmpA.bin', a)
w('cmpB.bin', bytes(b) + b'++')

# paste over a file, find and replace, binary data as text
w('target12.bin', b'................\x00\x01\x02\x03')
w('target13.bin', b'abc ABC aXc A?C abc\x00abcabc')
w('src16.bin', b'one\x00two\xff\r\nend')

# probe_sim: pairs of values for the similarity comparison
# first the limits of the types, as integers and floats of 32 bits
# (0x41100001 is next to 9.0, 0x40199999 is nearly 2.4)
pairs = [(0, 0xffffffff), (0, 0x80000000), (5, 3), (7, 7), (0x7fffffff, 0x80000000),
         (0x41100000, 0x41100001), (0x41100000, 0x40199999), (0, 1),
         (0xffffffff, 0xfffffffe), (0x12345678, 0x12345679)]
# then random values and values near them
# (the calls of random must keep their order, the expected output depends on them)
random.seed(7)
for _ in range(20):
    n = random.getrandbits(32)
    m = (n + random.choice([0, 1, 2, -1, 0x100, -0x80000000])) & 0xffffffff
    if random.random() < 0.3:
        m = random.getrandbits(32)
    pairs.append((n, m))
a = b''.join(struct.pack('<I', n) for n, _ in pairs)
b = b''.join(struct.pack('<I', m) for _, m in pairs)
# and bytes that have nothing in common
w('sim_a.bin', a + bytes(40))
w('sim_b.bin', b + b'~' * 40)
