# Tiny Hexer - sample programs and shortcuts for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import struct
from common import P, w

# elf 64 le, and 32 be
def elf(c):
    E='<' if c==2 else '>'
    hs,ps,ss=((64,56,64) if c==2 else (52,32,40))
    A='Q' if c==2 else 'I'
    names=b'\0.text\0.bss\0.shstrtab\0'
    txt=b'\x90'*16
    to=hs+ps
    no=to+16
    so=no+len(names)
    so+=-so%8
    h=b'\x7fELF'+bytes([c,1 if c==2 else 2,1,0,0])+bytes(7)+P(E+'HHI'+A*3+'IHHHHHH',2,62 if c==2 else 20,1,0x400000+
        to,hs,so,0,hs,ps,1,ss,4,3)
    ph=P(E+'IIQQQQQQ',1,5,0,0x400000,0x400000,no,no,4096) if c==2 else P(E+'8I',1,0,0x400000,0x400000,no,no,5,4096)
    sh=lambda *a:P(E+('IIQQQQIIQQ' if c==2 else '10I'),*a)
    return (h+ph+txt+names).ljust(so,b'\0')+sh(*[0]*10)+sh(1,1,6,0x400000+to,to,16,0,0,16,0)+sh(7,8,3,0x500000,no,
        64,0,0,4,0)+sh(12,3,0,0,no,len(names),0,0,1,0)
w('elf.bin',elf(2))
w('elf.big endian.bin',elf(1))
# exe
# PE32+ dll: one section with exports and imports
va=0x1000
d=bytearray(0x400)
def put(o,b): d[o:o+len(b)]=b
R=lambda o: va+o
# exports at 0, 2 functions, base 5
put(0x40,b'demo.dll\0')
put(0x50,b'Alpha\0')
put(0x58,b'Beta\0')
put(0x60,struct.pack('<II',R(0x3F0),R(0x3F1)))
put(0x68,struct.pack('<II',R(0x50),R(0x58)))
put(0x70,struct.pack('<HH',1,0))
put(0,struct.pack('<IIHHIIIIIII',0,0,1,0,R(0x40),5,2,2,R(0x60),R(0x68),R(0x70)))
# imports at 0x100: 1 dll by name and number, 1 without the first list
put(0x180,b'kernel32.dll\0')
put(0x190,b'ws2_32.dll\0')
put(0x1A0,struct.pack('<H',7)+b'GetTickCount\0')
put(0x1C0,struct.pack('<H',0)+b'closesocket\0')
put(0x200,struct.pack('<QQQ',R(0x1A0),(1<<63)|42,0))
put(0x220,struct.pack('<QQQ',R(0x1A0),(1<<63)|42,0))
put(0x240,struct.pack('<QQ',R(0x1C0),0))
put(0x100,struct.pack('<5I',R(0x200),0,0,R(0x180),R(0x220))+struct.pack('<5I',0,0,0,R(0x190),R(0x240)))
put(0x3F0,b'\xC3\xC3')
dos=b'MZ'+b'\0'*58+struct.pack('<I',0x40)
fh=b'PE\0\0'+struct.pack('<HHIIIHH',0x8664,1,1600000000,0,0,240,0x2022)
oh=struct.pack('<HBBIIIII',0x20B,14,0,0x400,0,0,0,0x1000)+struct.pack('<QII6HIIIIHH4QII',0x180000000,0x1000,0x200,6,
    0,1,2,6,0,0,0x2000,0x200,0,3,0x160,0x100000,0x1000,0x100000,0x1000,0,16)
