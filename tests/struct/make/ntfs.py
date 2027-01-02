# Tiny Hexer - a sample NTFS volume for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import struct
from common import P, r, w

C=1024
RS=1024
IS=4096
T=134430736000000000
def fix(b,ofs):
    b=bytearray(b)
    n=len(b)//512
    u=0x0123
    struct.pack_into('<H',b,ofs,u)
    for i in range(n):
        e=i*512+510
        b[ofs+2+2*i:ofs+4+2*i]=b[e:e+2]
        struct.pack_into('<H',b,e,u)
    return bytes(b)
def res(t,val,name='',num=0,idx=0):
    nm=name.encode('utf-16-le')
    o=24+len(nm)
    o+=-o%8
    ln=o+len(val)
    ln+=-ln%8
    return (P('<IIBBHHHIHBB',t,ln,0,len(name),24,0,num,len(val),o,idx,0)+nm).ljust(o,b'\0').__add__(val).ljust(ln,
        b'\0')
def runs(l):
    r=b''
    last=0
    for c,o in l:
        a=c.to_bytes(1 if c<128 else 2,'little')
        if o is None: r+=bytes([len(a)])+a; continue
        d=o-last
        last=o
        n=1
        while not -(1<<(8*n-1))<=d<(1<<(8*n-1)): n+=1
        r+=bytes([len(a)|n<<4])+a+d.to_bytes(n,'little',signed=True)
    return r+b'\0'
def non(t,l,size,name='',num=0,flags=0):
    nm=name.encode('utf-16-le')
    o=64+len(nm)
    o+=-o%8
    r=runs(l)
    ln=o+len(r)
    ln+=-ln%8
    tot=sum(c for c,_ in l)
    return (P('<IIBBHHHQQHHIQQQ',t,ln,1,len(name),64,flags,num,0,tot-1,o,0,0,tot*C,size,size)+nm).ljust(o,
        b'\0').__add__(r).ljust(ln,b'\0')
def fn(name,par,size,d,sp=3,t=T):
    return P('<Q4QQQIIBB',par|5<<48,t,t,t,t,(size+C-1)//C*C,size,0x10000000 if d else 0x20,0,len(name),
        sp)+name.encode('utf-16-le')
def std(a): return P('<4QIIIIIIQQ',T,T+10000000,T,T,a,0,0,0,0,256,0,4711)
def rec(no,attrs,fl=1,seq=1,links=1):
    b=b''.join(attrs)+P('<II',0xFFFFFFFF,0)
    used=56+len(b)
    assert used<=RS-8,used
    h=b'FILE'+P('<HHQHHHHIIQHHI',48,3,0x1234,seq,links,56,fl,used,RS,0,len(attrs),0,no)
    return fix((h.ljust(56,b'\0')+b).ljust(RS,b'\0'),48)
def ent(no,f):
    ln=16+len(f)
    ln+=-ln%8
    return (P('<QHHHH',no|1<<48,ln,len(f),0,0)+f).ljust(ln,b'\0')
def idx(ents,first,big,alloc=None):
    b=b''.join(ents)+(P('<QHHHHQ',0,24,0,3,0,0) if big==1 else P('<QHHHH',0,16,0,2,0))
    return P('<IIII',first,first+len(b),alloc or first+len(b),1 if big else 0)+b'\0'*(first-16)+b
def iroot(ents,big): return P('<IIIB3x',0x30,1,IS,4)+idx(ents,16,big)
def indx(vcn,ents):
    i=idx(ents,40,0,IS-24)
    return fix((b'INDX'+P('<HHQQ',40,9,0x55,vcn)+i).ljust(IS,b'\0'),40)
