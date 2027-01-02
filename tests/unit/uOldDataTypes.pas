(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the conversions of the value editor and of the similarity comparison as they
  were before the common list of data types (THDataTypes, 2026-12-29).
  frozen: tcDataTypes checks that the list gives the same }
unit uOldDataTypes;

{$mode delphi}

interface

uses
  SysUtils, THFloat80;

type
  TValueKind = (vkByte = 0, vkShortInt, vkChar, vkWChar,
    vkWord, vkSmallInt, vkLongWord,
    vkLongInt, vkSingleIEEE,
    vkInt64, vkDoubleIEEE, vkExtendedIEEE, vkSingleIBM, vkDoubleIBM, vkOther);

  TValueVariant = packed record
    Kind: TValueKind;
    case TValueKind of
      vkByte: (Byte: Byte);
      vkShortInt: (ShortInt: ShortInt);
      vkChar: (Char: Char);
      vkWChar: (WideChar: WideChar);
      vkWord: (Word: Word);
      vkSmallInt: (SmallInt: SmallInt);
      vkLongWord: (LongWord: LongWord);
      vkLongInt: (LongInt: LongInt);
      vkSingleIEEE: (SingleIEEE: Single);
      vkSingleIBM: (SingleIBM: Single);
      vkInt64: (Int64: Int64);
      vkDoubleIEEE: (DoubleIEEE: Double);
      vkDoubleIBM: (DoubleIBM: Double);
      vkExtendedIEEE: (ExtendedIEEE: TFloat80);
      vkOther: (Bytes: packed array[0..sizeof(TFloat80) - 1] of Byte);
  end;


  TOldCompare = function(const P1, P2: Pointer; const Bias: TFloat80): boolean;

const
  _Digits: array[TValueKind] of Byte = (
    sizeof(Byte),
    sizeof(ShortInt),
    sizeof(Char),
    sizeof(WideChar),
    sizeof(Word),
    sizeof(SmallInt),
    sizeof(LongWord),
    sizeof(LongInt),
    sizeof(Single),
    sizeof(Int64),
    sizeof(Double),
    sizeof(TFloat80),
    sizeof(Single),
    sizeof(Double),
    0
    );


var
  _Value: TValueVariant;
  OldBase: Integer = 1; // 0 octal, 1 decimal, 2 hexadecimal
  OldError: Boolean;

function OldGetDataText: string;
function OldSetDataText(sIn: string): Boolean;
// the comparison of a type (vkChar and vkWChar have none), nil if there is none
function OldCompare(Kind: TValueKind; BigEndian: Boolean): TOldCompare;

implementation

uses
  uExpression, uStrings, THHexEditor, THAnsiText, THBytes, THDataTypes;

function OldGetDataText: string;

  function CheckFloatToStr(const e: TFloat80): string;
  begin
    try
      OldError := False;
      Result := ExprFloatToStr(e);
    except
      Result := STR_VE_ERR_NAN;
      OldError := True;
    end;
  end;

  function CheckBase(const i: int64): string;
  var
    b, l: Byte;
  begin
    case OldBase of
      1: Result := IntToStr(i);
      0,
        2:
        begin
          if OldBase = 0 then
          begin
            b := 8;
            l := _Digits[_Value.Kind] * 3;
          end
          else
          begin
            b := 16;
            l := _Digits[_Value.Kind] * 2;
          end;
          case _Value.Kind of
            vkByte: Result := IntToRadixLen(_Value.Byte, b, l);
            vkChar: Result := IntToRadixLen(Byte(_Value.Char), b, l);
            vkWChar: Result := IntToRadixLen(Word(_Value.WideChar), b, l);
            vkShortInt: Result := IntToRadixLen(Byte(_Value.ShortInt), b, l);
            vkWord: Result := IntToRadixLen(_Value.Word, b, l);
            vkSmallInt: Result := IntToRadixLen(Word(_Value.SmallInt), b, l);
            vkLongWord: Result := IntToRadixLen(Integer(_Value.LongWord), b, l);
            vkLongInt: Result := IntToRadixLen(_Value.LongInt, b, l);
            vkInt64: Result := IntToRadixLen64(_Value.Int64, b, l);
          end;
        end;
    else
      Result := '';
    end;
  end;