dirs=[(0,0)]*16
dirs[0]=(R(0),0x80)
dirs[1]=(R(0x100),0x3C)
oh+=b''.join(struct.pack('<II',*x) for x in dirs)
assert len(oh)==240
sh=b'.all\0\0\0\0'+struct.pack('<6IHHI',0x400,va,0x400,0x200,0,0,0,0,0xE0000060)
w('exe.bin',(dos+fh+oh+sh).ljust(0x200,b'\0')+bytes(d))
w('exe.dos.bin',b'MZ'+bytes(126))
# mach-o
def macho(be,wide,cpu,sub,ftype):
    E='>' if be else '<'
    A='Q' if wide else 'I'
    P=lambda f,*a: struct.pack(E+f,*a)
    s16=lambda s: s.encode().ljust(16,b'\0')
    cmds=[]
    def cmd(c,body,al=8 if wide else 4):
        body+=b'\0'*(-len(body)%al)
        cmds.append(P('II',c,8+len(body))+body)
    seg=0x19 if wide else 1
    code=bytes(range(64))
    hs=32 if wide else 28
    def segc(name,va,vs,fo,fs,mx,ini,secs):
        b=s16(name)+P(A*4,va,vs,fo,fs)+P('IIII',mx,ini,len(secs),0)
        for (sn,ad,sz,of,al,fl) in secs:
            b+=s16(sn)+s16(name)+P(A*2,ad,sz)+P('7I',of,al,0,0,fl,0,0)+(P('I',0) if wide else b'')
        cmd(seg,b)
    B=0x100000000 if wide else 0x1000
    if ftype==2: segc('__PAGEZERO',0,B,0,0,0,0,[])
    segc('__TEXT',B,4096,0,1600,7,5,[('__text',B+1536,64,1536,4,0x80000400)])
    segc('__DATA',B+4096,4096,0,0,7,3,[('__bss',B+4096,32,0,3,1)])
    segc('__LINKEDIT',B+8192,4096,1600,60,7,1,[])
    cmd(2,P('IIII',1600,1,1632,20))
    if ftype==2:
        cmd(0xE,P('I',12)+b'/usr/lib/dyld\0')
        cmd(0x80000028 if wide else 5,P('QQ',1536,0) if wide else P('II',1,2)+b'\0'*8)
    else:
        cmd(0xD,P('IIII',24,1,0x10203,0x10000)+b'@rpath/libdemo.dylib\0')
    cmd(0x1B,bytes(range(0x10,0x20)))
    if wide: cmd(0x32,P('IIII',1,0xB0000,0xD0100,0))
    else: cmd(0x24,P('II',0xA0400,0xA0500))
    cmd(0xC,P('IIII',24,2,0x5270001,0x10000)+b'/usr/lib/libSystem.B.dylib\0')
    cmd(0x8000001C,P('I',12)+b'@executable_path/../Frameworks\0')
    cmd(0x26,P('II',1656,4))
    cmd(0x77,b'\1\2\3\4\5\6\7\x08')
    c=b''.join(cmds)
    magic=0xFEEDFACF if wide else 0xFEEDFACE
    f=P('7I',magic,cpu,sub,ftype,len(cmds),len(c),0x200085)+(P('I',0) if wide else b'')+c
    assert len(f)<=1536,len(f)
    f=f.ljust(1536,b'\0')+code+(P('IBBHQ',2,15,1,0,B+1536) if wide else P('IBBHI',2,15,1,0,B+1536)).ljust(32,
        b'\0')+b'\0\0_main\0'.ljust(24,b'\0')+b'\x80\x0c\0\0'
    return f
a=macho(0,1,0x0100000C,0,2)
x=macho(0,1,0x01000007,3,2)
p=macho(1,0,18,0,6)
w('mach-o.bin',a)
w('mach-o.big endian.bin',p)
o1=128
o2=o1+len(p)
o2+=-o2%64
u=struct.pack('>II',0xCAFEBABE,2)+struct.pack('>5I',18,0,o1,len(p),2)+struct.pack('>5I',0x01000007,3,o2,len(x),6)
u=u.ljust(o1,b'\0')+p
u=u.ljust(o2,b'\0')+x
w('mach-o.universal.bin',u)
# java class
B=lambda f,*a: struct.pack('>'+f,*a)
pool=[]
n=1
def add(b,two=0):
    global n
    pool.append(b)
    r=n
    n+=1+two
    return r
