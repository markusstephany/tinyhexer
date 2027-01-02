(*
  Tiny Hexer - whole numbers of the scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ calculates with numbers from -2^63 to 2^64-1, where a QWORD takes part. a
  result out of this range is cut to 64 bits }
unit uScriptInt;

{$mode delphi}{$H+}

interface

type
  TScriptInt = record
    Neg: Boolean;
    Mag: QWord; // without the sign
  end;

function IntOf(Value: Int64): TScriptInt;
function IntOfQWord(Value: QWord): TScriptInt;
// the lower 64 bits
function IntBits(const A: TScriptInt): QWord;

function IntNeg(const A: TScriptInt): TScriptInt;
function IntAdd(const A, B: TScriptInt): TScriptInt;
function IntSub(const A, B: TScriptInt): TScriptInt;
function IntMul(const A, B: TScriptInt): TScriptInt;
// towards zero, the rest has the sign of A, as with Int64
function IntDiv(const A, B: TScriptInt): TScriptInt;
function IntMod(const A, B: TScriptInt): TScriptInt;
function IntPow(const A: TScriptInt; Exponent: QWord): TScriptInt;
// below 0, 0, above 0
function IntCompare(const A, B: TScriptInt): Integer;

implementation

{$Q-}{$R-}

function Make(Neg: Boolean; Mag: QWord): TScriptInt;
begin
  Result.Neg := Neg and (Mag <> 0);
  Result.Mag := Mag;
end;

function IntOf(Value: Int64): TScriptInt;
begin
  if Value < 0 then
    Result := Make(True, QWord(-Value))
  else
    Result := Make(False, QWord(Value));
end;

function IntOfQWord(Value: QWord): TScriptInt;
begin
  Result := Make(False, Value);
end;

function IntBits(const A: TScriptInt): QWord;
begin
  if A.Neg then
    Result := QWord(-Int64(A.Mag))
  else
    Result := A.Mag;
end;

function IntNeg(const A: TScriptInt): TScriptInt;
begin
  Result := Make(not A.Neg, A.Mag);
end;

function IntAdd(const A, B: TScriptInt): TScriptInt;
begin
  if A.Neg = B.Neg then
    Result := Make(A.Neg, A.Mag + B.Mag)
  else if A.Mag >= B.Mag then
    Result := Make(A.Neg, A.Mag - B.Mag)
  else
    Result := Make(B.Neg, B.Mag - A.Mag);
end;

function IntSub(const A, B: TScriptInt): TScriptInt;
begin
  Result := IntAdd(A, IntNeg(B));
end;

function IntMul(const A, B: TScriptInt): TScriptInt;
begin
  Result := Make(A.Neg <> B.Neg, A.Mag * B.Mag);
end;

function IntDiv(const A, B: TScriptInt): TScriptInt;
begin
  Result := Make(A.Neg <> B.Neg, A.Mag div B.Mag);
end;

function IntMod(const A, B: TScriptInt): TScriptInt;
begin
  Result := Make(A.Neg, A.Mag mod B.Mag);
end;

function IntPow(const A: TScriptInt; Exponent: QWord): TScriptInt;
var
  Base: TScriptInt;
begin
  Result := IntOfQWord(1);
  Base := A;
  while Exponent > 0 do
  begin
    if Odd(Exponent) then
      Result := IntMul(Result, Base);
    Base := IntMul(Base, Base);
    Exponent := Exponent shr 1;
  end;
end;

function IntCompare(const A, B: TScriptInt): Integer;
begin
  if A.Neg <> B.Neg then
    Result := 1
  else if A.Mag = B.Mag then
    Exit(0)
  else if (A.Mag > B.Mag) then
    Result := 1
  else
    Result := -1;
  if A.Neg then
    Result := -Result;
end;

end.
