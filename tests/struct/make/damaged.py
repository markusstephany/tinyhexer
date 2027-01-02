# Tiny Hexer - cut and damaged samples for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import struct
from common import r, w

b=r('fat')
w('fat.short.bin',b[:200])
b=r('ntfs')
w('ntfs.short.bin',b[:200])
b=r('7z.files')
b[12:20]=struct.pack('<Q',2**63-4)
w('7z.huge.bin',b)
b=r('elf')
b[40:48]=struct.pack('<Q',2**63-8)
b[32:40]=struct.pack('<Q',2**63-8)
w('elf.huge.bin',b)
b=r('windows shortcut')
w('windows shortcut.short.bin',b[:90])
b=r('zip.stream')
w('zip.short.bin',b[:20])
b=bytes(r('ply'))
i=b.index(b'element vertex ')
j=b.index(b'\n',i)
w('ply.items.bin',b[:i]+b'element vertex many'+b[j:])
