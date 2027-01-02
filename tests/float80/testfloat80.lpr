{ Tiny Hexer - test of THFloat80: win32 (the Extended of the compiler) against
  win64 (the x87 unit in assembler)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  The program writes one line per value and operation: the bytes of the
  result (or EXC for an exception) and the decimal digits. Built for win32
  and for win64 (tests\float80\run.ps1), both outputs must be the same.
  On win32 it also lists where Str gives other digits (lines "  DIGITS",
  not compared). }
program testfloat80;

{$MODE DELPHI}
{$APPTYPE CONSOLE}

uses
  SysUtils, Math, THFloat80;

var
  FS: TFormatSettings;
  Seed: QWord = 88172645463325252;
  Out: Text;
  Mismatch: Integer = 0;

function NextRandom: QWord;
begin
  // xorshift64: the same numbers on both platforms
  Seed := Seed xor (Seed shl 13);
  Seed := Seed xor (Seed shr 7);
  Seed := Seed xor (Seed shl 17);
  Result := Seed;
end;

function Make(M: QWord; SE: Word): TFloat80;
begin
  PQWord(@Result)^ := M;
  PWord(PByte(@Result) + 8)^ := SE;
end;

function Hex(const X: TFloat80): string;
begin
  Result := IntToHex(PWord(PByte(@X) + 8)^, 4) + ':' + IntToHex(PQWord(@X)^, 16);
end;

function IsNormal(const X: TFloat80): Boolean;
var
  E: Word;
begin
  E := PWord(PByte(@X) + 8)^ and $7FFF;
  Result := (E <> 0) and (E <> $7FFF) and (PQWord(@X)^ and QWord($8000000000000000) <> 0);
end;

{ the bytes and, for normal numbers, the 18 digits; a nan gives only NAN:
  the sign and payload of a nan that the fpu makes are not compared }
function Show(const X: TFloat80): string;
var
  D, D2: string;
  E, E2: Integer;
begin
  if F80IsNan(X) then
    Exit('NAN');
  Result := Hex(X);
  if IsNormal(X) then
  begin
    F80ToDecimal(X, 18, D, E);
    Result := Result + ' 0.' + D + 'E' + IntToStr(E);
    {$IFDEF FPC_HAS_TYPE_EXTENDED}
    // win32: the exact digits against Str (only listed, F80ToDecimal does not
    // use Str)
    Str(X: 26, D2);
    D2 := Trim(D2);
    if D2[1] = '-' then
      Delete(D2, 1, 1);
    E2 := StrToInt(Copy(D2, Pos('E', D2) + 1, MaxInt)) + 1;
    D2 := Copy(D2, 1, 1) + Copy(D2, 3, Pos('E', D2) - 3);
    {$ELSE}
    D2 := D;
    E2 := E;
    {$ENDIF}
    if (D <> D2) or (E <> E2) then
    begin
      Inc(Mismatch);
      WriteLn(Out, '  DIGITS ', D, 'E', E, ' Str ', D2, 'E', E2);
    end;
  end;
end;

procedure Line(const Name: string; const A: TFloat80; const R: string);
begin
  WriteLn(Out, Name, ' ', Hex(A), ' = ', R);
end;

type
  TUnary = function(const X: TFloat80): TFloat80;

procedure TryUnary(const Name: string; F: TUnary; const A: TFloat80);
var
  R: string;
begin
  try
    R := Show(F(A));
  except
    on E: Exception do R := 'EXC';
  end;
  Line(Name, A, R);
end;

procedure TryInt(const Name: string; const A: TFloat80; Kind: Integer);
var
  R: string;
begin
  try
    case Kind of
      0: R := IntToStr(F80Trunc(A));
      1: R := IntToStr(F80Round(A));
      2: R := IntToStr(F80Floor(A));
    else
      R := IntToStr(F80Ceil(A));
    end;
  except
    on E: Exception do R := 'EXC';
  end;
  Line(Name, A, R);
end;

function Add(const A, B: TFloat80): TFloat80; begin Result := A + B; end;
function Sub(const A, B: TFloat80): TFloat80; begin Result := A - B; end;
function Mul(const A, B: TFloat80): TFloat80; begin Result := A * B; end;
function Dv(const A, B: TFloat80): TFloat80; begin Result := A / B; end;
function Neg(const X: TFloat80): TFloat80; begin Result := -X; end;
function ToDbl(const X: TFloat80): TFloat80; begin Result := F80ToDouble(X); end;
function ToSgl(const X: TFloat80): TFloat80; begin Result := F80ToSingle(X); end;

type
  TBinary = function(const A, B: TFloat80): TFloat80;

procedure TryBinary(const Name: string; F: TBinary; const A, B: TFloat80);
var
  R: string;
begin
  try
    R := Show(F(A, B));
  except
    on E: Exception do R := 'EXC';
  end;
  WriteLn(Out, Name, ' ', Hex(A), ' ', Hex(B), ' = ', R);
end;

procedure TestValue(const A, B: TFloat80; Transcendental: Boolean);
var
  M: TFloat80;
  E: Integer;
  C: string;
