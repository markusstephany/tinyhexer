(*
  Tiny Hexer - the character sets of the data
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  one list for the character pane, find and replace, converting, strings, scripts and
  menus: a character set is an object that enters itself in the list. where one can be
  left out, nil stands for "as in the editor".
*)

unit THCharsets;

{$mode delphi}

interface

uses
  THCharTables;

const
  // the numbers of the character sets, for scripts (TEXTCONVERT_) and settings
  CHARSET_ANSI = 1;
  CHARSET_DOS = 2;
  CHARSET_ASCII = 3;
  CHARSET_MAC = 4;
  CHARSET_EBCDIC = 5;
  CHARSET_UTF16LE = 6;
  CHARSET_UTF16BE = 7;
  CHARSET_UTF8 = 8;
  CHARSET_CUSTOM = 255;

type
  { this class itself is the ansi code page of windows. the functions for single bytes are
    the same in the sets with more bytes for a character: there a single byte (hex data)
    is one of the ansi code page }
  TTHCharset = class
  private
    FId: Integer;
    FName, FShortName: string;
  protected
    function GetUnitSize: Integer; virtual;
    function GetBigEndian: Boolean; virtual;
    function GetMultiByte: Boolean; virtual;
    function GetWide: Boolean;
    function GetAllChars: Boolean;
    function QuestionMark: Byte;
  public
    // enters itself in the list
    constructor Create(AId: Integer; const AName, AShortName: string);
    function ByteToChar(AByte: Byte): WideChar; virtual;
    // (in the code pages of windows with best fit), False if there is none
    function CharToByte(AChar: WideChar; out AByte: Byte): Boolean; virtual;
    // a letter in the other case, the same byte if it has none
    function ByteInCase(AByte: Byte; Upper: Boolean): Byte; virtual;
    function BytesToText(const S: RawByteString): UnicodeString; virtual;
    // '?' for a character without bytes
    function TextToBytes(const W: UnicodeString): string; virtual;
    // False: the character pane does not show the bytes from $80 on
    function ShowsHighBytes: Boolean; virtual;
    // see CHARSET_
    property Id: Integer read FId;
    property Name: string read FName;
    // for the status bar
    property ShortName: string read FShortName;
    // bytes of the smallest part of a text
    property UnitSize: Integer read GetUnitSize;
    // utf-16
    property Wide: Boolean read GetWide;
    // utf-8: a character has one or more bytes
    property MultiByte: Boolean read GetMultiByte;
    // utf-16 and utf-8
    property AllChars: Boolean read GetAllChars;
    property BigEndian: Boolean read GetBigEndian;
  end;

var
  csAnsi, csDos, csAscii, csMac, csEbcdic, csCustom, csUtf8, csUtf16LE, csUtf16BE: TTHCharset;

// in the order of the menus
function CharsetCount: Integer;
function CharsetAt(Index: Integer): TTHCharset;
function CharsetIndex(Charset: TTHCharset): Integer;
// nil if there is none
function CharsetById(Id: Integer): TTHCharset;

// in place: each byte gets the one of its character in the other set, '?' without
procedure TranslateBytes(FromSet, ToSet: TTHCharset; ABuffer: PByte; const ACount: Int64);
// swap lo and high byte of a widechar
procedure SwapWideChar(var WChar: WideChar);
// a text converted from one to the other keeps its number of bytes
function SameSize(FromSet, ToSet: TTHCharset): Boolean;

const
  MAX_CODE = $10FFFF;

{ the utf-8 character that begins at P: its number of bytes, 0 if there is none
  (also one that is longer than needed or cut off after Count bytes) }
function Utf8CharAt(P: PByte; Count: Int64; out Code: Cardinal): Integer;
// one character, or two units of utf-16
function CodeToText(Code: Cardinal): UnicodeString;
// the small letter as windows has it for one unit of utf-16
function LowerCode(Code: Cardinal): Cardinal;

