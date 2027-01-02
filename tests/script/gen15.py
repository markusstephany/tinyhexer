# Tiny Hexer - test data for a probe
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import sys
P=sys.argv[1]
ansi="Größe GRÖSSE größe Äpfel ".encode('cp1252')
le="Hallo Welt ÄÖ äö 2024 ".encode('utf-16-le')
be="Abc123 xyz ".encode('utf-16-be')
eb="HELLO world 123 ".encode('cp037')
data=ansi+b"\x00"*(len(ansi)%2)+le+be+eb+b"aabXaab"
data+=b"\x00"*(len(data)%2)
open(P+r"\src15.bin","wb").write(data)
blocks=[(1,[("gr[öÖ]ße",1),("GRÖSSE",1),("größe",0),("[^a-z ]+",0),("ö",1),("Ä",1),("\\xC4p",0),(".r",0)]),
(6,[("welt",1),("H.llo",0),("[A-Z]+",0),("\\x41",0),("Ä",0),("ä",1),("[^a]",0),("l+o",0),("\\d+",0),("[ä]",1),("W\\w+",0),("^Gr",0)]),
(7,[("abc",1),("\\d+",0),("c1",0),("[x-z]+",0),("[^A]",0)]),
(5,[("hello",1),("world",0),("\\d+",0),("[a-z]+",0),("\\xC8",0),("L+",0),("[^ ]+",0),(".o",0)]),
(1,[("a+b",0),("?a+b",0)])]
HEAD=["= Tiny Hexer script probe, copyright (C) 2001-2027 Markus Stephany",
"= This Source Code Form is subject to the terms of the Mozilla Public",
"= License, v. 2.0. If a copy of the MPL was not distributed with this",
"= file, You can obtain one at https://mozilla.org/MPL/2.0/.",""]
L=["var o file","var ed file","var s longword","var c longword","var t text",
"o = fileopen(envparse('%TH_OUT%'),'c')",
"!CMD.FileOpen envparse('%PROBE_DIR%')+'\\src15.bin'",
"ed = fileopen('::editor','w')"]
pats=[]
k=0
for mode,pl in blocks:
    L.append(f"filesetprop ed 'CharacterMode' {mode}")
    for p,ic in pl:
        i=k;k+=1;pats.append(f"{i} m{mode} ic{ic} {p}")
        L+= [f"errorhandler e{i}","filesetprop ed 'SelCount' 0","filesetprop ed 'SelStart' 0",
             f"!CMD.EditFindReplace '{p}', {ic}, 2"+("" if mode==1 else f", , , , , {mode}"),
             "s = filegetprop(ed,'SelStart')","c = filegetprop(ed,'SelCount')",
             f"fileWrite o, '{i} '+dec(s)+' '+dec(c)+\"\\r\\n\"",
             f"goto n{i}", f"@@e{i}", f"fileWrite o, '{i} ERR '+dec(errornumber)+' '+errormessage+\"\\r\\n\"", f"@@n{i}"]
# find next
i=k;k+=1;pats.append(f"{i} next a+b")
L+=[f"errorhandler e{i}","filesetprop ed 'SelCount' 0","filesetprop ed 'SelStart' 0",
"!CMD.EditFindReplace 'a+b', 0, 2","!CMD.EditFindNext",
"s = filegetprop(ed,'SelStart')","c = filegetprop(ed,'SelCount')",
f"fileWrite o, '{i} '+dec(s)+' '+dec(c)+\"\\r\\n\"",f"goto n{i}",f"@@e{i}",f"fileWrite o, '{i} ERR '+dec(errornumber)+' '+errormessage+\"\\r\\n\"",f"@@n{i}"]
# replace and replace all
i=k;k+=1;pats.append(f"{i} replace")
L+=[f"errorhandler e{i}","filesetprop ed 'SelCount' 0","filesetprop ed 'SelStart' 0",
"!CMD.EditFindReplace 'X', 0, 2, '', '-', 1, 0",
"!CMD.EditFindReplace 'a+b', 0, 2, '', 'Q', 1, 1",
"s = filegetprop(ed,'SelStart')","c = filegetprop(ed,'SelCount')",
f"fileWrite o, '{i} '+dec(s)+' '+dec(c)+\"\\r\\n\"",f"goto n{i}",f"@@e{i}",f"fileWrite o, '{i} ERR '+dec(errornumber)+' '+errormessage+\"\\r\\n\"",f"@@n{i}",
"!CMD.FileSave"]
L+=["fileclose ed",
"ed = fileopen('::current','r')","fileread ed, t, filesize(ed)","fileclose ed","fileWrite o, bin2hex(t)+\"\\r\\n\"",
"fileWrite o, \"END\\r\\n\"","fileclose o"]
open(P+r"\probe15.ths","w",newline="\r\n",encoding="cp1252").write("\n".join(HEAD+L)+"\n")
open(P+r"\pats15.txt","w",encoding="utf-8").write("\n".join(pats))
