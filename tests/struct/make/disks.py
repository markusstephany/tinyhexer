# Tiny Hexer - sample disks and volumes for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import struct
import uuid
import zlib
from common import P, r, w

# mbr
b=bytearray(1024)
b[440:446]=P('<IH',0x12345678,0)
b[446:462]=P('<B3sB3sII',0x80,b'\x20\x21\0',7,b'\xfe\xff\xff',1,1)
b[462:478]=P('<B3sB3sII',0,b'\0\0\0',0x83,b'\0\0\0',2048,409600)
b[510:512]=b'\x55\xaa'
w('mbr.bin',b)
# gpt with protective mbr, 128 entries
def gpt():
    b=bytearray(512*40)
    b[446:462]=P('<B3sB3sII',0,b'\0\2\0',0xee,b'\xff\xff\xff',1,0xffffffff)
    b[510:512]=b'\x55\xaa'
    g=lambda s:uuid.UUID(s).bytes_le
    e=g('C12A7328-F81F-11D2-BA4B-00A0C93EC93B')+g('11111111-2222-3333-4455-66778899AABB')+P('<QQQ',34,35,
        1)+'EFI System'.encode('utf-16le').ljust(72,b'\0')
    e2=g('0FC63DAF-8483-4772-8E79-3D69D8477DE4')+g('21111111-2222-3333-4455-66778899AABB')+P('<QQQ',2048,411647,
        0)+'Größe'.encode('utf-16le').ljust(72,b'\0')
    ents=(e+bytes(128)+e2).ljust(128*128,b'\0')
    b[1024:1024+len(ents)]=ents
    h=lambda c:b'EFI PART'+P('<IIIIQQQQ',0x10000,92,c,0,1,411682,34,411648)+g(
        'A1111111-2222-3333-4455-66778899AABB')+P('<QIII',2,128,128,zlib.crc32(ents))
    b[512:512+92]=h(zlib.crc32(h(0)))
    return b
w('gpt.bin',gpt())
# exfat
b=bytearray(512)
b[0:3]=b'\xeb\x76\x90'
b[3:11]=b'EXFAT   '
b[64:112]=P('<QQIIIIIIHHBBBBB7x',2048,204800,128,128,256,25568,5,0xCAFE1234,0x100,0,9,3,1,0x80,42)[:48]
b[510:512]=b'\x55\xaa'
w('exfat.bin',b)
# ext4
b=bytearray(4096)
s=1024
struct.pack_into('<13I',b,s,65536,262144,13107,200000,65000,0,2,2,32768,32768,8192,1700000000,1700000100)
struct.pack_into('<6HIIIIHH',b,s+52,3,0xffff,0xEF53,1,1,0,1690000000,0,0,1,0,0)
struct.pack_into('<IHHIII',b,s+84,11,256,0,0x3c,0x2c2,0x46b)
b[s+104:s+120]=uuid.UUID('12345678-9abc-def0-1234-56789abcdef0').bytes
b[s+120:s+124]=b'data'
b[s+136:s+140]=b'/mnt'
struct.pack_into('<H',b,s+254,64)
w('ext.bin',b)
# iso
bs=2048
b=bytearray(bs*20)
both=lambda n:P('<I',n)+P('>I',n)
b2=lambda n:P('<H',n)+P('>H',n)
def rec(nm,ex,l,f):
    r=bytes([0,0])+both(ex)+both(l)+b'\x7c\1\2\3\4\5\0'+bytes([f,0,0])+b2(1)+bytes([len(nm)])+nm
    if len(r)%2: r+=b'\0'
    return bytes([len(r)])+r[1:]
