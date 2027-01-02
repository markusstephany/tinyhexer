# Tiny Hexer - sample documents and databases for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import os
import sqlite3
import struct
import tempfile
import zlib
from common import P, r, w

# pdf with an update
o=[]
d=b'%PDF-1.4\n%\xe2\xe3\xcf\xd3\n'
for i,t in enumerate([b'<< /Type /Catalog /Pages 2 0 R >>',b'<< /Type /Pages /Kids [] /Count 0 >>'],1): o.append(
    len(d)); d+=b'%d 0 obj\n'%i+t+b'\nendobj\n'
x=len(d)
d+=b'xref\n0 3\n0000000000 65535 f \n'+b''.join(
    b'%010d 00000 n \n'%i for i in o)+b'trailer\n<< /Size 3 /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n'%x
y=len(d)
d+=b'3 0 obj\r\n(new)\r\nendobj\r\n'
z=len(d)
d+=b'xref\r\n3 1\r\n%010d 00000 n\r\ntrailer\r\n<< /Size 4 /Root 1 0 R /Prev %d >>\r\nstartxref\r\n%d\r\n%%%%EOF\r\n'%(y,x,z)
w('pdf.bin',d)
# pdf with streams
def paeth(a,b,c):
    p=a+b-c
    pa,pb,pc=abs(p-a),abs(p-b),abs(p-c)
    return a if pa<=pb and pa<=pc else b if pb<=pc else c
def png(rows,kinds):
    o=b''
    prev=bytes(len(rows[0]))
    for r,k in zip(rows,kinds):
        l=bytearray([k])
        for i,v in enumerate(r):
            a=r[i-1] if i else 0
            b=prev[i]
            c=prev[i-1] if i else 0
            l.append((v-[0,a,b,(a+b)//2,paeth(a,b,c)][k])&255)
        o+=bytes(l)
        prev=r
    return o
def build(eol):
    d=b'%PDF-1.5\n%\xe2\xe3\xcf\xd3\n'
    off={}
    def obj(n,b):
        nonlocal d
        off[n]=len(d)
        d+=b'%d 0 obj\n'%n+b+b'\nendobj\n'
    objs=[(1,b'<</Type/Catalog/Pages 2 0 R>>'),(2,b'<</Type/Pages/Kids[3 0 R]/Count 1>>')]
    head=b' '.join(b'%d %d'%(n,sum(len(x[1])+1 for x in objs[:i])) for i,(n,_) in enumerate(objs))+b' '
    body=zlib.compress(head+b' '.join(x[1] for x in objs))
    obj(4,b'<</Type/ObjStm/N 2/First %d/Filter/FlateDecode/Length %d>>stream\n'%(len(head),len(body))+body+
        b'\nendstream')
    obj(3,b'<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 100]>>')
    def xref(n,ents,extra,kinds,idx=b''):
        nonlocal d
        p=len(d)
        raw=[bytes([t])+a.to_bytes(3,'big')+bytes([b]) for t,a,b in ents]
        c=zlib.compress(png(raw,kinds)) if kinds else b''.join(raw)
        f=b'/Filter/FlateDecode/DecodeParms<</Columns 5/Predictor 12>>' if kinds else b''
        d+=b'%d 0 obj\n<</Type/XRef/Size 8/W[1 3 1]/Root 1 0 R%s%s%s/Length %d>>stream'%(n,idx,extra,f,
            len(c))+eol+c+b'\nendstream\nendobj\n'
        return p
    p1=len(d)
    a=xref(5,[(0,0,255),(2,4,0),(2,4,1),(1,off[3],0),(1,off[4],0),(1,p1,0)],b'',[2,1,2,3,4,0],b'/Index[0 6]')
    obj(6,b'<</Producer(Tiny Hexer)>>')
    p2=len(d)
    b=xref(7,[(1,off[6],0),(1,p2,0)],b'/Prev %d/Info 6 0 R'%a,None,b'/Index [ 6 2 ]')
    d+=b'startxref\n%d\n%%%%EOF\n'%b
    # for old programs: a table that names the stream
    h=d
    p3=len(h)
    h+=b'xref\n0 1\n0000000000 65535 f \n6 1\n%010d 00000 n \ntrailer\n<</Size 8/Root 1 0 R/XRefStm %d>>\nstartxref\n%d\n%%%%EOF\n'%(off[6],a,p3)
    return d,h
d,_=build(b'\n')
_,h=build(b'\r\n')
w('pdf.stream.bin',d)
w('pdf.hybrid.bin',h)
# ole: sector 0 fat, 1 directory, 2 mini fat, 3 mini stream, 4.. stream of 4096
FT=133444160000000000
def ent(n,t,child=0xffffffff,start=0,size=0,time=0):
    u=n.encode('utf-16le')+b'\0\0'
    return u.ljust(64,b'\0')+P('<HBBIII',len(u),t,1,0xffffffff,0xffffffff,child)+bytes(16)+P('<IQQIQ',0,0,time,
        start,size)
E=0xFFFFFFFE
F=0xFFFFFFFF
fat=[0xFFFFFFFD,E,E,E]+[5,6,7,8,9,10,11,E]
fat+=[F]*(128-len(fat))
h=bytes.fromhex('d0cf11e0a1b11ae1')+bytes(16)+P('<HHHHH',0x3e,3,0xfffe,9,6)+bytes(6)+P('<IIIIIIIII',0,1,1,0,4096,2,
    1,E,0)+P('<I',0)+P('<I',F)*108
d=ent('Root Entry',5,1,3,64,FT)+ent('Big stream',2,start=4,size=4096)+ent('small',2,start=0,size=5)+ent('Folder',1,
    2,time=FT)
w('ole.bin',h+P('<128I',*fat)+d+P('<128I',E,*[F]*127)+b'hello'.ljust(512,b'\0')+bytes(range(256))*16)
# msi names
d=bytearray(r('ole'))
A='0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz._'
def enc(s,table):
    r='\u4840' if table else ''
    i=0
    while i<len(s):
        if s[i] in A:
            if i+1<len(s) and s[i+1] in A: r+=chr(0x3800+A.index(s[i])+(A.index(s[i+1])<<6)); i+=2; continue
            r+=chr(0x4800+A.index(s[i]))
            i+=1
            continue
        r+=s[i]
        i+=1
    return r
hdr=struct.unpack_from('<H',d,30)[0]
ss=1<<hdr
ds=struct.unpack_from('<I',d,48)[0]
base=(ds+1)*ss
new=iter([enc('_StringData',1),enc('Binary.Größe_1',0),enc('_Columns',1),enc('File',1),'Übersicht'])
for i in range(ss//128):
    p=base+i*128
    if d[p+66]==2:
        try: s=next(new)
        except StopIteration: break
        b=s.encode('utf-16-le')+b'\0\0'
        d[p:p+64]=b.ljust(64,b'\0')
        struct.pack_into('<H',d,p+64,len(b))
w('ole.msi.bin',d)
# sqlite
with tempfile.TemporaryDirectory() as tmp:
    name=os.path.join(tmp,'t.db')
    c=sqlite3.connect(name)
    c.execute('pragma page_size=512')
    c.execute('pragma user_version=7')
    c.execute('create table t(a,b)')
    c.execute('create index i on t(a)')
    c.execute("insert into t values(1,'x')")
    c.commit()
    c.close()
    with open(name,'rb') as f:
        b=bytearray(f.read())
# the version of the library that wrote it
b[96:100]=P('>I',3045001)
w('sqlite.bin',b)