resourcestring
  // long names
  TH_TK_ASIS = 'Windows';
  TH_TK_DOS8 = 'Dos 8 bits';
  TH_TK_ASCII7 = 'ASCII 7 bits';
  TH_TK_MAC = 'Macintosh';
  TH_TK_BCD38 = 'EBCDIC codepage 38';
  TH_TK_CUSTOM = 'Custom translation';
  TH_UTF8 = 'UTF-8';
  TH_UTF16LE = 'UTF-16 (little endian)';
  TH_UTF16BE = 'UTF-16 (big endian)';

  // short names (e.g. for status bars)
  TH_TK_ASIS_S = 'WIN';
  TH_TK_DOS8_S = 'DOS';
  TH_TK_ASCII7_S = 'ASC';
  TH_TK_MAC_S = 'MAC';
  TH_TK_BCD38_S = 'BCD';
  TH_TK_CUSTOM_S = 'Cust';
  TH_UTF8_S = 'UTF-8';
  TH_UTF16LE_S = 'UTF-16 LE';
  TH_UTF16BE_S = 'UTF-16 BE';

implementation

uses
  Windows, THAnsiText;

type
  PTHCharTable = ^TTHCharTable;

  // a table with the character of each byte
  TTableCharset = class(TTHCharset)
  private
    FTable: PTHCharTable;
  public
    constructor Create(AId: Integer; const AName, AShortName: string; ATable: PTHCharTable);
    function ByteToChar(AByte: Byte): WideChar; override;
    function CharToByte(AChar: WideChar; out AByte: Byte): Boolean; override;
    function ByteInCase(AByte: Byte; Upper: Boolean): Byte; override;
    function BytesToText(const S: RawByteString): UnicodeString; override;
    function TextToBytes(const W: UnicodeString): string; override;
  end;

  // the code page of dos
  TOemCharset = class(TTableCharset)
  public
    function CharToByte(AChar: WideChar; out AByte: Byte): Boolean; override;
    function BytesToText(const S: RawByteString): UnicodeString; override;
    function TextToBytes(const W: UnicodeString): string; override;
  end;

  // the same as dos, only the pane shows less
  TAsciiCharset = class(TOemCharset)
  public
    function ShowsHighBytes: Boolean; override;
  end;

  TUtf16Charset = class(TTHCharset)
  private
    FBigEndian: Boolean;
  protected
    function GetUnitSize: Integer; override;
    function GetBigEndian: Boolean; override;
  public
    constructor Create(AId: Integer; const AName, AShortName: string; ABigEndian: Boolean);
    function BytesToText(const S: RawByteString): UnicodeString; override;
    function TextToBytes(const W: UnicodeString): string; override;
  end;

  // a single byte is a character only below $80
  TUtf8Charset = class(TTHCharset)
  protected
    function GetMultiByte: Boolean; override;
  public
    function ByteToChar(AByte: Byte): WideChar; override;
    function CharToByte(AChar: WideChar; out AByte: Byte): Boolean; override;
    function ByteInCase(AByte: Byte; Upper: Boolean): Byte; override;
    function BytesToText(const S: RawByteString): UnicodeString; override;
    function TextToBytes(const W: UnicodeString): string; override;
  end;

const
  // for bytes and units without a character
  REPLACEMENT = #$FFFD;

var
  LowerCodes: array[Word] of Word;

  List: array of TTHCharset;
  // of the system, it does not change while the program runs
  OemChars: TTHCharTable;
  // two bytes for some characters
  OemWide: Boolean;

function CharsetCount: Integer;
begin
  Result := Length(List);
end;

function CharsetAt(Index: Integer): TTHCharset;
begin
  Result := List[Index];
end;

function CharsetIndex(Charset: TTHCharset): Integer;
begin
  Result := High(List);
  while (Result >= 0) and (List[Result] <> Charset) do
    Dec(Result);
end;

function CharsetById(Id: Integer): TTHCharset;
begin
  for Result in List do
    if Result.Id = Id then
      Exit;
  Result := nil;
end;

procedure SwapWideChar(var WChar: WideChar);
begin
  WChar := WideChar(Swap(Word(WChar)));
end;

function SameSize(FromSet, ToSet: TTHCharset): Boolean;
begin
  Result := (FromSet = ToSet) or ((FromSet.UnitSize = ToSet.UnitSize) and
    not FromSet.MultiByte and not ToSet.MultiByte);
end;

function Utf8CharAt(P: PByte; Count: Int64; out Code: Cardinal): Integer;
const
  // the first code that needs so many bytes
  FIRST: array[2..4] of Cardinal = ($80, $800, $10000);
var
  i: Integer;
