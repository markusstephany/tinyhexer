(*
  Tiny Hexer - keyboard mapping of the editors
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uKeyMap;

{$mode delphi}

interface

uses
  Classes;

type
  // one key: the character typed and the one the editor gets instead of it
  TKeyMapEntry = packed record
    InCharField: Word; // 0: hexadecimal field, 1: character field
    KeyFrom, KeyTo: WideChar;
  end;
  TKeyMap = array of TKeyMapEntry;

// adds a key. a key that maps to itself is left out
procedure AddMappedKey(var Map: TKeyMap; const InCharField: Boolean;
  const KeyFrom, KeyTo: WideChar);
// the character for a typed one, the same one if it is not mapped. the last
// entry of a key counts
function MapKey(const Map: TKeyMap; const InCharField: Boolean;
  const Key: WideChar): WideChar;

// the stored form: the entries one after another. until 1.9 this was a table
// with a byte of the ansi code page for each of the 256 bytes in both fields
// (512 bytes, no multiple of an entry), it is converted. ACodePage is for the
// tests, 0 (CP_ACP) is the ansi code page
procedure ReadKeyMap(Stream: TStream; out Map: TKeyMap;
  const ACodePage: Cardinal = 0);
procedure WriteKeyMap(Stream: TStream; const Map: TKeyMap);

// a key as shown in the options: the character, or its code if it has no
// visible one
function KeyToText(const Key: WideChar): string;
// and back, False if this is no single character and no number (or only the
// beginning of one). an empty text is #0 (key does nothing)
function TextToKey(const Text: string; out Key: WideChar): Boolean;

implementation

uses
  Windows, SysUtils, THAnsiText;

type
  TOldKeyMap = array[Boolean, Byte] of Byte;

procedure AddMappedKey(var Map: TKeyMap; const InCharField: Boolean;
  const KeyFrom, KeyTo: WideChar);
begin
  if KeyFrom = KeyTo then
    Exit;
  SetLength(Map, Length(Map) + 1);
  Map[High(Map)].InCharField := Ord(InCharField);
  Map[High(Map)].KeyFrom := KeyFrom;
  Map[High(Map)].KeyTo := KeyTo;
end;

function MapKey(const Map: TKeyMap; const InCharField: Boolean;
  const Key: WideChar): WideChar;
var
  i: Integer;
begin
  for i := High(Map) downto 0 do
    if (Map[i].KeyFrom = Key) and (Map[i].InCharField = Ord(InCharField)) then
      Exit(Map[i].KeyTo);
  Result := Key;
end;

procedure ReadKeyMap(Stream: TStream; out Map: TKeyMap; const ACodePage: Cardinal);
var
  Old: TOldKeyMap;
  n: Int64;
  f: Boolean;
  b: Byte;
begin
  Map := nil;
  n := Stream.Size - Stream.Position;
  if n = SizeOf(Old) then
  begin
    Stream.ReadBuffer(Old, SizeOf(Old));
    for f := False to True do
      for b := 0 to 255 do
        if Old[f, b] <> b then
          AddMappedKey(Map, f, WideChar(AnsiByteToTypedChar(b, True, ACodePage)),
            WideChar(AnsiByteToTypedChar(Old[f, b], True, ACodePage)));
  end
  else if (n > 0) and (n mod SizeOf(TKeyMapEntry) = 0) then
  begin
    SetLength(Map, n div SizeOf(TKeyMapEntry));
    Stream.ReadBuffer(Map[0], n);
  end;
end;

procedure WriteKeyMap(Stream: TStream; const Map: TKeyMap);
begin
  if Map <> nil then
    Stream.WriteBuffer(Map[0], Length(Map) * SizeOf(TKeyMapEntry));
end;

function KeyToText(const Key: WideChar): string;
var
  t: Word;
begin
  t := 0;
  if (Ord(Key) <> 0) and ((Ord(Key) < $D800) or (Ord(Key) > $F8FF)) and
    GetStringTypeW(CT_CTYPE1, LPCWSTR(@Key), 1, LPWORD(@t)) and (t <> 0) and
    (t and (C1_CNTRL or C1_SPACE or C1_BLANK) = 0) then
    Result := UTF8Encode(UnicodeString(Key))
  else if Ord(Key) < $100 then
    Result := '0x' + IntToHex(Ord(Key), 2)
  else
    Result := '0x' + IntToHex(Ord(Key), 4);
end;

function TextToKey(const Text: string; out Key: WideChar): Boolean;
var
  s: UnicodeString;
  n: Integer;
begin
  Key := #0;
  s := UTF8Decode(Text);
  if (Length(s) > 1) and (s[1] = '0') and ((s[2] = 'x') or (s[2] = 'X')) then
  begin
    Result := TryStrToInt('$' + Trim(Copy(Text, 3, MaxInt)), n) and (n >= 0) and
      (n <= $FFFF);
    if Result then
      Key := WideChar(n);
    Exit;
  end;
  // a character beyond U+FFFF (two units) is no single key either
  Result := Length(s) <= 1;
  if Length(s) = 1 then
    Key := s[1];
end;

end.
