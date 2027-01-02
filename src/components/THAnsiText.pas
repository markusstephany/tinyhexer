{ Tiny Hexer - bytes of the ansi code page and texts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/. }

{ The data are bytes, the texts of the program are utf-8. The "windows" character set of the
  data (the translation tkAsIs) is the ansi code page. One place for the conversions between
  them and for the case of such bytes (only Windows is used). string is utf-8 in
  the program. }
unit THAnsiText;

{$mode delphi}

interface

type
  TTypedCharCodes = array of Word;

// bytes of the ansi code page -> unicode, '' if windows cannot convert them
function AnsiBytesToWide(const S: RawByteString; const ACodePage: Cardinal = 0): UnicodeString;
// unicode -> bytes of the ansi code page, '?' for a character without (also for a
// surrogate without its partner). ACodePage is for the tests, 0 (CP_ACP) is the ansi
// code page, which may be utf-8 as well (an option of windows)
function WideToAnsiBytes(const W: UnicodeString;
  const ACodePage: Cardinal = 0 {CP_ACP}): string;
// a file name -> at most MaxBytes bytes of the ansi code page, '_' for a character
// without, never cut within a character
function WideToAnsiFileName(W: UnicodeString; const MaxBytes: Integer;
  const ACodePage: Cardinal = 0 {CP_ACP}): RawByteString;
// bytes of the ansi code page -> text (utf-8)
function AnsiBytesToText(const S: RawByteString): string;
// text (utf-8) -> bytes of the ansi code page, '?' for a character without
function TextToAnsiBytes(const S: string): string;
// one byte of the ansi code page as unicode character (the byte value itself below 128
// or when windows cannot convert it, e.g. a lead byte of a double byte code page).
// ACodePage 0 (CP_ACP) is the ansi code page, 1 (CP_OEMCP) the one of dos
function AnsiByteToWide(const C: AnsiChar; const ACodePage: Cardinal = 0): WideChar;
// one character as byte of the ansi code page, False (and 0) if it has no ansi form
function WideCharToAnsiByte(const AChar: WideChar; out AByte: Byte): Boolean;
// the character code the editor gets for a key that stands for one byte (key map),
// see TypedCharToAnsiByte for the way back. below $80 the byte; in the utf-16 view
// the character of the byte; else the character only if it is beyond U+00FF and
// gives the same byte again, otherwise the raw byte (in code pages such as 1255 or
// 1257 the character of some bytes is another code below 256). ACodePage is for
// the tests, 0 (CP_ACP) is the ansi code page
function AnsiByteToTypedChar(const AByte: Byte; const AUtf16: Boolean;
  const ACodePage: Cardinal = 0 {CP_ACP}): Word;
// the byte of the ansi code page a typed character code gives: a code below
// 256 is the raw byte, any other one the byte of the character (with best fit),
// False if there is none
function TypedCharToAnsiByte(const ACode: Word; out AByte: Byte;
  const ACodePage: Cardinal = 0 {CP_ACP}): Boolean;

// lower and upper case of one byte in the ansi code page
function AnsiByteLower(C: AnsiChar): AnsiChar;
function AnsiByteUpper(C: AnsiChar): AnsiChar;
// lower case of bytes in place, as one buffer (a double byte code page takes lead and
// trail bytes together, so this is not the same as AnsiByteLower for each byte there)
procedure AnsiBytesLower(var S: string);

// the characters of a script text as the editor gets them when typed:
// a valid utf-8 sequence gives its character (as UTF8KeyPress does; beyond
// U+FFFF its two surrogates, as windows types them), every other byte (ascii,
// or a single \0xhh that is no utf-8) stays one character code below 256
function TextToTypedChars(const S: RawByteString): TTypedCharCodes;

implementation

uses
  Windows;

function AnsiBytesToWide(const S: RawByteString; const ACodePage: Cardinal): UnicodeString;
begin
  Result := '';
  if S = '' then
    Exit;
  SetLength(Result, Length(S));
  SetLength(Result, MultiByteToWideChar(ACodePage, 0, PAnsiChar(Pointer(S)), Length(S),
    PWideChar(Result), Length(Result)));
end;

function WideToAnsiBytes(const W: UnicodeString; const ACodePage: Cardinal): string;
begin
  Result := '';
  if W = '' then
    Exit;
  // utf-8 needs up to three bytes for one utf-16 code
  SetLength(Result, Length(W) * 3);
  SetLength(Result, WideCharToMultiByte(ACodePage, 0, PWideChar(W), Length(W),
    PAnsiChar(Pointer(Result)), Length(Result), nil, nil));
end;

// windows refuses flags and a default character for utf-8 (which needs neither)
function IsUTF8CodePage(const ACodePage: Cardinal): Boolean;
begin
  Result := (ACodePage = CP_UTF8) or ((ACodePage = CP_ACP) and (GetACP = CP_UTF8));
end;

function WideToAnsiFileName(W: UnicodeString; const MaxBytes: Integer;
  const ACodePage: Cardinal): RawByteString;
var
  Flags: DWORD;
  Def: PAnsiChar;
  Len: Integer;
begin
  Result := '';
  Flags := WC_NO_BEST_FIT_CHARS;
  Def := '_';
  if IsUTF8CodePage(ACodePage) then
  begin
    Flags := 0;
    Def := nil;
  end;
  while W <> '' do
  begin
    Len := WideCharToMultiByte(ACodePage, Flags, PWideChar(W), Length(W), nil, 0,
      Def, nil);
    if Len <= MaxBytes then
    begin
      SetLength(Result, Len);
      if Len > 0 then
        WideCharToMultiByte(ACodePage, Flags, PWideChar(W), Length(W),
          PAnsiChar(Pointer(Result)), Len, Def, nil);
      Exit;
    end;
    // both halves of a surrogate pair
    if (Length(W) > 1) and (Ord(W[Length(W)]) and $FC00 = $DC00) then
      SetLength(W, Length(W) - 2)
    else
      SetLength(W, Length(W) - 1);
  end;
