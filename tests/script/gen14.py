# Tiny Hexer - test data for a probe
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

import sys
P=sys.argv[1]
data=b"ababX aab abbbab acb abcd zzz Hello hELLO world\x00\x01\x02\xff\xfe -az]q [x] w.W\r\nend "+bytes(range(256))+b" tail"
open(P+r"\src14.bin","wb").write(data)
pats=[("a*b+",0),("ab+",0),("a+b",0),("(ab)+",0),("a|ab",0),("ab|a",0),("x?b+",0),("a*b*",0),("b*a*b",0),
("[^a]b",0),("[^w]",0),(".",0),("q.",0),("\\x00",0),("\\xFF.",0),("[a-c]+",0),("h.llo",0),("hello",1),("HELLO",0),
("^ab",0),("ab$",0),("?a+",0),("?ab+",0),("a(b|c)*d",0),("\\d+",0),("\\w+",0),("\\b",0),("\\n",0),("[a\\-c]+",0),
("[-a]+",0),("[]a]+",0),("zz+",0),("[^a-z ]+",0),("w.w",1),("[w]",1),("[^w]x",1),("e(n|l)+d",0),("o(r|l)+d",0),
("(a|b)*c",0),("a**",0),("a?+b",0),("(a)*b+a",0),("ab*a",0),("z*",0),("(ab|a)b",0),("(a|ab)c",0),("[x]]",0),("a\\",0),("+a",0),("(*a)",0),("a(",0),("a)",0)]
HEAD=["= Tiny Hexer script probe, copyright (C) 2001-2027 Markus Stephany",
"= This Source Code Form is subject to the terms of the Mozilla Public",
"= License, v. 2.0. If a copy of the MPL was not distributed with this",
"= file, You can obtain one at https://mozilla.org/MPL/2.0/.",""]
L=["var o file","var ed file","var s longword","var c longword",
"o = fileopen(envparse('%TH_OUT%'),'c')",
"!CMD.FileOpen envparse('%PROBE_DIR%')+'\\src14.bin'",
"ed = fileopen('::editor','w')"]
for i,(p,ic) in enumerate(pats):
    L+= [f"errorhandler e{i}",
         "filesetprop ed 'SelCount' 0","filesetprop ed 'SelStart' 0",
         f"!CMD.EditFindReplace '{p}', {ic}, 2",
         "s = filegetprop(ed,'SelStart')","c = filegetprop(ed,'SelCount')",
         f"fileWrite o, '{i} '+dec(s)+' '+dec(c)+\"\\r\\n\"",
         f"goto n{i}", f"@@e{i}", f"fileWrite o, '{i} ERR '+dec(errornumber)+' '+errormessage+\"\\r\\n\"", f"@@n{i}"]
L+=["fileclose ed","fileWrite o, \"END\\r\\n\"","fileclose o"]
open(P+r"\probe14.ths","w",newline="\r\n").write("\n".join(HEAD+L)+"\n")
open(P+r"\pats14.txt","w").write("\n".join(f"{i} {ic} {p}" for i,(p,ic) in enumerate(pats)))
