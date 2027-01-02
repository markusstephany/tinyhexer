# Tiny Hexer - test data for the error probe
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# Makes probe_err.ths: run time errors that a script catches with ERRORHANDLER
# (of files, editors, conversions and windows). Each probe writes
# "<name> OK" or "<name> ERR <number> L<line> <text>" to %TH_OUT%.
# Data: err_a.bin (ABCD), err_b.bin (ABC) in the folder %PROBE_DIR%.
# Usage: python -I gen_err.py <target folder>
# Left out, because ERRORHANDLER does not catch them (a message box comes):
# floating point division by zero, compile errors (syntax, missing ENDIF ...).
import os, sys

Z = sys.argv[1]
open(os.path.join(Z, 'err_a.bin'), 'wb').write(b'ABCD')
open(os.path.join(Z, 'err_b.bin'), 'wb').write(b'ABC')

PD = "envparse('%PROBE_DIR%')"
R = {
    'r01_open_missing': ["f = fileopen('C:\\__gibtsnicht__\\x.bin','r')"],
    'r02_bad_mode': [f"f = fileopen({PD}+'\\err_a.bin','q')"],
    'r03_unknown_prop': ["x = filegetprop(o, 'Gibtsnicht')"],
    'r04_read_closed': [f"f = fileopen({PD}+'\\err_a.bin','r')", "fileclose f", "fileread f, t, 1"],
    'r05_write_readonly': [f"f = fileopen({PD}+'\\err_a.bin','r')", "filewrite f, 'x'"],
    'r06_delete_missing': ["filedelete 'C:\\__gibtsnicht__\\x.bin'"],
    'r07_read_too_much': [f"f = fileopen({PD}+'\\err_a.bin','r')", "fileread f, t, 1000"],
    'r08_seek_closed': [f"f = fileopen({PD}+'\\err_a.bin','r')", "fileclose f", "fileseek f, 0"],
    'r09_char_empty': ["c = char('')"],
    'r11_int_div0': ["x = 0", "x = 1 / x"],
    'r12_error_cmd': ["error 'Eigener Fehler'"],
    'r13_sqrt_neg': ["d = sqrt(-1.0)"],
    'r14_log0': ["d = logn(0.0)"],
    'r15_ed_selstart': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "filewrite ed, 'abcd'", "filesetprop ed 'SelStart' 100"],
    'r16_ed_selcount': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "filewrite ed, 'abcd'", "filesetprop ed 'SelCount' 100"],
    'r17_ed_bpr0': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "filesetprop ed 'BytesPerRow' 0"],
    'r18_ed_bpc3': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "filesetprop ed 'BytesPerColumn' 3"],
    'r19_ed_unknown': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "x = filegetprop(ed, 'Gibtsnicht')"],
    'r20_ed_readonly_prop': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "filesetprop ed 'FileName' 'x'"],
    'r21_hex2num': ["x = hex2num('xyz')"],
    'r22_text2data': ["t = text2data('abc', 5, 2)"],
    'r23_special_unknown': ["f = fileopen('::gibtsnicht','r')"],
    'r25_shell_missing': ["shell 'C:\\__nicht__.exe'"],
    'r26_longword_text': ["x = longword('abc')"],
    'r27_ed_bpb': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "filesetprop ed 'BytesPerBlock' 3"],
    'r28_ed_unicode_odd': [f"!CMD.FileOpen {PD}+'\\err_b.bin'", "ed = fileopen('::editor','w')", "filesetprop ed 'CharacterMode' 6"],
    'r29_filesize_closed': [f"f = fileopen({PD}+'\\err_a.bin','r')", "fileclose f", "x = filesize(f)"],
    'r30_browser_read': ["f = fileopen('::browser','r')"],
    'r31_textline': ["t = textline('a', 5)"],
    'r32_ibm': ["d = ibm4tofloat(1)"],
    'r33_chr_big': ["c = char(300)"],
    'r34_round_big': ["x = round(1.0e30)"],
    'r35_filewrite_closed': [f"f = fileopen({PD}+'\\err_a.bin','r')", "fileclose f", "filewrite f, 'x'"],
    'r36_ed_fixedsize': ["!CMD.FileNew", "ed = fileopen('::editor','w')", "filesetprop ed 'FixedSize' 1", "filewrite ed, 'abcd'"],
    'r37_clipboard_fmt': ["f = fileopen('::clipboard','r')", "filesetprop f 'Clipboard' 99999"],
}
L = ["= Tiny Hexer script probe, copyright (C) 2001-2027 Markus Stephany",
     "= This Source Code Form is subject to the terms of the Mozilla Public",
     "= License, v. 2.0. If a copy of the MPL was not distributed with this",
     "= file, You can obtain one at https://mozilla.org/MPL/2.0/.", "",
     "var o file", "var f file", "var ed file", "var x longword", "var t text", "var c char",
     "var d double",
     "o = fileopen(envparse('%TH_OUT%'),'c')"]
# the text of windows at the end depends on its language
M = {'r25_shell_missing': "textcopy(errormessage,1,textpos('exe:',errormessage)+3)"}
for n, b in R.items():
    L += [f"errorhandler e_{n}"] + b + [
        f"fileWrite o, '{n} OK'+\"\\r\\n\"",
        f"goto n_{n}", f"@@e_{n}",
        f"fileWrite o, '{n} ERR '+dec(errornumber)+' L'+dec(errorline)+' '+{M.get(n, 'errormessage')}+\"\\r\\n\"",
        f"@@n_{n}"]
L += ["fileWrite o, \"END\\r\\n\"", "fileclose o"]
open(os.path.join(Z, 'probe_err.ths'), 'w', encoding='cp1252', newline='\r\n').write('\n'.join(L) + '\n')
print(len(R), 'cases')
