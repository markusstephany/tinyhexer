# Tiny Hexer - makes the samples for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# Usage: python -I make.py           compares with the samples in tests/struct
#        python -I make.py --write   writes them
# exe.net.bin is the output of a compiler, see net.py.

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STRUCT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

from common import FILES

for name in ('disks', 'ntfs', 'udf', 'media', 'archives', 'programs', 'documents', 'models',
             'coin', 'damaged'):
    importlib.import_module(name)

if '--write' in sys.argv[1:]:
    for name, data in FILES.items():
        with open(os.path.join(STRUCT, name), 'wb') as f:
            f.write(data)
    print(len(FILES), 'samples written')
    sys.exit()

bad = []
for name, data in FILES.items():
    path = os.path.join(STRUCT, name)
    if not os.path.exists(path):
        bad.append('missing: ' + name)
    elif open(path, 'rb').read() != data:
        bad.append('different: ' + name)
for name in sorted(os.listdir(STRUCT)):
    if name.endswith('.bin') and name not in FILES and name != 'exe.net.bin':
        bad.append('not made here: ' + name)
print('\n'.join(bad + ['%d samples made, %d problems' % (len(FILES), len(bad))]))
sys.exit(1 if bad else 0)
