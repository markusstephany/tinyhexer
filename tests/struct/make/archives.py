# Tiny Hexer - sample archives for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import io
import lzma
import struct
import tarfile
import zipfile
import zlib
from common import P, w

# 7z
h=b'\1\5\0\0'
st=P('<QQI',10,len(h),zlib.crc32(h))
w('7z.bin',b'7z\xbc\xaf\x27\x1c\0\4'+P('<I',zlib.crc32(st))+st+bytes(range(10))+h)
# gzip
z=zlib.compressobj(9,zlib.DEFLATED,-15)
d=b'Hello, world!'*5
z=z.compress(d)+z.flush()
w('gzip.bin',b'\x1f\x8b\x08\x1e'+P('<I',1700000000)+b'\2\3'+P('<H',6)+b'AB\2\0xy'+b'hello.txt\0a comment\0'+
    P('<H',0x1234)+z+P('<II',zlib.crc32(d),len(d)))
# tar
o=io.BytesIO()
t=tarfile.open(fileobj=o,mode='w',format=tarfile.USTAR_FORMAT)
def add(n,d=b'',ty=tarfile.REGTYPE,l=''):
    i=tarfile.TarInfo(n)
    i.size=len(d)
    i.mtime=1700000000
    i.type=ty
    i.linkname=l
    i.uname='user'
    i.gname='group'
    i.uid=1000
    i.gid=1000
    t.addfile(i,io.BytesIO(d))