end;

function AnsiBytesToText(const S: RawByteString): string;
begin
  Result := '';
  if S = '' then
    Exit;
  Result := UTF8Encode(AnsiBytesToWide(S));
end;

function TextToAnsiBytes(const S: string): string;
begin
  Result := '';
  if S = '' then
    Exit;
  Result := WideToAnsiBytes(UTF8Decode(S));
end;

function AnsiByteToWideCP(const C: AnsiChar; const ACodePage: Cardinal): WideChar;
begin
  if (C < #128) or (MultiByteToWideChar(ACodePage, 0, @C, 1, @Result, 1) <> 1) then
    Result := WideChar(Ord(C));
end;

function WideCharToAnsiByteCP(const AChar: WideChar; out AByte: Byte;
  const ACodePage: Cardinal): Boolean;
var
  LChrBuf: array[0..3] of AnsiChar;
  LBolDefault: BOOL;
begin
  // in utf-8 only ascii is one byte
  if IsUTF8CodePage(ACodePage) then
  begin
    Result := Ord(AChar) < 128;
    if Result then
      AByte := Ord(AChar)
    else
      AByte := 0;
    Exit;
  end;
  LBolDefault := False;
  Result := (WideCharToMultiByte(ACodePage, 0, @AChar, 1, @LChrBuf[0],
    SizeOf(LChrBuf), nil, @LBolDefault) = 1) and not LBolDefault;
  if Result then
    AByte := Ord(LChrBuf[0])
  else
    AByte := 0;
end;

function AnsiByteToWide(const C: AnsiChar; const ACodePage: Cardinal): WideChar;
begin
  Result := AnsiByteToWideCP(C, ACodePage);
end;

function WideCharToAnsiByte(const AChar: WideChar; out AByte: Byte): Boolean;
begin
  Result := WideCharToAnsiByteCP(AChar, AByte, CP_ACP);
end;

function AnsiByteToTypedChar(const AByte: Byte; const AUtf16: Boolean;
  const ACodePage: Cardinal): Word;
var
  w: Word;
  b: Byte;
begin
  Result := AByte;
  if AByte < $80 then
    Exit;
  w := Ord(AnsiByteToWideCP(AnsiChar(AByte), ACodePage));
  if AUtf16 or ((w >= $100) and TypedCharToAnsiByte(w, b, ACodePage) and
    (b = AByte)) then
    Result := w;
end;

function TypedCharToAnsiByte(const ACode: Word; out AByte: Byte;
  const ACodePage: Cardinal): Boolean;
begin
  if ACode < $100 then
  begin
    AByte := ACode;
    Result := True;
  end
  else
    Result := WideCharToAnsiByteCP(WideChar(ACode), AByte, ACodePage);
end;

function AnsiByteLower(C: AnsiChar): AnsiChar;
begin
  Result := C;
  CharLowerBuffA(@Result, 1);
end;

function AnsiByteUpper(C: AnsiChar): AnsiChar;
begin
  Result := C;
  CharUpperBuffA(@Result, 1);
end;

procedure AnsiBytesLower(var S: string);
begin
  if S = '' then
    Exit;
  UniqueString(S);
  CharLowerBuffA(PAnsiChar(Pointer(S)), Length(S));
end;

function TextToTypedChars(const S: RawByteString): TTypedCharCodes;
var
  i, k, n, j: Integer;
  b, lo, hi: Byte;
  cp: Cardinal;
  ok: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(S) * 2);
  k := 0;
  i := 1;
  while i <= Length(S) do
  begin
    b := Ord(S[i]);
    // length of the sequence and the range of its second byte (no overlong
    // forms, no surrogates, nothing beyond U+10FFFF)
    lo := $80;
    hi := $BF;
    case b of
      $C2..$DF: n := 2;
      $E0: begin n := 3; lo := $A0; end;
      $E1..$EC, $EE..$EF: n := 3;
      $ED: begin n := 3; hi := $9F; end;
      $F0: begin n := 4; lo := $90; end;
      $F1..$F3: n := 4;
      $F4: begin n := 4; hi := $8F; end;
    else
      n := 0;
    end;
    ok := (n > 0) and (i + n - 1 <= Length(S)) and (Ord(S[i + 1]) >= lo) and
      (Ord(S[i + 1]) <= hi);
    if ok then
      for j := i + 2 to i + n - 1 do
        if (Ord(S[j]) < $80) or (Ord(S[j]) > $BF) then
        begin
          ok := False;
          Break;
        end;
    if not ok then
    begin
      Result[k] := b;
      Inc(k);
      Inc(i);
      Continue;
    end;
    case n of
      2: cp := b and $1F;
      3: cp := b and $0F;
    else
      cp := b and $07;
    end;
    for j := i + 1 to i + n - 1 do
      cp := (cp shl 6) or (Ord(S[j]) and $3F);
    if cp <= $FFFF then
    begin
      Result[k] := cp;
      Inc(k);
    end
    else
    begin
      Dec(cp, $10000);
      Result[k] := $D800 + (cp shr 10);
      Result[k + 1] := $DC00 + (cp and $3FF);
      Inc(k, 2);
    end;
    Inc(i, n);
  end;
  SetLength(Result, k);
end;

end.