begin
  Result := '';
  case _Value.Kind of
    vkByte: Result := CheckBase(_Value.Byte);
    vkShortInt: Result := CheckBase(_Value.ShortInt);
    vkWord: Result := CheckBase(_Value.Word);
    vkSmallInt: Result := CheckBase(_Value.SmallInt);
    vkLongWord: Result := CheckBase(_Value.LongWord);
    vkLongInt: Result := CheckBase(_Value.LongInt);
    vkInt64: Result := CheckBase(_Value.Int64);
    vkChar:
      begin
        if _Value.Char > #31 then
          Result := '''' + UTF8Encode(UnicodeString(AnsiByteToWide(_Value.Char))) + ''''
        else
          Result := CheckBase(Ord(_Value.Char));
      end;
    vkWChar:
      begin
        if _Value.WideChar > #31 then
          // (a surrogate without its partner gives '', as before)
          Result := '''' + UTF8Encode(UnicodeString(_Value.WideChar)) + ''''
        else
          Result := CheckBase(Ord(_Value.WideChar));
      end;
    vkSingleIEEE: Result := CheckFloatToStr(_Value.SingleIEEE);
    vkDoubleIEEE: Result := CheckFloatToStr(_Value.DoubleIEEE);
    vkSingleIBM: try Result := CheckFloatToStr(IBMSingleToIEEESingle(_Value.SingleIBM)); except Result := STR_VE_ERR_NAN; OldError := True; end;
    vkDoubleIBM: try Result := CheckFloatToStr(IBMDoubleToIEEEDouble(_Value.DoubleIBM)); except Result := STR_VE_ERR_NAN; OldError := True; end;
    vkExtendedIEEE: Result := CheckFloatToStr(_Value.ExtendedIEEE);
  end;
end;


function OldSetDataText(SIn: string): Boolean;
var
  bIsNeg: Boolean;

  function CheckStrToFloat: TFloat80;
  begin
    if bIsNeg then
      sIn := '-' + sIn;
    if sIn = '-' then
      sIn := '-0';
    if sIn = '' then
      Result := 0.0
    else
    begin
      try
        Result := StrToFloat80(sIn, FormatSettings);
      except
        Result := ExprStrToFloat(sIn);
      end;
    end;
  end;

  procedure CheckBase;
  var
    i64: int64;
  begin
    case OldBase of
      0: i64 := RadixToInt64(sIn, 8);
      2: i64 := RadixToInt64(sIn, 16);
    else
      i64 := StrToInt64(sIn);
    end;
    if bIsNeg then
      i64 := -i64;
    case _Value.Kind of
      vkByte,
        vkShortInt:
        if (Byte(i64) <> i64) and (ShortInt(i64) <> i64) then
          Abort;
      vkChar:
        if Int64(Char(i64)) <> i64 then
          Abort
        else
          _Value.Int64 := i64;
      vkWord,
      vkWChar,
      vkSmallInt:
        if (Word(i64) <> i64) and (SmallInt(i64) <> i64) then
          Abort;
      vkLongWord,
        vkLongInt:
        if (LongWord(i64) <> i64) and (LongInt(i64) <> i64) then
          Abort;
      vkInt64: _Value.Int64 := i64;
    end;
    _Value.Int64 := i64;
  end;
var
  sA: string;
  W: UnicodeString;