add('dir',ty=tarfile.DIRTYPE)
add('dir/hello.txt',b'Hello, world!')
add('link',ty=tarfile.SYMTYPE,l='dir/hello.txt')
add('a'*90+'/'+'b'*60,b'x'*600)
t.close()
b=o.getvalue()
w('tar.bin',b.rstrip(b'\0').ljust((len(b.rstrip(b'\0'))+511)//512*512,b'\0')+bytes(1024))
# cab
dt=(2023-1980)<<9|11<<5|14
tm=22<<11|13<<5|10
files=P('<IIHHHH',5,0,0,dt,tm,0x20)+b'a.txt\0'+P('<IIHHHH',3,5,0xFFFE,dt,tm,0x21)+b'dir\\b.txt\0'
def cab(off,size):
    h=b'MSCF'+P('<IIIIIBBHHHHH',0,size,0,off,0,3,1,1,2,6,1234,0)+P('<HBB',4,2,0)+b'RSRV'+b'next.cab\0disk 2\0'
    return h
hl=len(cab(0,0))
fo=hl+10
do=fo+len(files)
data=P('<IHH',0,8,8)+b'Hello123'
w('cab.bin',cab(fo,do+len(data))+P('<IHH',do,1,0)+b'xy'+files+data)
# 7z with files
def num(n):
    for k in range(8):
        if n < 1<<(7*(k+1)):
            first=(0xFF<<(8-k))&0xFF | (n>>(8*k))
            return bytes([first])+ (n&((1<<(8*k))-1)).to_bytes(k,'little')
    return b'\xff'+n.to_bytes(8,'little')
def bits(l):
    o=bytearray((len(l)+7)//8)
    for i,b in enumerate(l):
        if b: o[i//8]|=0x80>>(i%8)
    return bytes(o)
crc=lambda b: struct.pack('<I',zlib.crc32(b))
def wrap(body,hdr,name):
    s=struct.pack('<QQ',len(body),len(hdr))+crc(hdr)
    w(name,b'7z\xbc\xaf\x27\x1c\0\4'+crc(s)+s+body+hdr)
def pack(d):
    f=[{'id':lzma.FILTER_LZMA1,'dict_size':1<<16}]
    return lzma.compress(d,lzma.FORMAT_RAW,filters=f), b'\x5d'+struct.pack('<I',1<<16)
def files(names,empty,emptyfile,times,attrs):
    o=num(len(names))
    P=lambda i,b: bytes([i])+num(len(b))+b
    o+=P(14,bits(empty))+P(15,bits(emptyfile))+P(17,b'\0'+b''.join(n.encode('utf-16-le')+b'\0\0' for n in names))
    o+=P(20,b'\0'+bits([t is not None for t in times])+b'\0'+
        b''.join(struct.pack('<Q',(t+11644473600)*10**7) for t in times if t is not None))
    o+=P(21,b'\1\0'+b''.join(struct.pack('<I',a) for a in attrs))
    return o+b'\0'
A=b'Hallo Welt, '*20
B_=b'zweite Datei '*10
C=bytes(range(100))
p1,pr=pack(A+B_)
p2=C
coder=lambda i,pr=b'': bytes([len(i)|(0x20 if pr else 0)])+i+((num(len(pr))+pr) if pr else b'')
def hdr():
    s=b'\x06'+num(0)+num(2)+b'\x09'+num(len(p1))+num(len(p2))+b'\0'
    s+=b'\x07\x0b'+num(2)+b'\0'+num(1)+coder(b'\3\1\1',pr)+num(1)+coder(b'\0')+b'\x0c'+num(len(A+B_))+num(
        len(C))+b'\x0a\0'+bits([0,1])+crc(C)+b'\0'
    s+=b'\x08\x0d'+num(2)+num(1)+b'\x09'+num(len(A))+b'\x0a\1'+crc(A)+crc(B_)+b'\0\0'
    return b'\1\4'+s+b'\5'+files(['hallo.txt','sub/größe.txt','sub/daten.bin','sub','leer.txt'],[0,0,0,1,1],[0,1],
        [1798600000,1798600001,None,1798600002,0],[0x20,0x20,0x21,0x10,0x20])+b'\0'
H=hdr()
wrap(p1+p2,H,'7z.files.bin')
e,ep=pack(H)
wrap(p1+p2+e,b'\x17\x06'+num(len(p1+p2))+num(1)+b'\x09'+num(len(e))+b'\0\x07\x0b'+num(1)+b'\0'+num(1)+
    coder(b'\3\1\1',ep)+b'\x0c'+num(len(H))+b'\x0a\1'+crc(H)+b'\0\0','7z.encoded.bin')
# rar
def crc16(b): return zlib.crc32(b)&0xFFFF
def old(t,fl,body,data=b''):
    h=struct.pack('<BHH',t,fl,7+len(body))+body
    return struct.pack('<H',crc16(h))+h+data
def f(name,size,data,fl=0x8000,m=0x30,uni=b''):
    nm=name+uni
    tm=(14<<11)|(5<<5)|10
    dt=((2026-1980)<<9)|(12<<5)|30
    return old(0x74,fl,struct.pack('<IIBIHHBBHI',len(data),size,2,zlib.crc32(data),tm,dt,29,m,len(nm),0x20)+nm,data)
a=b'Rar!\x1a\x07\x00'+old(0x73,8,bytes(6))+f(b'hallo.txt',5,b'hello')+f(b'sub\\gro\x81.bin',300,bytes(range(40)),
    0x8200,0x33,b'\0'+b'\x00gro\xfc')+old(0x7B,0x4000,b'')
w('rar.old.bin',a)
def vi(n):
    o=b''
    while True:
        b=n&127
        n>>=7
        if n: o+=bytes([b|128])
        else: return o+bytes([b])
def new(t,fl,body,extra=b'',data=b''):
    h=vi(t)+vi(fl|(1 if extra else 0)|(2 if data else 0))+(vi(len(extra)) if extra else b'')+(
        vi(len(data)) if data else b'')+body+extra
    h=vi(len(h))+h
    return struct.pack('<I',zlib.crc32(h))+h+data
def f5(name,size,data,comp,attr=0x20,fl=6,extra=b''):
    n=name.encode()
    return new(2,0,vi(fl)+vi(size)+vi(attr)+(struct.pack('<I',1798600000) if fl&2 else b'')+
        (struct.pack('<I',zlib.crc32(data)) if fl&4 else b'')+vi(comp)+vi(0)+vi(len(n))+n,extra,data)
b=b'Rar!\x1a\x07\x01\x00'+new(1,0,vi(4))+f5('hallo.txt',5,b'hello',0)+f5('größe/daten.bin',70000,bytes(range(200)),
    (3<<7)|(1<<10),extra=vi(3)+vi(3)+b'\x01\x02')+f5('größe',0,b'',0,0x10,3)+new(5,0,vi(0))
w('rar.bin',b)
# zip
D=(2026,12,31,1,0,0)
class NoSeek(io.RawIOBase):
    def __init__(s): s.b=bytearray()
    def writable(s): return True
    def write(s,d): s.b+=bytes(d); return len(d)
def zi(n): i=zipfile.ZipInfo(n,D); i.compress_type=8; i.create_system=0; return i
o=NoSeek()
z=zipfile.ZipFile(o,'w',8)
z.writestr(zi('readme.txt'),'hello '*50)
z.writestr(zi('empty.txt'),'')
z.writestr(zi('folder/more.txt'),'world')
z.close()
w('zip.stream.bin',o.b)
# zip64: every size and offset in the extra data, one entry streamed
def ent(n,data,stream):
    n=n.encode()
    d=zlib.compress(data,9)[2:-4]
    crc=zlib.crc32(data)
    return n,d,crc,len(data),stream
b=bytearray()
C=bytearray()
E=[ent('big.txt',b'hello '*50,0),ent('stream.txt',b'world '*9,1)]
for n,d,crc,u,s in E:
    of=len(b)
    us,cs=(0,0) if s else (u,len(d))
    b+=struct.pack('<IHHHHHIIIHH',0x04034b50,45,8*s,8,0x0800,0x5d9f,0 if s else crc,0xffffffff,0xffffffff,len(n),
        20)+n+struct.pack('<HHQQ',1,16,us,cs)+d
    if s: b+=struct.pack('<IIQQ',0x08074b50,crc,len(d),u)
    C+=struct.pack('<IHHHHHHIIIHHHHHII',0x02014b50,45,45,8*s,8,0x0800,0x5d9f,crc,0xffffffff,0xffffffff,len(n),28,0,
        0,0,0,0xffffffff)+n+struct.pack('<HHQQQ',1,24,u,len(d),of)
co=len(b)
b+=C
e=len(b)
b+=struct.pack('<IQHHIIQQQQ',0x06064b50,44,45,45,0,0,2,2,len(C),co)+struct.pack('<IIQI',0x07064b50,0,e,
    1)+struct.pack('<IHHHHIIH',0x06054b50,0,0,0xffff,0xffff,0xffffffff,0xffffffff,0)
w('zip.zip64.bin',b)
# 3mf
b=io.BytesIO()
z=zipfile.ZipFile(b,'w')
def a(n,s,c):
    i=zipfile.ZipInfo(n,(2026,12,30,12,0,0))
    i.compress_type=c
    i.create_system=0
    z.writestr(i,s)
a('[Content_Types].xml','<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="model" ContentType="application/vnd.ms-package.3dmanufacturing-3dmodel+xml"/></Types>',8)
a('_rels/.rels','<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Target="/3D/3dmodel.model" Id="rel0" Type="http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel"/></Relationships>',8)
a('3D/3dmodel.model','<?xml version="1.0" encoding="UTF-8"?><model unit="millimeter" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02"><resources><object id="1" type="model"><mesh><vertices><vertex x="0" y="0" z="0"/><vertex x="10" y="0" z="0"/><vertex x="0" y="10" z="0"/><vertex x="0" y="0" z="10"/></vertices><triangles><triangle v1="0" v2="2" v3="1"/><triangle v1="0" v2="1" v3="3"/><triangle v1="1" v2="2" v3="3"/><triangle v1="2" v2="0" v3="3"/></triangles></mesh></object></resources><build><item objectid="1"/></build></model>',8)
z.close()
w('zip.3mf.bin',b.getvalue())
