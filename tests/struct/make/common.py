# Tiny Hexer - common parts of the sample makers
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import struct

P = struct.pack

# name -> content of all samples made so far
FILES = {}


def w(name, data):
    FILES[name] = bytes(data)


def r(name):
    """a copy of a sample made before, to be changed"""
    return bytearray(FILES[name + '.bin'])
