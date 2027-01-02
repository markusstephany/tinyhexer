# Tiny Hexer - makes the .NET sample exe.net.bin
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# Compiles demo.cs with the C# compiler of Windows, java.bin is its resource.
# Usage: python -I net.py           compares with the sample in tests/struct
#        python -I net.py --write   writes it
# The compiler puts a new time and a new module GUID into each file, the rest
# has to be the same.

import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
STRUCT = os.path.dirname(HERE)
NAME = 'exe.net.bin'
CSC = os.path.join(os.environ['WINDIR'], r'Microsoft.NET\Framework64\v4.0.30319\csc.exe')

with tempfile.TemporaryDirectory() as tmp:
    subprocess.run([CSC, '/nologo', '/codepage:65001', '/target:library', '/optimize+', '/debug-', '/out:' + NAME,
                    '/res:%s,demo.res' % os.path.join(STRUCT, 'java.bin'), os.path.join(HERE, 'demo.cs')],
                   cwd=tmp, check=True)
    with open(os.path.join(tmp, NAME), 'rb') as f:
        new = f.read()

if '--write' in sys.argv[1:]:
    with open(os.path.join(STRUCT, NAME), 'wb') as f:
        f.write(new)
    print(NAME, 'written')
    sys.exit()


def plain(b):
    """without the time in the header and the GUID"""
    b = bytearray(b)
    pe = int.from_bytes(b[0x3C:0x40], 'little')
    b[pe + 8:pe + 12] = bytes(4)
    # metadata root 'BSJB', then the stream list
    root = b.index(b'BSJB')
    i = b.index(b'#GUID\0', root) - 8
    pos = root + int.from_bytes(b[i:i + 4], 'little')
    b[pos:pos + 16] = bytes(16)
    return bytes(b)


with open(os.path.join(STRUCT, NAME), 'rb') as f:
    same = plain(f.read()) == plain(new)
print(NAME, 'is the same but for time and GUID' if same else 'is different')
sys.exit(0 if same else 1)
