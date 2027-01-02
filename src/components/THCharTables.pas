(*
  Tiny Hexer - character sets with one byte for a character
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit THCharTables;

{$mode delphi}

interface

type
  // the unicode character of each byte
  TTHCharTable = array[Byte] of Word;

const
  // mac roman
  TH_CHARS_MAC: TTHCharTable = (
    $0000, $0001, $0002, $0003, $0004, $0005, $0006, $0007,
    $0008, $0009, $000A, $000B, $000C, $000D, $000E, $000F,
    $0010, $0011, $0012, $0013, $0014, $0015, $0016, $0017,
    $0018, $0019, $001A, $001B, $001C, $001D, $001E, $001F,
    $0020, $0021, $0022, $0023, $0024, $0025, $0026, $0027,
    $0028, $0029, $002A, $002B, $002C, $002D, $002E, $002F,
    $0030, $0031, $0032, $0033, $0034, $0035, $0036, $0037,
    $0038, $0039, $003A, $003B, $003C, $003D, $003E, $003F,
    $0040, $0041, $0042, $0043, $0044, $0045, $0046, $0047,
    $0048, $0049, $004A, $004B, $004C, $004D, $004E, $004F,
    $0050, $0051, $0052, $0053, $0054, $0055, $0056, $0057,
    $0058, $0059, $005A, $005B, $005C, $005D, $005E, $005F,
    $0060, $0061, $0062, $0063, $0064, $0065, $0066, $0067,
    $0068, $0069, $006A, $006B, $006C, $006D, $006E, $006F,
    $0070, $0071, $0072, $0073, $0074, $0075, $0076, $0077,
    $0078, $0079, $007A, $007B, $007C, $007D, $007E, $007F,
    $00C4, $00C5, $00C7, $00C9, $00D1, $00D6, $00DC, $00E1,
    $00E0, $00E2, $00E4, $00E3, $00E5, $00E7, $00E9, $00E8,
    $00EA, $00EB, $00ED, $00EC, $00EE, $00EF, $00F1, $00F3,
    $00F2, $00F4, $00F6, $00F5, $00FA, $00F9, $00FB, $00FC,
    $2020, $00B0, $00A2, $00A3, $00A7, $2022, $00B6, $00DF,
    $00AE, $00A9, $2122, $00B4, $00A8, $2260, $00C6, $00D8,
    $221E, $00B1, $2264, $2265, $00A5, $00B5, $2202, $2211,
    $220F, $03C0, $222B, $00AA, $00BA, $03A9, $00E6, $00F8,
    $00BF, $00A1, $00AC, $221A, $0192, $2248, $2206, $00AB,
    $00BB, $2026, $00A0, $00C0, $00C3, $00D5, $0152, $0153,
    $2013, $2014, $201C, $201D, $2018, $2019, $00F7, $25CA,
    $00FF, $0178, $2044, $20AC, $2039, $203A, $FB01, $FB02,
    $2021, $00B7, $201A, $201E, $2030, $00C2, $00CA, $00C1,
    $00CB, $00C8, $00CD, $00CE, $00CF, $00CC, $00D3, $00D4,
    $F8FF, $00D2, $00DA, $00DB, $00D9, $0131, $02C6, $02DC,
    $00AF, $02D8, $02D9, $02DA, $00B8, $02DD, $02DB, $02C7);

  // ebcdic code page 38; the bytes it leaves open have the characters that
  // windows-1252 has and it has not
  TH_CHARS_EBCDIC: TTHCharTable = (
    $0000, $0001, $0002, $0003, $00F7, $0009, $00D2, $007F,
    $00F2, $00A8, $201C, $000B, $000C, $000D, $000E, $000F,
    $0010, $0011, $0012, $0013, $00D3, $00A1, $0008, $00D7,
    $0018, $0019, $2013, $00D0, $001C, $001D, $001E, $001F,
    $007C, $00D6, $0081, $00C0, $00D1, $000A, $0017, $001B,
    $00D4, $00E9, $00E0, $00D5, $2019, $0005, $0006, $0007,
    $00F0, $00F1, $0016, $00F3, $00F4, $00F5, $00F6, $0004,
    $00F8, $00F9, $00A9, $201D, $0014, $0015, $2022, $001A,
    $0020, $00C1, $00C2, $00C3, $00C4, $00C5, $00C6, $00C7,
    $00C8, $00C9, $005B, $002E, $003C, $0028, $002B, $0021,
    $0026, $00D8, $00D9, $00E2, $00E3, $00E4, $00E5, $00E6,
    $00E7, $00E8, $005D, $0024, $002A, $0029, $003B, $005E,
    $002D, $002F, $201A, $0192, $201E, $2026, $2020, $2021,
    $02C6, $2030, $00A6, $002C, $0025, $005F, $003E, $003F,
    $2014, $02DC, $2122, $00A2, $00A3, $00A4, $00A5, $2018,
    $00A7, $0060, $003A, $0023, $0040, $0027, $003D, $0022,
    $20AC, $0061, $0062, $0063, $0064, $0065, $0066, $0067,
    $0068, $0069, $0160, $2039, $0152, $008D, $017D, $008F,
    $0090, $006A, $006B, $006C, $006D, $006E, $006F, $0070,
    $0071, $0072, $0161, $203A, $0153, $009D, $017E, $0178,
    $00A0, $007E, $0073, $0074, $0075, $0076, $0077, $0078,
    $0079, $007A, $00AA, $00AB, $00AC, $00AD, $00AE, $00AF,
    $00B0, $00B1, $00B2, $00B3, $00B4, $00B5, $00B6, $00B7,
    $00B8, $00B9, $00BA, $00BB, $00BC, $00BD, $00BE, $00BF,
    $007B, $0041, $0042, $0043, $0044, $0045, $0046, $0047,
    $0048, $0049, $00CA, $00CB, $00CC, $00CD, $00CE, $00CF,
    $007D, $004A, $004B, $004C, $004D, $004E, $004F, $0050,
    $0051, $0052, $00DA, $00DB, $00DC, $00DD, $00DE, $00DF,
    $005C, $00E1, $0053, $0054, $0055, $0056, $0057, $0058,
    $0059, $005A, $00EA, $00EB, $00EC, $00ED, $00EE, $00EF,
    $0030, $0031, $0032, $0033, $0034, $0035, $0036, $0037,
    $0038, $0039, $00FA, $00FB, $00FC, $00FD, $00FE, $00FF);

var
  // set by the user
  THCustomChars: TTHCharTable;

// the characters of the ansi code page
function AnsiCharTable: TTHCharTable;
// the characters of the dos code page
function OemCharTable: TTHCharTable;
// the first byte with this character, False without one
function FindCharByte(const ATable: TTHCharTable; AChar: WideChar; out AByte: Byte): Boolean;

implementation

uses
  Windows, THAnsiText;

function AnsiCharTable: TTHCharTable;
var
  b: Byte;
begin
  for b := 0 to 255 do
    Result[b] := Ord(AnsiByteToWide(AnsiChar(b)));
end;

function OemCharTable: TTHCharTable;
var
  b: Byte;
begin
  for b := 0 to 255 do
    Result[b] := Ord(AnsiByteToWide(AnsiChar(b), CP_OEMCP));
end;

function FindCharByte(const ATable: TTHCharTable; AChar: WideChar; out AByte: Byte): Boolean;
var
  b: Byte;
begin
  for b := 0 to 255 do
    if ATable[b] = Ord(AChar) then
    begin
      AByte := b;
      Exit(True);
    end;
  AByte := 0;
  Result := False;
end;

initialization
  THCustomChars := AnsiCharTable;

end.
