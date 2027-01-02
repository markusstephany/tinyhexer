# Tiny Hexer - sample 3D models for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import zlib
from common import P, w

# PLY: a pyramid
V=[(-1,-1,0),(1,-1,0),(1,1,0),(-1,1,0),(0,0,1.5)]
F=[(0,1,2,3),(0,4,1),(1,4,2),(2,4,3),(3,4,0)]
def ply(e,name):
    h=f"ply\nformat {name} 1.0\ncomment made by hand\nelement vertex 5\nproperty float x\nproperty float y\nproperty float z\nproperty uchar red\nproperty double quality\nelement face 5\nproperty list uchar int vertex_indices\nproperty short flags\nelement edge 2\nproperty int vertex1\nproperty int vertex2\nend_header\n".encode()
    for i,v in enumerate(V): h+=P(e+'3fBd',*v,i*50,i/8)
    for i,f in enumerate(F): h+=P(e+'B%dih'%len(f),len(f),*f,-i)
    return h+P(e+'4i',0,1,1,2)
w('ply.bin',ply('<','binary_little_endian'))
w('ply.big endian.bin',ply('>','binary_big_endian'))
w('ply.text.bin',b"ply\r\nformat ascii 1.0\r\nelement vertex 3\r\nproperty float x\r\nproperty float y\r\nproperty float z\r\nelement face 1\r\nproperty list uchar int vertex_indices\r\nend_header\r\n0 0 0\r\n1 0 0\r\n0 1 0\r\n3 0 1 2\r\n")
w('stl.text.bin',b"solid triangle\n  facet normal 0 0 1\n    outer loop\n      vertex 0 0 0\n      vertex 1 0 0\n      vertex 0 1 0\n    endloop\n  endfacet\nendsolid triangle\n")
# binary, but its header begins like the text form
w('stl.solid.bin',b'solid cube, binary'.ljust(80,b' ')+P('<I',2)+P('<12fH',0,0,1,0,0,0,1,0,0,0,1,0,0)+
    P('<12fH',0,0,1,1,0,0,1,1,0,0,1,0,0x7C1F))
def block(t,par,data,comp=0):
    d=data
    if comp==1: d=zlib.compress(data,9)[2:-4]
    b=P('<HHI',t,comp,len(data))
    if comp: b+=P('<I',len(d))
    b+=par+d
    return b+P('<I',zlib.crc32(b))
png=b'\x89PNG\r\n\x1a\n'+b''.join(P('>I',len(x))+t+x+P('>I',zlib.crc32(t+x)) for t,
    x in((b'IHDR',P('>IIBBBBB',2,2,8,2,0,0,0)),(b'IDAT',zlib.compress(b'\0'+b'\xff\x80\0'*2+b'\0'+b'\0\x80\xff'*2)),
    (b'IEND',b'')))
z=P('<H',0)
w('bgcode.bin',b'GCDE'+P('<IH',1,1)+block(0,z,b'Producer=Tiny Hexer sample\n')+
    block(3,z,b'printer_model=NONE\nlayer_height=0.2\n')+block(5,P('<HHH',0,2,2),png)+
    block(4,z,b'filament used [mm]=1.5\n')+block(2,z,b'fill_density=15%\nperimeters=2\n'*8,1)+
    block(1,z,b'G28\nG1 X10 Y10 F3000\nG1 X20 E0.5\nM84\n'))