begin
  Result := 0;
  Code := 0;
  if Count < 1 then
    Exit;
  case P[0] of
    0..$7F:
      begin
        Code := P[0];
        Exit(1);
      end;
    $C2..$DF: Result := 2;
    $E0..$EF: Result := 3;
    $F0..$F4: Result := 4;
  end;
  if (Result = 0) or (Result > Count) then
    Exit(0);
  Code := P[0] and ($7F shr Result);
  for i := 1 to Result - 1 do
  begin
    if P[i] and $C0 <> $80 then
      Exit(0);
    Code := Code shl 6 or (P[i] and $3F);
  end;
  if (Code < FIRST[Result]) or (Code > MAX_CODE) or (Code shr 11 = $D800 shr 11) then
    Result := 0;
end;

function CodeToText(Code: Cardinal): UnicodeString;
begin
  if Code <= High(Word) then
    Result := WideChar(Code)
  else
  begin
    Dec(Code, $10000);
    Result := UnicodeString(WideChar($D800 or (Code shr 10))) + WideChar($DC00 or (Code and $3FF));
  end;
end;

function LowerCode(Code: Cardinal): Cardinal;
var
  i: Integer;
begin
  if Code > High(Word) then
    Exit(Code);
  if LowerCodes[Ord('a')] = 0 then
  begin
    for i := 0 to High(Word) do
      LowerCodes[i] := i;
    CharLowerBuffW(@LowerCodes[0], Length(LowerCodes));
  end;
  Result := LowerCodes[Code];
end;

procedure TranslateBytes(FromSet, ToSet: TTHCharset; ABuffer: PByte; const ACount: Int64);
var
  LArrMap: array[Byte] of Byte;
  LByt: Byte;
  LIntLoop: PtrInt; // indexes memory
begin
  if FromSet = ToSet then
    Exit;
  for LByt := 0 to 255 do
    if not ToSet.CharToByte(FromSet.ByteToChar(LByt), LArrMap[LByt]) then
      LArrMap[LByt] := ToSet.QuestionMark;
  for LIntLoop := 0 to ACount - 1 do
    ABuffer[LIntLoop] := LArrMap[ABuffer[LIntLoop]];
end;

{ TTHCharset }

constructor TTHCharset.Create(AId: Integer; const AName, AShortName: string);
begin
  inherited Create;
  FId := AId;
  FName := AName;
  FShortName := AShortName;
  Insert(Self, List, Length(List));
end;

function TTHCharset.GetUnitSize: Integer;
begin
  Result := 1;
end;

function TTHCharset.GetBigEndian: Boolean;
begin
  Result := False;
end;

function TTHCharset.GetWide: Boolean;
begin
  Result := UnitSize = 2;
end;

function TTHCharset.GetMultiByte: Boolean;
begin
  Result := False;
end;

function TTHCharset.GetAllChars: Boolean;
begin
  Result := Wide or MultiByte;
end;

function TTHCharset.ShowsHighBytes: Boolean;
begin
  Result := True;
end;

function TTHCharset.QuestionMark: Byte;
begin
  if not CharToByte('?', Result) then
    Result := Ord('?');
end;

function TTHCharset.ByteToChar(AByte: Byte): WideChar;
begin
  Result := AnsiByteToWide(AnsiChar(AByte));
end;

function TTHCharset.CharToByte(AChar: WideChar; out AByte: Byte): Boolean;
begin
  Result := WideCharToAnsiByte(AChar, AByte);
end;

function TTHCharset.ByteInCase(AByte: Byte; Upper: Boolean): Byte;
begin
  if Upper then
    Result := Ord(AnsiByteUpper(AnsiChar(AByte)))
  else
    Result := Ord(AnsiByteLower(AnsiChar(AByte)));
end;

function TTHCharset.BytesToText(const S: RawByteString): UnicodeString;
begin
  Result := AnsiBytesToWide(S);
end;

function TTHCharset.TextToBytes(const W: UnicodeString): string;
begin
  Result := WideToAnsiBytes(W);
end;

{ TTableCharset }

constructor TTableCharset.Create(AId: Integer; const AName, AShortName: string;
  ATable: PTHCharTable);
begin
  inherited Create(AId, AName, AShortName);
  FTable := ATable;
end;