begin
  Result := True;
  try
    bIsNeg := False;
    if not (_Value.Kind in [vkChar, vkWChar]) then
    begin
      if Copy(sIn, 1, 1) = '-' then
      begin
        Delete(sIn, 1, 1);
        bIsNeg := True;
      end;
    end;

    case _Value.Kind of
      vkByte,
        vkShortInt,
        vkWord,
        vkSmallInt,
        vkLongWord,
        vkLongInt,
        vkInt64: CheckBase;
      vkChar:
        begin
          sA := Trim(TextToAnsiBytes(sIn));
          if (sA = '') or ((sA[1] in ['''', '"']) and (Length(sA) < 2)) then
          begin
            _Value.Char := #0;
            Exit;
          end;
          if (Length(sA) > 1) and (sA[1] in ['''', '"']) then
            _Value.Char := sA[2]
          else
            CheckBase;
        end;
      vkWChar:
        begin
          // the text is trimmed for the number as well
          sIn := Trim(sIn);
          W := UTF8Decode(sIn);
          if (W = '') or ((W[1] in [WideChar(''''), WideChar('"')]) and
            (Length(W) < 2)) then
          begin
            _Value.WideChar := #0;
            Exit;
          end;
          if (Length(W) > 1) and ((W[1] in [WideChar(''''), WideChar('"')]))
          then
            _Value.WideChar := W[2]
          else
            CheckBase;
        end;
      vkSingleIEEE: _Value.SingleIEEE := F80ToSingle(CheckStrToFloat);
      vkDoubleIEEE: _Value.DoubleIEEE := F80ToDouble(CheckStrToFloat);
      vkSingleIBM: _Value.SingleIBM := IEEESingleToIBMSingle(CheckStrToFloat);
      vkDoubleIBM: _Value.DoubleIBM := IEEEDoubleToIBMDouble(CheckStrToFloat);
      vkExtendedIEEE: _Value.ExtendedIEEE := CheckStrToFloat;
    end;
  except
    Result := False;
  end;
end;

// integer differences are taken without overflow (the difference of
// 32-bit values was taken in 32 bits, so 0 and $FFFFFFFF were 1 apart), and
// NaN or infinite values are different instead of raising an exception
function IntSimilar(const A, B: Int64; const Bias: TFloat80): boolean;
var
  EA, EB: TFloat80;
begin
  EA := A;
  EB := B;
  Result := F80Abs(EA - EB) <= Bias;
end;

function FloatSimilar(const A, B: TFloat80; const Bias: TFloat80): boolean;
begin
  if F80IsNan(A) or F80IsNan(B) then
    Result := False
  else if F80IsInfinite(A) or F80IsInfinite(B) then
    Result := A = B
  else
    Result := F80Abs(A - B) <= Bias;
end;

function SimCmpProc_cskByte(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PByte absolute P1;
  b2: PByte absolute P2;
begin
  Result := IntSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskWordLE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PWord absolute P1;
  b2: PWord absolute P2;
begin
  Result := IntSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskLongWordLE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PCardinal absolute P1;
  b2: PCardinal absolute P2;
begin
  Result := IntSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskSigQWordLE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PInt64 absolute P1;
  b2: PInt64 absolute P2;
begin
  Result := IntSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskDoubleIEEELE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PDouble absolute P1;
  b2: PDouble absolute P2;
begin
  Result := FloatSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskSingleIEEELE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PSingle absolute P1;
  b2: PSingle absolute P2;
begin
  Result := FloatSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskDoubleIBMLE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PDouble absolute P1;
  b2: PDouble absolute P2;
begin
  Result := FloatSimilar(IBMDoubleToIEEEDouble(b1^), IBMDoubleToIEEEDouble(b2^), Bias);
end;
function SimCmpProc_cskSingleIBMLE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PSingle absolute P1;
  b2: PSingle absolute P2;
begin
  Result := FloatSimilar(IBMSingleToIEEESingle(b1^), IBMSingleToIEEESingle(b2^), Bias);
end;
function SimCmpProc_cskExtendedIEEELE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PFloat80 absolute P1;
  b2: PFloat80 absolute P2;
begin
  Result := FloatSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskSigByte(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PShortInt absolute P1;
  b2: PShortInt absolute P2;
begin
  Result := IntSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskSigWordLE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PSmallInt absolute P1;
  b2: PSmallInt absolute P2;
begin
  Result := IntSimilar(b1^, b2^, Bias);
end;
function SimCmpProc_cskSigLongWordLE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  b1: PLongInt absolute P1;
  b2: PLongInt absolute P2;
begin
  Result := IntSimilar(b1^, b2^, Bias);
end;

function SimCmpProc_cskWordBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: word;
begin
  Swap2(P1^, s1);
  Swap2(P2^, s2);
  Result := IntSimilar(s1, s2, Bias);
end;
function SimCmpProc_cskLongWordBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: cardinal;
begin
  Swap4(P1^, s1);
  Swap4(P2^, s2);
  Result := IntSimilar(s1, s2, Bias);
end;
function SimCmpProc_cskSigQWordBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: int64;
begin
  Swap8(P1^, s1);
  Swap8(P2^, s2);
  Result := IntSimilar(s1, s2, Bias);
end;
function SimCmpProc_cskDoubleIEEEBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: double;
begin
  Swap8(P1^, s1);
  Swap8(P2^, s2);
  Result := FloatSimilar(s1, s2, Bias);
end;
function SimCmpProc_cskSingleIEEEBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: single;
begin
  Swap4(P1^, s1);
  Swap4(P2^, s2);
  Result := FloatSimilar(s1, s2, Bias);
end;
function SimCmpProc_cskDoubleIBMBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: double;
begin
  Swap8(P1^, s1);
  Swap8(P2^, s2);
  Result := FloatSimilar(IBMDoubleToIEEEDouble(s1), IBMDoubleToIEEEDouble(s2), Bias);
end;
function SimCmpProc_cskSingleIBMBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: single;
begin
  Swap4(P1^, s1);
  Swap4(P2^, s2);
  Result := FloatSimilar(IBMSingleToIEEESingle(s1), IBMSingleToIEEESingle(s2), Bias);
end;
function SimCmpProc_cskExtendedIEEEBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: TFloat80;
begin
  Swap10(P1^, s1);
  Swap10(P2^, s2);
  Result := FloatSimilar(s1, s2, Bias);
end;
function SimCmpProc_cskSigWordBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: smallint;
begin
  Swap2(P1^, s1);
  Swap2(P2^, s2);
  Result := IntSimilar(s1, s2, Bias);
end;
function SimCmpProc_cskSigLongWordBE(const P1, P2: Pointer; const Bias: TFloat80): boolean;
var
  s1, s2: longint;
begin
  Swap4(P1^, s1);
  Swap4(P2^, s2);
  Result := IntSimilar(s1, s2, Bias);
end;

function OldCompare(Kind: TValueKind; BigEndian: Boolean): TOldCompare;
begin
  Result := nil;
  if not BigEndian then
    case Kind of
      vkByte: Result := SimCmpProc_cskByte;
      vkShortInt: Result := SimCmpProc_cskSigByte;
      vkWord: Result := SimCmpProc_cskWordLE;
      vkSmallInt: Result := SimCmpProc_cskSigWordLE;
      vkLongWord: Result := SimCmpProc_cskLongWordLE;
      vkLongInt: Result := SimCmpProc_cskSigLongWordLE;
      vkSingleIEEE: Result := SimCmpProc_cskSingleIEEELE;
      vkInt64: Result := SimCmpProc_cskSigQWordLE;
      vkDoubleIEEE: Result := SimCmpProc_cskDoubleIEEELE;
      vkExtendedIEEE: Result := SimCmpProc_cskExtendedIEEELE;
      vkSingleIBM: Result := SimCmpProc_cskSingleIBMLE;
      vkDoubleIBM: Result := SimCmpProc_cskDoubleIBMLE;
    end
  else
    case Kind of
      vkByte: Result := SimCmpProc_cskByte;
      vkShortInt: Result := SimCmpProc_cskSigByte;
      vkWord: Result := SimCmpProc_cskWordBE;
      vkSmallInt: Result := SimCmpProc_cskSigWordBE;
      vkLongWord: Result := SimCmpProc_cskLongWordBE;
      vkLongInt: Result := SimCmpProc_cskSigLongWordBE;
      vkSingleIEEE: Result := SimCmpProc_cskSingleIEEEBE;
      vkInt64: Result := SimCmpProc_cskSigQWordBE;
      vkDoubleIEEE: Result := SimCmpProc_cskDoubleIEEEBE;
      vkExtendedIEEE: Result := SimCmpProc_cskExtendedIEEEBE;
      vkSingleIBM: Result := SimCmpProc_cskSingleIBMBE;
      vkDoubleIBM: Result := SimCmpProc_cskDoubleIBMBE;
    end;
end;

end.
