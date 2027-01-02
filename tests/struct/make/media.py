# Tiny Hexer - sample pictures, sounds and films for the structure scripts
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import math
import os
import random
import struct
import zlib
from PIL import Image
from common import P, r, w

# png
c=lambda t,d:P('>I',len(d))+t+d+P('>I',zlib.crc32(t+d))
# the icon of the program on white
icon=Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','src','res','tinyhexer.ico'))
icon.size=(128,128)
icon=Image.alpha_composite(Image.new('RGBA',icon.size,(255,255,255,255)),icon.convert('RGBA')).convert('RGB').tobytes()
w('png.bin',b'\x89PNG\r\n\x1a\n'+c(b'IHDR',P('>IIBBBBB',128,128,8,2,0,0,0))+c(b'pHYs',P('>IIB',3780,3780,1))+
    c(b'gAMA',P('>I',45455))+c(b'tIME',P('>H5B',2027,1,1,12,0,0))+
    c(b'tEXt',b'Comment\0LBHNE RYVFG RAVAT GBGVA LURKR EKKKK')+
    c(b'IDAT',zlib.compress(b''.join(b'\0'+icon[y*384:y*384+384] for y in range(128)),9))+c(b'IEND',b'')+b'rest')
# jpeg, progressive like: two scans, stuffed ff, restart marker
s=lambda m,d:b'\xff'+bytes([m])+P('>H',len(d)+2)+d
j=b'\xff\xd8'+s(0xe0,b'JFIF\0\1\2\1'+P('>HH',96,96)+b'\0\0')+s(0xe1,b'Exif\0\0MM\0*\0\0\0\x08\0\0')+s(0xfe,
    b'a comment')+s(0xdb,b'\0'+b'\1'*64)+s(0xc2,P('>BHHB',8,16,24,1)+b'\1\x11\0')+s(0xdd,P('>H',4))
j+=s(0xc4,b'\0'+bytes(16))+s(0xda,b'\1\1\0\0\0\1')+b'\x12\xff\0\x34'*5+b'\xff\xd0'+b'\x55'*9+b'\xff'+s(0xc4,b'\1'+
    bytes(16))+s(0xda,b'\1\1\0\1\5\1')+b'\x77'*20+b'\xff\xd9'+b'tail'