utf=lambda s: add(B('BH',1,len(s.encode()))+s.encode())
cl=lambda s: add(B('BH',7,utf(s)))
nt=lambda a,b: add(B('BHH',12,utf(a),utf(b)))
this=cl('demo/Hello')
sup=cl('java/lang/Object')
it=cl('java/lang/Runnable')
init=add(B('BHH',10,sup,nt('<init>','()V')))
out=add(B('BHH',9,cl('java/lang/System'),nt('out','Ljava/io/PrintStream;')))
txt=add(B('BH',8,utf('Hallo Wörld')))
pr=add(B('BHH',10,cl('java/io/PrintStream'),nt('println','(Ljava/lang/String;)V')))
ci=add(B('Bi',3,-42))
cf=add(B('Bf',4,1.5))
clg=add(B('Bq',5,1<<40),1)
cd=add(B('Bd',6,0.25),1)
imr=add(B('BHH',11,it,nt('run','()V')))
mh=add(B('BBH',15,6,pr))
mt=add(B('BH',16,utf('()V')))
idy=add(B('BHH',18,0,nt('call','()Ljava/lang/Runnable;')))
code=utf('Code')
cv=utf('ConstantValue')
sf=utf('SourceFile')
src=utf('Hello.java')
dep=utf('Deprecated')
def attr(name,b): return B('HI',name,len(b))+b
def meth(fl,name,typ,stack,loc,c):
    b=B('HHI',stack,loc,len(c))+c+B('HH',0,0)
    return B('HHHH',fl,name,typ,1)+attr(code,b)
f1=B('HHHH',0x1A,utf('MAX'),utf('I'),1)+attr(cv,B('H',ci))
f2=B('HHHH',0x82,utf('cache'),utf('J'),0)
m=[meth(1,utf('<init>'),utf('()V'),1,1,b'\x2a\xb7'+B('H',init)+b'\xb1'),
   meth(0x21,utf('run'),utf('()V'),2,1,b'\xb2'+B('H',out)+b'\x12'+bytes([txt])+b'\xb6'+B('H',pr)+b'\xb1'),
   B('HHHH',0x501,utf('todo'),utf('()I'),0)]
b=B('IHHH',0xCAFEBABE,0,61,n)+b''.join(pool)+B('HHHHH',0x21|0x400,this,sup,1,it)+B('H',2)+f1+f2+B('H',
    len(m))+b''.join(m)+B('H',2)+attr(sf,B('H',src))+attr(dep,b'')
w('java.bin',b)
# shortcut: header, local volume, unicode strings
def ft(d): return struct.pack('<Q',d)
hdr=struct.pack('<I',0x4c)+bytes.fromhex('0114020000000000c000000000000046')
flags=2|4|8|0x10|0x20|0x80
hdr+=struct.pack('<II',flags,0x20)
hdr+=ft(125911584000000000)+ft(133536384000000000)+ft(116444736000000000)
hdr+=struct.pack('<IIII',1234,0,1,0)+bytes(8)
assert len(hdr)==0x4c
lab=b'TESTDISK\0'
vol=struct.pack('<IIII',16+len(lab),3,0x12345678,16)+lab
base=b'C:\\Test\\sample.txt\0'
suf=b'\0'
o1=0x1c
o2=o1+len(vol)
o3=o2+len(base)
info=struct.pack('<IIIIIII',o3+len(suf),0x1c,1,o1,o2,0,o3)+vol+base+suf
u=lambda s: struct.pack('<H',len(s))+s.encode('utf-16-le')
data=hdr+info+u('A sample')+u('.\\sample.txt')+u('C:\\Test')+u('/a')+bytes(4)
w('windows shortcut.bin',data)