begin
  Line('show', A, Show(A));
  TryBinary('add', Add, A, B);
  TryBinary('sub', Sub, A, B);
  TryBinary('mul', Mul, A, B);
  TryBinary('div', Dv, A, B);
  C := '';
  try
    if A < B then C := C + '<';
    if A <= B then C := C + '<=';
    if A = B then C := C + '=';
    if A <> B then C := C + '<>';
    if A >= B then C := C + '>=';
    if A > B then C := C + '>';
  except
    on E: Exception do C := 'EXC';
  end;
  WriteLn(Out, 'cmp ', Hex(A), ' ', Hex(B), ' = ', C);
  TryUnary('neg', Neg, A);
  TryUnary('abs', F80Abs, A);
  TryUnary('dbl', ToDbl, A);
  TryUnary('sgl', ToSgl, A);
  TryUnary('sqrt', F80Sqrt, A);
  TryUnary('int', F80Int, A);
  TryUnary('frac', F80Frac, A);
  TryInt('trunc', A, 0);
  TryInt('round', A, 1);
  TryInt('floor', A, 2);
  TryInt('ceil', A, 3);
  try
    F80Frexp(A, M, E);
    Line('frexp', A, Show(M) + ' ' + IntToStr(E));
  except
    Line('frexp', A, 'EXC');
  end;
  try
    Line('ldexp', A, Show(F80LdExp(A, 37)));
  except
    Line('ldexp', A, 'EXC');
  end;
  if Transcendental then
  begin
    TryUnary('sin', F80Sin, A);
    TryUnary('cos', F80Cos, A);
    TryUnary('tan', F80Tan, A);
    TryUnary('arctan', F80ArcTan, A);
    TryUnary('arcsin', F80ArcSin, A);
    TryUnary('arccos', F80ArcCos, A);
    TryUnary('ln', F80Ln, A);
    TryUnary('log10', F80Log10, A);
    TryUnary('log2', F80Log2, A);
    TryUnary('exp', F80Exp, A);
    TryBinary('power', F80Power, A, B);
    TryBinary('arctan2', F80ArcTan2, A, B);
  end;
end;

function RandomText: string;
var
  n, k, p: Integer;
  e: Integer;
begin
  n := 1 + NextRandom mod 25;
  Result := '';
  for k := 1 to n do
    Result := Result + Chr(Ord('0') + NextRandom mod 10);
  p := NextRandom mod (n + 1);
  if p < n then
    Insert('.', Result, p + 1);
  case NextRandom mod 4 of
    0: e := Integer(NextRandom mod 40) - 20;
    1: e := Integer(NextRandom mod 9900) - 4950;
    2: e := 4900 + Integer(NextRandom mod 40);
  else
    e := -4980 + Integer(NextRandom mod 60);
  end;
  Result := Result + 'E' + IntToStr(e);
  if Odd(NextRandom) then
    Result := '-' + Result;
end;

procedure TestText(const S: string);
var
  V: TFloat80;
begin
  if TryStrToFloat80(S, V, FS) then
    WriteLn(Out, 'text "', S, '" = ', Show(V))
  else
    WriteLn(Out, 'text "', S, '" = invalid');
end;

const
  TEXTS: array[0..23] of string = ('0', '1', '-1', '0.1', '0.5', '2.5', '3.14159265358979324',
    '1e10', '1E-10', '123456789012345678', '1234567890123456789', '12345678901234567890123',
    '1.18973149535723177E4932', '3.6E-4951', '1e5000', '-1e-5000', '7.', '.5', 'abc', '',
    ' 42 ', '1e', '2.2250738585072014E-308', '9007199254740993');

var
  i: Integer;
  M: QWord;
  E: Word;
  A, B: TFloat80;
  Special: array of TFloat80;
  Plain: Boolean;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Assign(Out, '');
  if ParamCount > 0 then
    Assign(Out, ParamStr(1));
  Rewrite(Out);
  Plain := FindCmdLineSwitch('plain');
  SetLength(Special, 0);
  for A in [Make(0, 0), Make(0, $8000), Make(1, 0), Make(QWord($8000000000000000), $3FFF),
    Make(QWord($8000000000000000), $BFFF), Make(QWord($C000000000000000), $4000),
    Make(QWord($FFFFFFFFFFFFFFFF), $7FFE), Make(QWord($8000000000000000), $0001),
    Make(QWord($8000000000000000), $7FFF), Make(QWord($8000000000000000), $FFFF),
    Make(QWord($C000000000000000), $FFFF), Make(QWord($4000000000000000), $3FFF),
    Make(QWord($CCCCCCCCCCCCCCCD), $3FFB), Make(QWord($8000000000000000), $403E),
    Make(QWord($FFFFFFFFFFFFFFFF), $403D), Make(QWord($C90FDAA22168C235), $4000)] do
  begin
    SetLength(Special, Length(Special) + 1);
    Special[High(Special)] := A;
  end;
  for i := 0 to High(Special) do
    TestValue(Special[i], Special[(i + 3) mod Length(Special)], not Plain);
  // normal numbers in a small range (meaningful for the functions) and
  // random bits of all kinds
  for i := 1 to 300 do
  begin
    // one call per statement: the order of the operands is not fixed
    M := NextRandom or QWord($8000000000000000);
    E := $3FF0 + NextRandom mod 32;
    E := E or (NextRandom and 1) shl 15;
    A := Make(M, E);
    M := NextRandom or QWord($8000000000000000);
    E := $3FF0 + NextRandom mod 32;
    B := Make(M, E);
    TestValue(A, B, not Plain);
  end;
  for i := 1 to 300 do
  begin
    M := NextRandom;
    E := Word(NextRandom);
    A := Make(M, E);
    M := NextRandom;
    E := Word(NextRandom);
    B := Make(M, E);
    TestValue(A, B, False);
  end;
  for i := 0 to High(TEXTS) do
    TestText(TEXTS[i]);
  // random texts: 1 to 25 digits, a point somewhere, exponents of all sizes
  for i := 1 to 400 do
    TestText(RandomText);
  WriteLn(Out, '  DIGITS count: ', Mismatch);
  Close(Out);
end.
