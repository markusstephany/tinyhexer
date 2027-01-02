(*
  Tiny Hexer - character conversions and number formats
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uDataConv;

{$MODE DELPHI}

interface
uses
  THFloat80, THDataTypes,
  Windows, Messages, Classes, THHexEditor, THHexEditorEx, THCharsets, uutils;

const
  UM_NUMBERFORMATCHANGED = WM_APP + 500;

  // the character sets as scripts know them
  TEXTCONVERT_ANSI = CHARSET_ANSI;
  TEXTCONVERT_DOS8 = CHARSET_DOS;
  TEXTCONVERT_ASCII7 = CHARSET_ASCII;
  TEXTCONVERT_MAC = CHARSET_MAC;
  TEXTCONVERT_EBCDIC = CHARSET_EBCDIC;
  TEXTCONVERT_UTF16LE = CHARSET_UTF16LE;
  TEXTCONVERT_UTF16BE = CHARSET_UTF16BE;
  TEXTCONVERT_UTF8 = CHARSET_UTF8;
  TEXTCONVERT_CUSTOM = CHARSET_CUSTOM;

const
  // properties not to be published
  NO_PROPS1: array[0..4] of integer = (
    THPROP_AllowInsertMode,
    THPROP_CaretKind,
    THPROP_FocusFrame,
    THPROP_InsertMode,
    THPROP_NoSizeChange
    );

  NO_PROPS2: array[0..19] of integer = (
    THPROP_BackupExtension,
    THPROP_ClipboardAsHexText,
    THPROP_CreateBackup,
    THPROP_FindProgress,
    THPROP_FlushClipboardAtShutDown,
    THPROP_FocusFrame,
    THPROP_GraySelectionIfNotFocused,
    THPROP_GutterWidth,
    THPROP_HexLowerCase,
    THPROP_HideSelection,
    THPROP_MaskChar,
    THPROP_MaxUndo,
    THPROP_OffsetFormat,
    THPROP_OleDragDrop,
    THPROP_RulerBytesPerUnit,
    THPROP_RulerNumberBase,
    THPROP_SeparateBlocksInCharField,
    THPROP_ShowPositionIfNotFocused,
    THPROP_SupportsOtherClipFormats,
    THPROP_ZoomOnWheel
    );


// the type of the similarity comparison as script parameter: the number of a
// script type (*_DATA_TYPE, -1 and -2 for ibm) or the id of a data type, nil for others
function CompareTypeFromArg(const Arg: string): TNumberType;
function CompareTypeToArg(T: TNumberType): string;

function Number2String(const i: int64): string;
// text in a radix (2..36, an optional '-') to a 64 bit number without sign; False for an
// invalid digit or a value above 2^64-1 (the calculator)
function AToU64(S: String; const Radix: Byte; var V: int64): boolean;

type
  TNumberFormat = (nfDec, nfOct, nfHex, nfNone);

// the same for the digits of a number in this format
function FormatDigits(f: TNumberFormat; Digits: string): string;
function Offset2String(const f: TNumberFormat; const i: int64;
  const MinWidth: Integer = 0): string;
// a position that may lie before the start: with a sign in each format
function Position2String(const f: TNumberFormat; const i: int64): string;
function PositionText(const i: int64): string; // in the number format of the program

function StrHex2Bin(var s: string; const SwapNibbles:
  boolean): Int64; overload;
function StrHex2Bin(const sIn: string; var sOut: string;
  const SwapNibbles: boolean): Int64; overload;
function StrHex2Bin_Check(const sIn: string; var sOut: string; const
  SwapNibbles, AllowEmpty: boolean): Int64;

function StrBin2Hex(const sIn: string; const SwapNibbles: boolean): string;

var
  Number_Format: TNumberFormat = nfHex;

procedure SetNumber_Format(const Format: TNumberFormat);

// the names of the character sets, first "as in the editor" with UseCurrent
procedure FillCharsets(sl: TStrings; UseCurrent: Boolean);
// the place in that list
function CharsetToIndex(Editor: TCustomTHHexEditor; Charset: TTHCharset; UseCurrent: Boolean): Integer;
function IndexToCharset(Index: Integer; UseCurrent: Boolean): TTHCharset;
// the same as a number for the settings
function CharsetToSave(Index: Integer; UseCurrent: Boolean): Byte;
function SaveToCharset(Save: Byte; UseCurrent: Boolean): Integer;
// the TEXTCONVERT_ value
function ScriptCharset(Editor: TCustomTHHexEditor; Charset: TTHCharset): Byte;

function TextConvert(pIn: PChar; L: Int64; csIn, csOut: TTHCharset): string;

function TextConvertI(sIn: string; CvtIn, CvtOut: integer): string;

const
  TEXTUNPACK_ZLIB = 1;
  TEXTUNPACK_DEFLATE = 2; // without the header of zlib

// at most Limit bytes; of damaged data the part before the damage
function UnpackText(const S: string; Kind: Integer; Limit: Int64): string;

// base64 in one line; UrlSafe: - and _ instead of + and /
function Base64Encode(const S: string; UrlSafe: Boolean): string;
// both alphabets, white space is skipped, = at the end may be missing. False: Wrong is
// the first character that does not belong there, Length(S) + 1 if there is one too few
function Base64Decode(const S: string; out Data: string; out Wrong: Integer): Boolean;

// a TEXTCONVERT_ value of a script, others are taken as ansi
function CharsetOfScript(Value: Integer): TTHCharset;
// the character set argument of a command: a TEXTCONVERT_ value or a name as in
// the menu or in the status bar. False if there is no such character set
function CharsetOfArg(const Arg: string; var Charset: TTHCharset): Boolean;

function ParseByteString(sIn: string): int64;
function TryParseByteString(sIn: string; var val: Int64): Boolean;


implementation
uses
  Forms, SysUtils, Math, uStrings,uExpression, THBytes, LazUTF8, ZBase, ZInflate;

type
  TCompareArg = record
    Id: string;
    Arg: Integer; // number of the script type, negative: only here
  end;

const
  // the other types are known by their id only
  COMPARE_ARGS: array[0..12] of TCompareArg = (
    (Id: 'u8'; Arg: BYTE_DATA_TYPE), (Id: 'u16'; Arg: WORD_DATA_TYPE),
    (Id: 'u32'; Arg: LONGWORD_DATA_TYPE), (Id: 's64'; Arg: SIGNED_QWORD_DATA_TYPE),
    (Id: 'float64'; Arg: DOUBLE_DATA_TYPE), (Id: 'float32'; Arg: SINGLE_DATA_TYPE),
    (Id: 'float80'; Arg: EXTENDED_DATA_TYPE), (Id: 'u64'; Arg: QWORD_DATA_TYPE),
    (Id: 's8'; Arg: SIGNED_BYTE_DATA_TYPE), (Id: 's16'; Arg: SIGNED_WORD_DATA_TYPE),
    (Id: 's32'; Arg: SIGNED_LONGWORD_DATA_TYPE), (Id: 'ibm64'; Arg: -1), (Id: 'ibm32'; Arg: -2));

function NumberType(const Id: string): TNumberType;
var
  T: TDataType;
begin
  T := FindDataType(Id);
  if T is TNumberType then
    Result := TNumberType(T)
  else
    Result := nil;
end;

function CompareTypeFromArg(const Arg: string): TNumberType;
var
  i, N: Integer;
begin
  Result := NumberType(Arg);
  if (Result = nil) and TryStrToInt(Arg, N) then
    for i := 0 to High(COMPARE_ARGS) do
      if COMPARE_ARGS[i].Arg = N then
        Exit(NumberType(COMPARE_ARGS[i].Id));
end;

function CompareTypeToArg(T: TNumberType): string;
var
  i: Integer;
begin
  for i := 0 to High(COMPARE_ARGS) do
    if COMPARE_ARGS[i].Id = T.Id then
      Exit(IntToStr(COMPARE_ARGS[i].Arg));
  Result := T.Id;
end;

function Position2String(const f: TNumberFormat; const i: int64): string;
begin
  if (i < 0) and (f in [nfHex, nfOct]) then
    Result := '-' + Offset2String(f, -i)
  else
    Result := Offset2String(f, i);
end;

function PositionText(const i: int64): string;
begin
  if Number_Format = nfNone then
    Result := Position2String(nfHex, i)
  else
    Result := Position2String(Number_Format, i);
end;

function Number2String(const i: int64): string;
begin
  // the number format of the program; without one in hex
  if Number_Format = nfNone then
    Result := Offset2String(nfHex, i)
  else
    Result := Offset2String(Number_Format, i);
end;

{$PUSH}{$Q-}{$R-}
function AToU64(S: String; const Radix: Byte; var V: int64): boolean;
const
  _Chars  = ('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ');
var
  i: Integer;
  p: Byte;
  Q: QWord;
  bMinus: boolean;
begin
  S := Trim(s);
  Result := (S <> '') and (Radix in [2..36]);
  if not Result then
    Exit;
  bMinus := s[1] = '-';
  if bMinus then
    Delete(s, 1, 1);
  Result := s <> '';
  if not Result then
    Exit;
  Q := 0;
  for i := 1 to Length(S) do
  begin
    p := Pos(UpCase(s[i]), _Chars);
    // invalid digit
    if (p < 1) or (p > Radix) then
      Exit(False);
    Dec(p);
    // the value must stay below 2^64
    if Q > (High(QWord) - p) div Radix then
      Exit(False);
    Q := Q * Radix + p;
  end;
  V := Int64(Q);
  if bMinus then
    V := -V;
end;
{$POP}

// numbers as text in the program's formats: decimal, octal 'o…', hex '0x…' with an even
// number of digits; the one place for this rule
function FormatDigits(f: TNumberFormat; Digits: string): string;
begin
  while (Length(Digits) > 1) and (Digits[1] = '0') do
    Delete(Digits, 1, 1);
  Result := Digits;
  case f of
    nfOct:
      if Digits <> '0' then
        Result := 'o' + Digits;
    nfHex:
      if Odd(Length(Digits)) then
        Result := '0x0' + Digits
      else
        Result := '0x' + Digits;
  end;
end;

function Offset2String(const f: TNumberFormat; const i: int64;
  const MinWidth: Integer = 0): string;
begin
  case f of
    nfNone: Result := '';
    nfDec: Result := IntToStr(i);
    nfOct: Result := FormatDigits(f, IntToRadix64(i, 8));
  else
    Result := FormatDigits(f, IntToHex(i, 1));
  end;
  if MinWidth > 0 then
    while Length(Result) < MinWidth do
      Result := ' ' + Result
end;

function StrHex2Bin(var s: string; const SwapNibbles:
  boolean): Int64; overload;
var
  t: string;
begin
  Result := StrHex2Bin(s, t, SwapNibbles);
  s := t;
end;

function StrHex2Bin(const sIn: string; var sOut: string;
  const SwapNibbles: boolean): Int64; overload;
begin
  SetLength(sOut, Length(sIn));
  if Length(sIn) > 0 then
  begin
    ConvertHexToBin(@sIn[1], @sOut[1], Length(sIn), SwapNibbles, Result);
    SetLength(sOut, Result);
  end
  else
    Result := 0;
end;

function StrHex2Bin_Check(const sIn: string; var sOut: string; const
  SwapNibbles, AllowEmpty: boolean): Int64;
var
  i: SizeInt;
begin
  for i := 1 to Length(sIn) do
    if not (sIn[i] in [' ','a'..'f', 'A'..'F', '0'..'9']) then
      raise Exception.CreateFmt(STR_ERR_INVALID_HEX, [sIn]);
  if HasHalfByte(sIn) then
    raise Exception.CreateFmt(STR_ERR_INVALID_HEX, [sIn]);
  Result := StrHex2Bin(sIn, sOut, SwapNibbles);
  if (Result = 0) and (not (AllowEmpty)) then
    raise Exception.CreateFmt(STR_ERR_INVALID_HEX, [sIn]);
end;

function StrBin2Hex(const sIn: string; const SwapNibbles: boolean): string;
begin
  SetLength(Result, Length(sIn) * 2);
  if Length(sIn) > 0 then
    ConvertBinToHex(@sIn[1], @Result[1], Length(sIn), SwapNibbles);
end;

procedure UpdateFormatClients;
var
  i: integer;
begin
  for i := 0 to Pred(Screen.FormCount) do
    Screen.Forms[i].Perform(UM_NUMBERFORMATCHANGED, 0, 0);
end;

procedure SetNumber_Format(const Format: TNumberFormat);
begin
  if Number_Format <> Format then
  begin
    Number_Format := Format;
    UpdateFormatClients;
  end;
end;

procedure FillCharsets(sl: TStrings; UseCurrent: Boolean);
var
  i: Integer;
begin
  sl.BeginUpdate;
  try
    sl.Clear;
    if UseCurrent then
      sl.Add(STR_FINDCCBOX_USECURRENT);
    for i := 0 to CharsetCount - 1 do
      sl.Add(CharsetAt(i).Name);
  finally
    sl.EndUpdate;
  end;
end;

function CharsetToIndex(Editor: TCustomTHHexEditor; Charset: TTHCharset; UseCurrent: Boolean): Integer;
begin
  Result := CharsetIndex(ResolveCharset(Editor, Charset)) + Ord(UseCurrent);
end;

function IndexToCharset(Index: Integer; UseCurrent: Boolean): TTHCharset;
begin
  Dec(Index, Ord(UseCurrent));
  if (Index < 0) or (Index >= CharsetCount) then
    Result := nil
  else
    Result := CharsetAt(Index);
end;

function CharsetToSave(Index: Integer; UseCurrent: Boolean): Byte;
var
  Charset: TTHCharset;
begin
  Charset := IndexToCharset(Index, UseCurrent);
  // 0: as in the editor
  Result := 0;
  if Charset <> nil then
    Result := Charset.Id;
end;

function SaveToCharset(Save: Byte; UseCurrent: Boolean): Integer;
begin
  Result := Max(0, CharsetIndex(CharsetById(Save)) + Ord(UseCurrent));
end;

function ScriptCharset(Editor: TCustomTHHexEditor; Charset: TTHCharset): Byte;
begin
  Result := ResolveCharset(Editor, Charset).Id;
end;

function TextConvert(pIn: PChar; L: Int64; csIn, csOut: TTHCharset): string;
var
  i: SizeInt;
begin
  csIn := ResolveCharset(nil, csIn);
  csOut := ResolveCharset(nil, csOut);
  SetString(Result, pIn, L);
  if (csIn = csOut) or (Result = '') then
    Exit;
  if not SameSize(csIn, csOut) then
    Exit(csOut.TextToBytes(csIn.BytesToText(Result)));
  UniqueString(Result);
  if not csIn.Wide then
    TranslateBytes(csIn, csOut, PByte(Result), Length(Result))
  else
  begin
    // the other byte order; a last odd byte stays
    i := 1;
    while i < L do
    begin
      SwapWideChar(PWideChar(@Result[i])^);
      Inc(i, 2);
    end;
  end;
end;

function Base64Encode(const S: string; UrlSafe: Boolean): string;
const
  LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
var
  Digits: string;
  i, n, k, Bits: Integer;
  P: PChar;
begin
  if UrlSafe then
    Digits := LETTERS + '-_'
  else
    Digits := LETTERS + '+/';
  SetLength(Result, (Int64(Length(S)) + 2) div 3 * 4);
  P := PChar(Result);
  i := 1;
  while i <= Length(S) do
  begin
    // three bytes are 24 bits: four digits of six bits
    n := Min(3, Length(S) - i + 1);
    Bits := 0;
    for k := 0 to 2 do
    begin
      Bits := Bits shl 8;
      if k < n then
        Bits := Bits or Ord(S[i + k]);
    end;
    for k := 0 to 3 do
    begin
      if k <= n then
        P^ := Digits[1 + (Bits shr (18 - 6 * k)) and 63]
      else
        P^ := '=';
      Inc(P);
    end;
    Inc(i, 3);
  end;
end;

function Base64Decode(const S: string; out Data: string; out Wrong: Integer): Boolean;
var
  i, n, V, Digits, Pads: Integer;
  Bits: LongWord;
begin
  Wrong := 0;
  Data := '';
  SetLength(Data, Int64(Length(S)) * 3 div 4 + 3);
  n := 0;
  Bits := 0;
  Digits := 0;
  Pads := 0;
  for i := 1 to Length(S) do
  begin
    case S[i] of
      'A'..'Z': V := Ord(S[i]) - Ord('A');
      'a'..'z': V := Ord(S[i]) - Ord('a') + 26;
      '0'..'9': V := Ord(S[i]) - Ord('0') + 52;
      '+', '-': V := 62;
      '/', '_': V := 63;
      #0..' ': Continue;
      '=':
        begin
          // fills up the last four: one or two
          Inc(Pads);
          if (Digits < 2) or (Digits + Pads > 4) then
            Wrong := i;
          V := -1;
        end;
    else
      Wrong := i;
      V := -1;
    end;
    if (V >= 0) and (Pads > 0) then
      Wrong := i;
    if Wrong > 0 then
      Break;
    if V < 0 then
      Continue;
    Bits := (Bits shl 6) or LongWord(V);
    Inc(Digits);
    if Digits = 4 then
    begin
      Data[n + 1] := Chr((Bits shr 16) and $FF);
      Data[n + 2] := Chr((Bits shr 8) and $FF);
      Data[n + 3] := Chr(Bits and $FF);
      Inc(n, 3);
      Digits := 0;
      Bits := 0;
    end;
  end;
  if (Wrong = 0) and (Digits = 1) then
    Wrong := Length(S) + 1;
  Result := Wrong = 0;
  if Result and (Digits >= 2) then
  begin
    Bits := Bits shl (6 * (4 - Digits));
    Data[n + 1] := Chr((Bits shr 16) and $FF);
    Inc(n);
    if Digits = 3 then
    begin
      Data[n + 1] := Chr((Bits shr 8) and $FF);
      Inc(n);
    end;
  end;
  if not Result then
    n := 0;
  SetLength(Data, n);
end;

function CharsetOfScript(Value: Integer): TTHCharset;
begin
  Result := CharsetById(Value);
  if Result = nil then
    Result := csAnsi;
end;

function CharsetOfArg(const Arg: string; var Charset: TTHCharset): Boolean;
var
  Value: Integer;
  Found: TTHCharset;
begin
  Found := nil;
  if TryStrToInt(Arg, Value) then
    Found := CharsetById(Value)
  else
    for Value := 0 to CharsetCount - 1 do
      if SameText(Arg, CharsetAt(Value).ShortName) or SameText(Arg, CharsetAt(Value).Name) then
        Found := CharsetAt(Value);
  Result := Found <> nil;
  if Result then
    Charset := Found;
end;

function TextConvertI(sIn: string; CvtIn, CvtOut: integer): string;
begin
  if sIn = '' then
    Exit('');
  Result := TextConvert(PChar(sIn), Length(sIn), CharsetOfScript(CvtIn), CharsetOfScript(CvtOut));
end;

function UnpackText(const S: string; Kind: Integer; Limit: Int64): string;
const
  CHUNK = 65536;
var
  Z: z_stream;
  Err, Used, Part: Integer;
begin
  Result := '';
  if (S = '') or (Limit <= 0) then
    Exit;
  Limit := Min(Limit, High(Integer) div 2);
  Z := Default(z_stream);
  case Kind of
    TEXTUNPACK_ZLIB: Err := inflateInit(Z);
    TEXTUNPACK_DEFLATE: Err := inflateInit2(Z, -MAX_WBITS);
  else
    raise Exception.CreateFmt('Unknown kind of compression: %d', [Kind]);
  end;
  if Err <> Z_OK then
    raise Exception.Create('Cannot unpack the data');
  try
    Z.next_in := PByte(PChar(S));
    Z.avail_in := Length(S);
    Used := 0;
    repeat
      Part := Min(Max(CHUNK, Used), Limit - Used);
      SetLength(Result, Used + Part);
      Z.next_out := PByte(@Result[Used + 1]);
      Z.avail_out := Part;
      Err := inflate(Z, Z_NO_FLUSH);
      Inc(Used, Part - Integer(Z.avail_out));
      // free room in the output: the input is at its end
    until (Err <> Z_OK) or (Used = Limit) or (Z.avail_out > 0);
    SetLength(Result, Used);
  finally
    inflateEnd(Z);
  end;
end;

function ParseByteString(sIn: string): int64;
begin
  if not TryParseByteString(sIn, Result) then
    Result := 0;
end;

function TryParseByteString(sIn: string; var val: Int64): Boolean;
const
  // the longer ones first
  PREFIXES: array[0..10] of string = ('KILO', 'KI', 'K', 'MEGA', 'MEG', 'MI', 'M',
    'GIGA', 'GIG', 'GI', 'G');
  BYTES: array[0..2] of string = ('BYTE', 'B', '');
var
  S, Pre, Tail, U: string;
  F, V: Int64;
  Found: Boolean;
begin
  S := StringReplace(AnsiUpperCase(sIn), ' ', '', [rfReplaceAll]);
  if FormatSettings.ThousandSeparator <> '.' then
    S := StringReplace(S, FormatSettings.ThousandSeparator, '', [rfReplaceAll]);
  if FormatSettings.DecimalSeparator <> '.' then
    S := StringReplace(S, FormatSettings.DecimalSeparator, '.', [rfReplaceAll]);
  S := Trim(S);
  if S.EndsWith('S') then
    SetLength(S, Length(S) - 1);
  F := 1;
  Found := False;
  for Tail in BYTES do
    for Pre in PREFIXES do
    begin
      U := Pre + Tail;
      if Found or not S.EndsWith(U) then
        Continue;
      Found := True;
      SetLength(S, Length(S) - Length(U));
      case Pre[1] of
        'K': F := 1 shl 10;
        'M': F := 1 shl 20;
        'G': F := 1 shl 30;
      end;
    end;
  // a B alone may be a digit
  if not Found and S.EndsWith('BYTE') then
    SetLength(S, Length(S) - 4);
  try
    if Pos('.', S) > 0 then
      V := F80Round(ExprStrToFloat(S) * F)
    else
    begin
      V := CheckRadixToInt64(S);
      if (V > High(Int64) div F) or (V < Low(Int64) div F) then
        Exit(False);
      V := V * F;
    end;
    val := V;
    Result := True;
  except
    Result := False;
  end;
end;

end.