function TTableCharset.ByteToChar(AByte: Byte): WideChar;
begin
  Result := WideChar(FTable^[AByte]);
end;

function TTableCharset.CharToByte(AChar: WideChar; out AByte: Byte): Boolean;
begin
  Result := FindCharByte(FTable^, AChar, AByte);
end;

function TTableCharset.ByteInCase(AByte: Byte; Upper: Boolean): Byte;
var
  LChr: WideChar;
begin
  LChr := ByteToChar(AByte);
  if Upper then
    CharUpperBuffW(@LChr, 1)
  else
    CharLowerBuffW(@LChr, 1);
  // exactly this letter, no best fit
  if not (CharToByte(LChr, Result) and (ByteToChar(Result) = LChr)) then
    Result := AByte;
end;

function TTableCharset.BytesToText(const S: RawByteString): UnicodeString;
var
  i: SizeInt;
begin
  SetLength(Result, Length(S));
  for i := 1 to Length(S) do
    Result[i] := ByteToChar(Ord(S[i]));
end;

function TTableCharset.TextToBytes(const W: UnicodeString): string;
var
  i: SizeInt;
  b: Byte;
begin
  SetLength(Result, Length(W));
  for i := 1 to Length(W) do
  begin
    if not CharToByte(W[i], b) then
      b := QuestionMark;
    Result[i] := Char(b);
  end;
end;

{ TOemCharset }

function TOemCharset.CharToByte(AChar: WideChar; out AByte: Byte): Boolean;
var
  LStr: string;
begin
  Result := inherited CharToByte(AChar, AByte);
  if Result then
    Exit;
  LStr := WideToAnsiBytes(AChar, CP_OEMCP);
  // windows gives control characters for the pictures of them, too
  Result := (Length(LStr) = 1) and (LStr[1] >= ' ') and (LStr <> '?');
  if Result then
    AByte := Ord(LStr[1]);
end;

function TOemCharset.BytesToText(const S: RawByteString): UnicodeString;
begin
  if OemWide then
    Result := AnsiBytesToWide(S, CP_OEMCP)
  else
    Result := inherited BytesToText(S);
end;

function TOemCharset.TextToBytes(const W: UnicodeString): string;
begin
  if OemWide then
    Result := WideToAnsiBytes(W, CP_OEMCP)
  else
    Result := inherited TextToBytes(W);
end;

{ TAsciiCharset }

function TAsciiCharset.ShowsHighBytes: Boolean;
begin
  Result := False;
end;

{ TUtf16Charset }

constructor TUtf16Charset.Create(AId: Integer; const AName, AShortName: string;
  ABigEndian: Boolean);
begin
  inherited Create(AId, AName, AShortName);
  FBigEndian := ABigEndian;
end;

function TUtf16Charset.GetUnitSize: Integer;
begin
  Result := 2;
end;

function TUtf16Charset.GetBigEndian: Boolean;
begin
  Result := FBigEndian;
end;

// a last odd byte is left out
function TUtf16Charset.BytesToText(const S: RawByteString): UnicodeString;
var
  i: SizeInt;
begin
  SetLength(Result, Length(S) div 2);
  if Result = '' then
    Exit;
  Move(S[1], Result[1], Length(Result) * 2);
  if FBigEndian then
    for i := 1 to Length(Result) do
      SwapWideChar(Result[i]);
end;

function TUtf16Charset.TextToBytes(const W: UnicodeString): string;
var
  i: SizeInt;
begin
  SetLength(Result, Length(W) * 2);
  if Result = '' then
    Exit;
  Move(W[1], Result[1], Length(Result));
  if FBigEndian then
    for i := 0 to Length(W) - 1 do
      SwapWideChar(PWideChar(@Result[1])[i]);
end;

{ TUtf8Charset }

function TUtf8Charset.GetMultiByte: Boolean;
begin
  Result := True;
end;

function TUtf8Charset.ByteToChar(AByte: Byte): WideChar;
begin
  Result := WideChar(AByte);
  if AByte > $7F then
    Result := REPLACEMENT;
end;

function TUtf8Charset.CharToByte(AChar: WideChar; out AByte: Byte): Boolean;
begin
  Result := AChar < #$80;
  AByte := 0;
  if Result then
    AByte := Ord(AChar);
end;