v=bytearray(bs)
v[0]=1
v[1:7]=b'CD001\1'
v[8:40]=b'LINUX'.ljust(32)
v[40:72]=b'TESTDISK'.ljust(32)
v[80:88]=both(20)
v[120:124]=b2(1)
v[124:128]=b2(1)
v[128:132]=b2(bs)
v[132:140]=both(10)
v[140:144]=P('<I',19)
v[156:190]=rec(b'\0',18,bs,2)
v[190:702]=b' '*512
v[318:327]=b'STEPHANYS'
v[813:829]=b'2026122912000000'
v[830:846]=b'2026122912000000'
b[16*bs:17*bs]=v
b[17*bs]=255
b[17*bs+1:17*bs+7]=b'CD001\1'
d=rec(b'\0',18,bs,2)+rec(b'\1',18,bs,2)+rec(b'README.TXT;1',19,13,0)+rec(b'SUB',18,bs,2)
b[18*bs:18*bs+len(d)]=d
b[19*bs:19*bs+13]=b'Hello, world!'
w('iso.bin',b)
# boot sectors of FAT16 and NTFS
b=bytearray(512)
b[0:3]=b'\xeb\x3c\x90'
b[3:11]=b'MSDOS5.0'
struct.pack_into('<HBHBHHBHHHII',b,11,512,4,1,2,512,20480,0xf8,20,63,255,0,0)
b[38]=0x29
b[54:62]=b'FAT16   '
b[510:]=b'\x55\xaa'
w('fat.bin',b)
b=bytearray(512)
b[0:3]=b'\xeb\x52\x90'
b[3:11]=b'NTFS    '
struct.pack_into('<HB',b,11,512,8)
b[21]=0xf8
struct.pack_into('<QQQ',b,40,20479,100,2000)
b[64]=0xf6
b[68]=1
b[510:]=b'\x55\xaa'
w('ntfs.bin',b)
# iso with joliet
d=bytearray(r('iso'))
pv=bytearray(d[0x8000:0x8800])
j=bytearray(pv)
j[0]=2
def text(o,n,s):
    b=s.encode('utf-16-be')
    assert len(b)<=n
    j[o:o+n]=b+b'\0 '*((n-len(b))//2)
text(8,32,'TESTSYS')
text(40,32,'Größe Žluť')
j[88:91]=b'%/E'
text(190,128,'Satz')
text(318,128,'Тест')
text(446,128,'東京')
text(574,128,'MKISO')
end=bytearray(2048)
end[0]=255
end[1:7]=b'CD001\1'
out=bytearray(32768)+pv+j+end
w('iso.joliet.bin',out)
# gpt small
d=bytearray(r('gpt'))
for i,(l,n) in enumerate([(600,'Daten Größe'),(1,'Данные 😀')]):
    p=1024+128*i
    f=struct.unpack_from('<Q',d,p+32)[0]
    struct.pack_into('<Q',d,p+40,f+l-1)
    d[p+56:p+128]=n.encode('utf-16-le').ljust(72,b'\0')
w('gpt.small.bin',d)
def cs(s):
    c=0
    for b in s: c=(((c&1)<<7)+(c>>1)+b)&255
    return c
# directories of FAT12 and FAT32
dt=(2023-1980)<<9|11<<5|14
tm=22<<11|13<<5|10
def ent(s,a,cl=0,size=0): return s+bytes([a])+bytes(8)+P('<HHHHI',cl>>16,tm,dt,cl&65535,size)
def lfn(n,s):
    u=n.encode('utf-16le')+b'\0\0'
    u+=b'\xff'*((-len(u))%26)
    k=len(u)//26
    r=b''
    for i in range(k,0,-1):
        q=u[(i-1)*26:i*26]
        r+=bytes([i|(0x40 if i==k else 0)])+q[:10]+b'\x0f\0'+bytes([cs(s)])+q[10:22]+b'\0\0'+q[22:]
    return r
L=b'ALONGE~1TXT'
root=ent(b'VOLUME     ',8)+lfn('A longer näme.txt',L)+ent(L,0x20,2,13)+ent(b'\xe5ONE    TXT',0x20)+ent(
    b'SUB        ',0x10,3)
sub=ent(b'.          ',0x10,3)+ent(b'..         ',0x10)+lfn('wrong sum',b'OTHER   BIN')+ent(b'DATA    BIN',0x21,4,
    700)
def boot(rsvd,re,tot,f16,f32=0,rc=0):
    b=b'\xeb\x3c\x90MSDOS5.0'+P('<HBHBHHBHHHII',512,1,rsvd,1,re,tot,0xf8,f16,1,1,0,0)
    if f32: b+=P('<IHHI',f32,0,0,rc)
    return b.ljust(510,b'\0')+b'\x55\xaa'
S=lambda b,n=512:b.ljust(n,b'\0')
w('fatdir.bin',S(boot(1,16,64,1))+S(b'\xf8\xff\xff\xff\xff\xff')+S(root)+S(b'Hello, world!')+S(sub))
a=root+b''
a=a+ent(b'FILL    DAT',0x20)*(16-len(a)//32)
w('fatdir.fat32.bin',S(boot(1,0,64,0,1,2))+S(P('<6I',0x0ffffff8,0x0fffffff,4,0x0fffffff,0x0fffffff,0))+a+S(sub)+
    S(ent(b'LAST    TXT',0x20,5,3)))
w('fatdir.folder.bin',S(sub))
# long names and the code page of DOS
d=bytearray(r('fatdir'))
root=d.index(b'VOLUME     \x08')
def short(b):
    s=0
    for c in b: s=(((s&1)<<7)+(s>>1)+c)&255
    return s
d[root:root+11]=b'TESTVOL \x9aME'
e=[root+32*i for i in range(1,6)]
# the long name pieces: attributes 0x0F
ln=[x for x in e if d[x+11]==0x0F and d[x]!=0xE5]
sn=ln[-1]+32
d[sn:sn+11]=b'\x9aNGER~1 TXT'
name='Übergröße, дата €.txt'
u=[ord(c) for c in name]+[0]
n=len(ln)
u+= [0xFFFF]*(13*n-len(u))
assert len(u)==13*n,(len(u),n)
for i,x in enumerate(reversed(ln)):
    q=u[i*13:i*13+13]
    for k,o in enumerate([1,3,5,7,9,14,16,18,20,22,24,28,30]): struct.pack_into('<H',d,x+o,q[k])
    d[x+13]=short(d[sn:sn+11])
w('fatdir.names.bin',d)