def vol():
    img=bytearray(64*C)
    def put(c,b): img[c*C:c*C+len(b)]=b
    boot=bytearray(512)
    boot[:11]=b'\xEB\x52\x90NTFS    '
    struct.pack_into('<HB',boot,11,512,2)
    boot[21]=0xF8
    struct.pack_into('<QQQ',boot,40,127,8,40)
    boot[64]=0xF6
    boot[68]=4
    struct.pack_into('<Q',boot,72,0x1122334455667788)
    boot[510:]=b'\x55\xAA'
    put(0,bytes(boot))
    names=[('$MFT',0),('$MFTMirr',4096),('$LogFile',2048),('$Volume',0),('$AttrDef',2560)]
    long_='Ein sehr langer Name über das Ende des Sektors hinaus, damit die Prüfwerte zählen'
    files=[(8,'notiz.txt',22,0),(9,long_+'.txt',3000,0),(10,'Bilder',0,1),(11,'lücke.dat',9000,0)]
    mftruns=[(8,8),(4,30)]
    R={}
    R[0]=rec(0,[res(0x10,std(6)),res(0x30,fn('$MFT',5,12*RS,0),num=1,idx=1),non(0x80,mftruns,12*RS,num=2),
        non(0xB0,[(1,20)],8,num=3)])
    R[1]=rec(1,[res(0x10,std(6)),res(0x30,fn('$MFTMirr',5,4096,0),idx=1),non(0x80,[(4,40)],4096)])
    R[2]=rec(2,[res(0x10,std(6)),res(0x30,fn('$LogFile',5,2048,0),idx=1),non(0x80,[(2,22)],2048)])
    R[3]=rec(3,[res(0x10,std(6)),res(0x30,fn('$Volume',5,0,0),idx=1),res(0x60,'Größe'.encode('utf-16-le')),
        res(0x70,P('<QBBH',0,3,1,0))])
    R[4]=rec(4,[res(0x10,std(6)),res(0x30,fn('$AttrDef',5,2560,0),idx=1),non(0x80,[(3,24)],2560)])
    e1=[ent(0,fn('$MFT',5,12*RS,0)),ent(10,fn('Bilder',5,0,1))]
    e2=[ent(9,fn('EINSEH~1.TXT',5,3000,0,2)),ent(9,fn(long_+'.txt',5,3000,0,1)),ent(11,fn('lücke.dat',5,9000,0)),
        ent(8,fn('notiz.txt',5,22,0))]
    e2=[ent(9,fn('füller%02d.txt'%i,5,i,0)) for i in range(3)]+e2
    R[5]=rec(5,[res(0x10,std(6)),res(0x30,fn('.',5,0,1),idx=1),res(0x90,iroot([],1),'$I30'),
        non(0xA0,[(4,44),(4,48+4)],8192,'$I30'),res(0xB0,b'\3'+b'\0'*7,'$I30')],3)
    put(44,indx(0,e1))
    put(52,indx(4,e2))
    R[8]=rec(8,[res(0x10,std(0x20)),res(0x30,fn('notiz.txt',5,22,0),idx=1),res(0x40,bytes(range(16))),
        res(0x80,b'Ein kurzer Text.\r\nEnde'),res(0x80,b'[ZoneTransfer]\r\nZoneId=3\r\n','Zone.Identifier')])
    R[9]=rec(9,[res(0x10,std(0x21)),res(0x30,fn('EINSEH~1.TXT',5,3000,0,2),idx=1),
        res(0x30,fn(long_+'.txt',5,3000,0,1),idx=1),non(0x80,[(3,58)],3000)],links=2)
    R[10]=rec(10,[res(0x10,std(0x10)),res(0x30,fn('Bilder',5,0,1),idx=1),
        res(0x90,iroot([ent(11,fn('innen.bin',10,5,0))],0),'$I30')],3)
    R[11]=rec(11,[res(0x10,std(0x220)),res(0x30,fn('lücke.dat',5,9000,0),idx=1),
        non(0x80,[(2,61),(5,None),(2,36)],9000,flags=0x8000)],0)
    for i in range(12):
        c=8+i if i<8 else 30+i-8
        if i in R: put(c,R[i])
        else: put(c,rec(i,[res(0x10,std(6))]))
        if i<4: put(40+i,R[i])
    return bytes(img),R,indx(4,e2)
v,R,ix=vol()
w('ntfs files.bin',v)
w('ntfs files.entry.bin',R[8]+R[9]+R[10]+R[11])
w('ntfs files.sparse.bin',R[11])
w('ntfs files.folder.bin',R[10])
w('ntfs files.block.bin',ix)
# the size of a directory block makes no sense
b=r('ntfs files')
b[68]=0xC0
w('ntfs files.blocksize.bin',b)
