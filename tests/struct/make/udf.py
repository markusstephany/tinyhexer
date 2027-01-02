# Tiny Hexer - sample UDF volumes for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

from common import P, w

def make(bs,metap,label):
    img=bytearray(bs*(300 if not metap else 340))
    def crc(b):
        c=0
        for x in b:
            c^=x<<8
            for _ in range(8): c=((c<<1)^0x1021 if c&0x8000 else c<<1)&0xFFFF
        return c
    def desc(tid,loc,body):
        h=P('<HHBBHHHI',tid,3 if metap else 2,0,0,1,crc(body),len(body),loc)
        h=bytearray(h)
        h[4]=(sum(h)-h[4])&255
        return bytes(h)+body
    def put(sec,b): assert len(b)<=bs or sec<0,len(b); img[sec*bs:sec*bs+len(b)]=b
    def cs(s):
        try: return b'\x08'+s.encode('latin-1')
        except UnicodeEncodeError: return b'\x10'+s.encode('utf-16-be')
    def ds(s,n): c=cs(s) if s else b''; return c.ljust(n-1,b'\0')+bytes([len(c)])
    ts=P('<HH5B3x',0x1000,2026,12,30,8,15,30)
    reg=lambda s: b'\0'+s.encode().ljust(23,b'\0')+b'\0'*8
    chs=b'\0OSTA Compressed Unicode'.ljust(64,b'\0')
    for i,n in enumerate([b'BEA01',b'NSR03' if metap else b'NSR02',b'TEA01']): img[32768+2048*i:32768+2048*i+
        7]=b'\0'+n+b'\1'
    part=280 if not metap else 270
    plen=len(img)//bs-part
    vds=257
    put(256,desc(2,256,P('<IIII',6*bs,vds,6*bs,vds).ljust(496,b'\0')))
    put(vds,desc(1,vds,P('<II',1,0)+ds(label,32)+P('<HHHHII',1,1,2,2,1,1)+ds('5F3A '+label,128)+chs+chs+b'\0'*16+
        reg('*Demo')+ts+reg('*Tiny Hexer test')+b'\0'*64+P('<IH',0,0)+b'\0'*22))
    put(vds+1,desc(5,vds+1,P('<IHH',2,1,0)+reg('+NSR03' if metap else '+NSR02')+b'\0'*128+P('<III',4,part,plen)+
        reg('*Tiny Hexer test')+b'\0'*(128+156)))
    maps=P('<BBHH',1,6,1,0)
    if metap: maps+=(P('<BBH',2,64,0)+reg('*UDF Metadata Partition')+P('<HHIIIIHB',1,0,0,1,0xFFFFFFFF,1,1,0)).ljust(
        64,b'\0')
    ref=1 if metap else 0
    put(vds+2,desc(6,vds+2,P('<I',3)+chs+ds(label,128)+P('<I',bs)+reg('*OSTA UDF Compliant')+P('<IIH6x',bs,0,ref)+
        P('<II',len(maps),2 if metap else 1)+reg('*Tiny Hexer test')+b'\0'*128+P('<II',0,0)+maps))
    put(vds+3,desc(8,vds+3,b'\0'*496))
    # blocks of the (metadata) partition -> sectors; the metadata file has two parts
    if metap:
        ext=[(4,3),(20,20)]
        def sec(b):
            for a,c in ext:
                if b<c: return part+a+b
                b-=c
    else:
        def sec(b): return part+b
    def fe(b,ftype,data,kind,ads=b'',ext_=False,loc=None,raw=None):
        size=data if isinstance(data,int) else len(data)
        if kind==3: ads=data
        icb=P('<IHHHBB6xH',0,4,0,1,0,ftype,kind)
        if ext_: b_=icb+P('<IIIHBBIQQQ',0,0,0x14A5,1,0,0,0,size,size,1)+ts*4+P('<II',1,0)+b'\0'*32+reg(
            '*Tiny Hexer test')+P('<QII',16,0,len(ads)); t=266
        else: b_=icb+P('<IIIHBBIQQ',0,0,0x14A5,1,0,0,0,size,1)+ts*3+P('<I',1)+b'\0'*16+reg('*Tiny Hexer test')+P(
            '<QII',16,0,len(ads)); t=261
        put(sec(b) if raw is None else raw,desc(t,b,b_+ads))
    def fid(name,block,ch,loc):
        c=cs(name) if name else b''
        b_=P('<HBB',1,ch,len(c))+P('<IIH6x',bs,block,ref)+P('<H',0)+c
        b_+=b'\0'*(-len(b_)%4)
        return desc(257,loc,b_)
    put(sec(0),desc(256,0,ts+P('<HHIIII',3,3,1,1,0,0)+chs+ds(label,128)+chs+ds('Dateien',32)+b'\0'*64+
        P('<IIH6x',bs,2,ref)+reg('*OSTA UDF Compliant')+b'\0'*48))
    put(sec(1),desc(8,1,b'\0'*496))
    root=fid('',2,10,3)+fid('hallo.txt',4,0,3)+fid('größe.txt',5,0,3)+fid('weg.txt',5,4,3)+fid('Ordner',6,2,3)+fid(
        '日本.bin',8,0,3)
    fe(2,4,root,0,P('<II',len(root),3))
    put(sec(3),root)
    fe(4,5,b'Hallo Welt',3)
    # data of files are in the normal partition
    d=11 if metap else 10
    fe(5,5,700,1,P('<IIH6x',bs,d,0)+P('<IIH6x',700-bs,d+2,0) if bs==512 else P('<IIH6x',700,d,0))
    put(part+d,b'A'*min(bs,700))
    if bs==512: put(part+d+2,b'B'*188)
    sub=fid('',2,10,6)+fid('leer.dat',7,0,6)
    fe(6,4,sub,3,ext_=True)
    fe(7,5,b'',0,ext_=True)
    fe(8,5,40,1,P('<IIH6x',40,d+3,0))
    put(part+d+3,bytes(range(40)))
    if metap:
        for r in (0,1): fe(0,250+r,23*bs,0,P('<IIII',3*bs,4,20*bs,20),ext_=True,raw=part+r)
    return bytes(img)
w('udf.bin',make(512,False,'DATEN'))
w('udf.metadata.bin',make(512,True,'Größe Ω'))
