# Tiny Hexer - translates the call stacks of a log
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

"""Translate the call stacks of a Tiny Hexer log into file:line.

The log writes frames as 'tinyhexer.exe+0x1A2B3' (module and offset). With the
detached debug file of the same build (tinyhexer.dbg next to the exe in bin,
made by tools/build.ps1, not part of the package) gdb from the Lazarus
installation finds the line.

    python -I tools/logstack.py LOGFILE [BIN_DIR]

Prints the log with ' -> unit.pas:123 (function)' after every frame it can
translate. BIN_DIR defaults to bin next to this tool.
"""
import os
import re
import struct
import subprocess
import sys

GDB = r'C:\lazarus\mingw\x86_64-win64\bin\gdb.exe'
FRAME = re.compile(r'([\w.\-]+\.(?:exe|thp|dll))\+0x([0-9A-Fa-f]+)')


def image_base(path):
    with open(path, 'rb') as f:
        data = f.read(4096)
    pe = struct.unpack_from('<I', data, 0x3C)[0]
    magic = struct.unpack_from('<H', data, pe + 24)[0]
    if magic == 0x20B:  # PE32+
        return struct.unpack_from('<Q', data, pe + 24 + 24)[0]
    return struct.unpack_from('<I', data, pe + 24 + 28)[0]


def lookup(module_path, offsets):
    """offset -> 'file:line (function)' via gdb, for the offsets of one module."""
    dbg = os.path.splitext(module_path)[0] + '.dbg'
    if not os.path.exists(dbg) or not os.path.exists(GDB):
        return {}
    base = image_base(module_path)
    args = [GDB, '-batch', '-nx', '-ex', 'symbol-file ' + dbg.replace('\\', '/')]
    for off in offsets:
        args += ['-ex', 'echo @@%x\\n' % off, '-ex', 'info line *0x%x' % (base + off)]
    out = subprocess.run(args, capture_output=True, text=True, errors='replace').stdout
    result = {}
    cur = None
    for line in out.splitlines():
        if line.startswith('@@'):
            cur = int(line[2:], 16)
            continue
        m = re.match(r'Line (\d+) of "([^"]+)"\s+(?:starts at|is at) address \S+ <([^+>]+)', line)
        if cur is not None and m and cur not in result:
            result[cur] = '%s:%s (%s)' % (os.path.basename(m.group(2)), m.group(1), m.group(3))
    return result


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    log = sys.argv[1]
    bin_dir = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), '..', 'bin')
    with open(log, encoding='utf-8', errors='replace') as f:
        text = f.read().splitlines()
    wanted = {}
    for line in text:
        for mod, off in FRAME.findall(line):
            wanted.setdefault(mod.lower(), set()).add(int(off, 16))
    found = {}
    for mod, offs in wanted.items():
        path = None
        for root, _dirs, files in os.walk(bin_dir):
            for name in files:
                if name.lower() == mod:
                    path = os.path.join(root, name)
                    break
            if path:
                break
        if path:
            found[mod] = lookup(path, sorted(offs))
    for line in text:
        m = FRAME.search(line)
        if m:
            info = found.get(m.group(1).lower(), {}).get(int(m.group(2), 16))
            if info:
                line += '  -> ' + info
        print(line)
    return 0


if __name__ == '__main__':
    sys.exit(main())