function TUtf8Charset.ByteInCase(AByte: Byte; Upper: Boolean): Byte;
begin
  Result := AByte;
  if AByte <= $7F then
    Result := inherited ByteInCase(AByte, Upper);
end;

// U+FFFD for each byte that belongs to no character
function TUtf8Charset.BytesToText(const S: RawByteString): UnicodeString;
var
  i, n: SizeInt;
  Len: Integer;
  Code: Cardinal;
begin
  SetLength(Result, Length(S));
  i := 0;
  n := 0;
  while i < Length(S) do
  begin
    Len := Utf8CharAt(PByte(PAnsiChar(S)) + i, Length(S) - i, Code);
    if Len = 0 then
    begin
      Len := 1;
      Code := Ord(REPLACEMENT);
    end;
    Inc(i, Len);
    Inc(n);
    if Code <= High(Word) then
      Result[n] := WideChar(Code)
    else
    begin
      Dec(Code, $10000);
      Result[n] := WideChar($D800 or (Code shr 10));
      Inc(n);
      Result[n] := WideChar($DC00 or (Code and $3FF));
    end;
  end;
  SetLength(Result, n);
end;

// U+FFFD for a surrogate without its partner
function TUtf8Charset.TextToBytes(const W: UnicodeString): string;
var
  i, n: SizeInt;
  Code: Cardinal;

  procedure Add(AByte: Cardinal);
  begin
    Inc(n);
    Result[n] := Char(AByte);
  end;

begin
  SetLength(Result, Length(W) * 3);
  i := 1;
  n := 0;
  while i <= Length(W) do
  begin
    Code := Ord(W[i]);
    if Code shr 11 = $D800 shr 11 then
      if (Code < $DC00) and (i < Length(W)) and (Ord(W[i + 1]) shr 10 = $DC00 shr 10) then
      begin
        Inc(i);
        Code := $10000 + (Code and $3FF) shl 10 or (Ord(W[i]) and $3FF);
      end
      else
        Code := Ord(REPLACEMENT);
    Inc(i);
    if Code < $80 then
      Add(Code)
    else
    begin
      if Code < $800 then
        Add($C0 or (Code shr 6))
      else
      begin
        if Code < $10000 then
          Add($E0 or (Code shr 12))
        else
        begin
          Add($F0 or (Code shr 18));
          Add($80 or (Code shr 12 and $3F));
        end;
        Add($80 or (Code shr 6 and $3F));
      end;
      Add($80 or (Code and $3F));
    end;
  end;
  SetLength(Result, n);
end;

procedure MakeCharsets;
var
  Info: TCPInfo;
begin
  OemChars := OemCharTable;
  OemWide := GetCPInfo(CP_OEMCP, Info) and (Info.MaxCharSize > 1);
  csAnsi := TTHCharset.Create(CHARSET_ANSI, TH_TK_ASIS, TH_TK_ASIS_S);
  csDos := TOemCharset.Create(CHARSET_DOS, TH_TK_DOS8, TH_TK_DOS8_S, @OemChars);
  csAscii := TAsciiCharset.Create(CHARSET_ASCII, TH_TK_ASCII7, TH_TK_ASCII7_S, @OemChars);
  csMac := TTableCharset.Create(CHARSET_MAC, TH_TK_MAC, TH_TK_MAC_S, @TH_CHARS_MAC);
  csEbcdic := TTableCharset.Create(CHARSET_EBCDIC, TH_TK_BCD38, TH_TK_BCD38_S, @TH_CHARS_EBCDIC);
  csCustom := TTableCharset.Create(CHARSET_CUSTOM, TH_TK_CUSTOM, TH_TK_CUSTOM_S, @THCustomChars);
  csUtf8 := TUtf8Charset.Create(CHARSET_UTF8, TH_UTF8, TH_UTF8_S);
  csUtf16LE := TUtf16Charset.Create(CHARSET_UTF16LE, TH_UTF16LE, TH_UTF16LE_S, False);
  csUtf16BE := TUtf16Charset.Create(CHARSET_UTF16BE, TH_UTF16BE, TH_UTF16BE_S, True);
end;

procedure FreeCharsets;
var
  C: TTHCharset;
begin
  for C in List do
    C.Free;
  List := nil;
end;

initialization
  MakeCharsets;

finalization
  FreeCharsets;

end.