w('jpeg.bin',j)
# bmp
def bmp(width,height,bits,pal,rows):
    off=54+len(pal)
    return b'BM'+P('<IHHI',off+len(rows),0,0,off)+P('<IiiHHIIiiII',40,width,height,1,bits,0,len(rows),2835,2835,
        len(pal)//4,0)+pal+rows
w('bmp.bin',bmp(10,2,1,bytes([0x10,0x20,0x30,0,0xF0,0xE0,0xD0,0]),bytes([0xAA,0x80,0,0,0x55,0x40,0,0])))
px=bytes([1,2,3,4,5,6,0,0,7,8,9,10,11,12,0,0])
w('bmp.true color.bin',bmp(2,2,24,b'',px))
w('bmp.top down.bin',bmp(2,-2,24,b'',px))
w('bmp.short.bin',r('bmp.true color')[:40])
# gif
g=b'GIF89a'+P('<HHBBB',2,2,0x80,0,0)+b'\0\0\0\xff\xff\xff'+b'\x21\xff\x0bNETSCAPE2.0\x03\1\0\0\0'+b'\x21\xfe\x09a comment\0'+b'\x21\xf9\4\1'+P('<H',10)+b'\0\0'+b'\x2c'+P('<HHHHB',0,0,2,2,0)+b'\2\2\x44\x0a\0'+b'\x2c'+P('<HHHHB',0,0,2,2,0x80)+b'\xff\0\0\0\xff\0'+b'\2\2\x44\x0a\0;rest'
w('gif.bin',g)
# riff
c=lambda t,d:t+P('<I',len(d))+d+(b'\0' if len(d)%2 else b'')
ext=P('<HHIIHHHHI',0xfffe,2,44100,176400,4,16,22,16,3)+bytes.fromhex('0100000000001000800000aa00389b71')
b=b'WAVE'+c(b'fmt ',ext)+c(b'fact',P('<I',4))+c(b'LIST',b'INFO'+c(b'INAM',b'Title\0')+c(b'IART',b'Me\0'))+c(b'data',
    bytes(range(16)))
w('riff.bin',b'RIFF'+P('<I',len(b))+b)
b=b'WAVE'+b'fmt '+P('>I',16)+P('>HHIIHH',1,1,8000,8000,1,8)+b'data'+P('>I',100)+b'\x80'*4
w('riff.big endian.bin',b'RIFX'+P('>I',len(b)+96)+b)
# wav: a bad short wave signal: a tone that wanders around 650 Hz and fades
# a little, with noise, 16 bits, 8000 Hz
RATE=8000
UNIT=RATE*1200//22//1000
# tone on or off, one bit for each unit
keys=[int(x) for x in format(0x38A3A3AEE02A88EAE22E80,'091b')]
noise=random.Random(1)
b=b''
phase=level=hiss=drift=0.0
for i in range(len(keys)*UNIT):
    t=i/RATE
    drift+=noise.uniform(-0.25,0.25)-drift/4000
    phase+=2*math.pi*(650+9*math.sin(2*math.pi*0.37*t)+4*math.sin(2*math.pi*2.9*t)+drift)/RATE
    # soft edges, no clicks
    level+=(keys[i//UNIT]-level)/24
    hiss+=(noise.uniform(-9000,9000)-hiss)*0.45
    fade=0.85+0.15*math.sin(2*math.pi*0.23*t+1)
    b+=P('<h',round(11000*level*fade*math.sin(phase)+hiss))
b=b'WAVE'+c(b'fmt ',P('<HHIIHH',1,1,8000,16000,2,16))+c(b'data',b)
w('riff.wav.bin',b'RIFF'+P('<I',len(b))+b)
# ico and cur
dib=P('<IiiHHIIiiII',40,2,4,1,32,0,0,0,0,0,0)+bytes(16)+bytes(8)
png=b'\x89PNG\r\n\x1a\n'+bytes(24)
w('ico.bin',P('<HHH',0,1,2)+P('<BBBBHHII',2,2,0,0,1,32,len(dib),38)+
    P('<BBBBHHII',0,0,0,0,1,32,len(png),38+len(dib))+dib+png)
w('ico.cursor.bin',P('<HHH',0,2,1)+P('<BBBBHHII',2,2,0,0,1,1,len(dib),22)+dib)
# mp3
s7=lambda n:bytes([(n>>21)&127,(n>>14)&127,(n>>7)&127,n&127])
fr=lambda i,d:i+P('>IH',len(d),0)+d
t=fr(b'TIT2',b'\0Title')+fr(b'TPE1',b'\1\xff\xfe'+'Näme'.encode('utf-16le'))+fr(b'APIC',b'\0image/png\0\3\0'+
    bytes(4))+bytes(16)
f=b'\xff\xfb\x90\x00'
f=f+bytes(32)+b'Info'+P('>II',1,2)+bytes(417-48)
v1=b'TAG'+b'Title'.ljust(30,b'\0')+b'Artist'.ljust(30,b'\0')+b'Album'.ljust(30,b'\0')+b'2023'+bytes(30)+b'\x11'
w('mp3.bin',b'ID3\3\0\0'+s7(len(t))+t+f+f+v1)
# mp4
bx=lambda t,d:P('>I',len(d)+8)+t+d
mvhd=bx(b'mvhd',P('>IIIII',0,3782764800,3782764800,1000,2500)+bytes(80))
tkhd=bx(b'tkhd',P('>IIIII',7,0,0,1,0)+bytes(56)+P('>II',640<<16,360<<16))
hd=bx(b'hdlr',P('>II',0,0)+b'vide'+bytes(12)+b'Video\0')
mdhd=bx(b'mdhd',P('>B3xQQIQHH',1,0,0,90000,225000,0x55c4,0))
stsd=bx(b'stsd',P('>II',0,1)+bx(b'avc1',bytes(8)))
moov=bx(b'moov',mvhd+bx(b'trak',tkhd+bx(b'mdia',mdhd+hd+bx(b'minf',bx(b'stbl',stsd)))))
w('mp4.bin',bx(b'ftyp',b'isom'+P('>I',512)+b'isommp42')+moov+P('>I',1)+b'mdat'+P('>Q',24)+bytes(8)+P('>I',0)+
    b'free'+bytes(4))
# a size near 2^63
w('mp4.huge.bin',P('>I4sIIII',24,b'ftyp',0x69736f6d,0,0,0)+P('>I4sQ',1,b'mvhd',2**63-20)+bytes(60))
# mp3 with text in several encodings
f=fr(b'TIT2',b'\3'+'Größe €'.encode())+fr(b'TPE1',b'\1\xfe\xff'+'Künstler'.encode('utf-16-be'))+fr(b'TALB',b'\2'+
    'Альбом'.encode('utf-16-be'))+fr(b'TCOM',b'\1\xff\xfe'+'東京'.encode('utf-16-le'))
f+=fr(b'TIT3',b'\3'+('a'*199+'ü'*10).encode())+fr(b'TYER',b'\0'+'März'.encode('cp1252'))
n=len(f)
w('mp3.text.bin',b'ID3\3\0\0'+bytes([(n>>21)&127,(n>>14)&127,(n>>7)&127,n&127])+f)
# tiff and exif
def ifds(e,ds):
    # ds: list of (name, entries, nextname); values bytes or ref name
    pos={}
    o=8
    out=b''
    for n,es,nx in ds: pos[n]=o; o+=2+12*len(es)+4
    data=b''
    body=b''
    for n,es,nx in ds:
        body+=P(e+'H',len(es))
        for tag,ty,cnt,val in es:
            if isinstance(val,str): val=P(e+'I',pos[val])
            if len(val)<=4: v=val.ljust(4,b'\0')
            else: v=P(e+'I',o+len(data)); data+=val+(b'\0' if len(val)%2 else b'')
            body+=P(e+'HHI',tag,ty,cnt)+v
        body+=P(e+'I',pos[nx] if nx else 0)
    return (b'II' if e=='<' else b'MM')+P(e+'HI',42,8)+body+data
def R(e,*a): return b''.join(P(e+'II',*x) for x in a)
def T(t,s): s=s.encode('latin1')+b'\0'; return (t,2,len(s),s)
e='<'
w('tiff.bin',ifds(e,[('a',[(0x100,4,1,P('<I',2)),(0x101,3,1,P('<H',2)),(0x102,3,3,P('<HHH',8,8,8)),
    (0x103,3,1,P('<H',1)),(0x111,4,2,P('<II',8,8)),(0x11A,5,1,R(e,(72,1))),(0x9999,1,6,b'abcdef')],'b'),
    ('b',[(0xFE,4,1,P('<I',1)),(0x100,3,1,P('<H',1))],None)]))
e='>'
x=ifds(e,[('a',[T(0x10F,'Maker'),T(0x110,'M1'),(0x112,3,1,P('>H',6)),T(0x132,'2023:11:14 22:13:20'),
    (0x8769,4,1,'x'),(0x8825,4,1,'g')],None),
 ('x',[(0x829A,5,1,R(e,(1,250))),(0x9000,7,4,b'0232'),(0x9204,10,1,P('>ii',-1,3)),(0x927C,7,8,b'whatever'),
     (0xA005,4,1,'i')],None),
 ('g',[(0,1,4,b'\2\3\0\0'),(1,2,2,b'N\0'),(2,5,3,R(e,(1,1),(30,1),(0,1)))],None),('i',[(1,2,4,b'R98\0')],None)])
seg=b'Exif\0\0'+x
w('jpeg.exif.bin',b'\xff\xd8\xff\xe1'+P('>H',len(seg)+2)+seg+b'\xff\xd9')
