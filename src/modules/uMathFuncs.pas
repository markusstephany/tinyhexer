(*
  Tiny Hexer - module: mathematical functions for scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uMathFuncs;

{$mode delphi}

interface

uses
  uModules, uPlugins;

type
  TMathFuncs = class(TModule)
  private
    FFuncs: array of TObject; // one per entry of the table
    procedure Max(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure Min(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure Random(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
    procedure SetRandom(Sender: TCustomPlugin; const Value: TPluginVar);
  public
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

implementation

uses
  SysUtils, Math, THFloat80, THDataTypes, uCmdEffect, uExpression, uScriptInt;

type
  { a function of one number, at least one of these. an integer goes to I or
    IF_ if there is one, otherwise to F or FI. IF_ alone takes no float }
  TMathEntry = record
    Name: string;
    F: function(const X: TFloat80): TFloat80;
    I: function(const X: Int64): Int64;
    FI: function(const X: TFloat80): Int64;
    IF_: function(const X: Int64): TFloat80;
    // for a QWORD, nil if the others can do it
    U: function(const X: QWord): QWord;
  end;

  TMathFunc = class
    Entry: TMathEntry;
    procedure Get(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
  end;

function AbsInt(const X: Int64): Int64;
begin
  Result := Abs(X);
end;

function Cot(const X: TFloat80): TFloat80;
begin
  Result := F80FromInt64(1) / F80Tan(X);
end;

function OddInt(const X: Int64): Int64;
begin
  Result := Ord(Odd(X));
end;

function SignInt(const X: Int64): Int64;
begin
  Result := Sign(X);
end;

function SameQWord(const X: QWord): QWord;
begin
  Result := X;
end;

function SignQWord(const X: QWord): QWord;
begin
  Result := Ord(X > 0);
end;

function SignFloat(const X: TFloat80): TFloat80;
begin
  if X > F80FromInt64(0) then
    Result := Int64(1)
  else if X < F80FromInt64(0) then
    Result := Int64(-1)
  else
    Result := Int64(0);
end;

// the ibm numbers are the low bytes of an integer
function Ibm4ToFloat(const X: Int64): TFloat80;
var
  N: Int64;
  S: Single absolute N;
begin
  N := X;
  try
    Result := IBMSingleToIEEESingle(S);
  except
    Result := NaN;
  end;
end;

function Ibm8ToFloat(const X: Int64): TFloat80;
var
  N: Int64;
  D: Double absolute N;
begin
  N := X;
  try
    Result := IBMDoubleToIEEEDouble(D);
  except
    Result := NaN;
  end;
end;

function FloatToIbm4(const X: TFloat80): Int64;
var
  N: Int64;
  S: Single absolute N;
begin
  N := 0;
  try
    S := IEEESingleToIBMSingle(X);
  except
    S := IEEESingleToIBMSingle(NaN);
  end;
  Result := N;
end;

function FloatToIbm8(const X: TFloat80): Int64;
var
  N: Int64;
  D: Double absolute N;
begin
  try
    D := IEEEDoubleToIBMDouble(X);
  except
    D := IEEEDoubleToIBMDouble(NaN);
  end;
  Result := N;
end;

const
  ENTRIES: array[0..23] of TMathEntry = (
    (Name: 'SIN'; F: F80Sin; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'COS'; F: F80Cos; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'TAN'; F: F80Tan; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'ABS'; F: F80Abs; I: AbsInt; FI: nil; IF_: nil; U: SameQWord),
    (Name: 'ARCCOS'; F: F80ArcCos; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'ARCSIN'; F: F80ArcSin; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'ARCTAN'; F: F80ArcTan; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'COT'; F: Cot; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'EXP'; F: F80Exp; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'FRAC'; F: F80Frac; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'CEIL'; F: nil; I: nil; FI: F80Ceil; IF_: nil; U: SameQWord),
    (Name: 'INT'; F: F80Int; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'LOGN'; F: F80Ln; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'LOG10'; F: F80Log10; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'SQRT'; F: F80Sqrt; I: nil; FI: nil; IF_: nil; U: nil),
    (Name: 'IBM4TOFLOAT'; F: nil; I: nil; FI: nil; IF_: Ibm4ToFloat; U: nil),
    (Name: 'IBM8TOFLOAT'; F: nil; I: nil; FI: nil; IF_: Ibm8ToFloat; U: nil),
    (Name: 'FLOATTOIBM4'; F: nil; I: nil; FI: FloatToIbm4; IF_: nil; U: nil),
    (Name: 'FLOATTOIBM8'; F: nil; I: nil; FI: FloatToIbm8; IF_: nil; U: nil),
    (Name: 'FLOOR'; F: nil; I: nil; FI: F80Floor; IF_: nil; U: SameQWord),
    (Name: 'ODD'; F: nil; I: OddInt; FI: nil; IF_: nil; U: nil),
    (Name: 'ROUND'; F: nil; I: nil; FI: F80Round; IF_: nil; U: SameQWord),
    (Name: 'SIGN'; F: SignFloat; I: SignInt; FI: nil; IF_: nil; U: SignQWord),
    (Name: 'TRUNC'; F: nil; I: nil; FI: F80Trunc; IF_: nil; U: SameQWord));

{ a number of a script; True for an integer. text is a type mismatch, also if it
  is a number }
function GetNumber(Sender: TCustomPlugin; const V: TPluginVar; out I: Int64;
  out F: TFloat80): Boolean;
begin
  I := 0;
  F := Int64(0);
  Result := V.Kind in [vkByte, vkWord, vkLongWord, vkSigByte, vkSigWord,
    vkSigLongWord, vkSigQWord, vkQWord, vkFile];
  if Result then
  begin
    I := Sender.OrdinalVarValue(V);
    if V.Kind = vkQWord then
      F := F80FromQWord(V.Q_Value)
    else
      F := I;
  end
  else if V.Kind in [vkSingle, vkDouble, vkExtended] then
    F := Sender.FloatVarValue(V)
  else
    Sender.TypeMismatchError;
end;

procedure SetInt(var Res: TPluginVar; const Value: Int64);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkSigQWord;
  Res.SQ_Value := Value;
end;

procedure SetQWord(var Res: TPluginVar; const Value: QWord);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkQWord;
  Res.Q_Value := Value;
end;

procedure SetFloat(var Res: TPluginVar; const Value: TFloat80);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkExtended;
  Res.FE_Value := Value;
end;

procedure TMathFunc.Get(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  IsInt: Boolean;
  X: Int64;
  Y: TFloat80;
begin
  IsInt := GetNumber(Sender, Args[0], X, Y);
  if not IsInt and not Assigned(Entry.F) and not Assigned(Entry.FI) then
    Sender.TypeMismatchError;
  try
    if (Args[0].Kind = vkQWord) and Assigned(Entry.U) then
      SetQWord(Res, Entry.U(Args[0].Q_Value))
    else if IsInt and Assigned(Entry.I) then
      SetInt(Res, Entry.I(X))
    else if IsInt and Assigned(Entry.IF_) then
      SetFloat(Res, Entry.IF_(X))
    else if Assigned(Entry.F) then
      SetFloat(Res, Entry.F(Y))
    else
      SetInt(Res, Entry.FI(Y));
  except
    Sender.FloatError;
  end;
end;

// of the result, for the check of the script before it runs
function KindOf(const Entry: TMathEntry): TPluginVarKind;
begin
  if Assigned(Entry.F) and Assigned(Entry.I) then
    Result := vk_Unknown
  else if Assigned(Entry.F) or Assigned(Entry.IF_) then
    Result := vkExtended
  else
    Result := vkLongWord;
end;

{ TMathFuncs }

class function TMathFuncs.Name: string;
begin
  Result := 'math';
end;

procedure TMathFuncs.Start;
var
  i: Integer;
  F: TMathFunc;
begin
  SetLength(FFuncs, Length(ENTRIES));
  for i := 0 to High(ENTRIES) do
  begin
    F := TMathFunc.Create;
    F.Entry := ENTRIES[i];
    FFuncs[i] := F;
  end;
end;

procedure TMathFuncs.Stop;
var
  F: TObject;
begin
  for F in FFuncs do
    F.Free;
  FFuncs := nil;
end;

procedure TMathFuncs.AddFunctions(Script: TCustomPlugin);
var
  F: TObject;
begin
  for F in FFuncs do
    with TMathFunc(F) do
      Script.AddExtFunc(Entry.Name, 1, 1, KindOf(Entry), Get, nil, [ceCompute]);
  Script.AddExtFunc('MAX', 2, 2, vk_Unknown, Max, nil, [ceCompute]);
  Script.AddExtFunc('MIN', 2, 2, vk_Unknown, Min, nil, [ceCompute]);
  Script.AddExtFunc('FRANDOM', 0, 0, vkExtended, Random, SetRandom, [ceCompute]);
end;

// the larger (Order 1) or smaller one (-1) of two integers
procedure SetOneOf(Sender: TCustomPlugin; var Res: TPluginVar; const Args: TPluginVars;
  Order: Integer);
var
  A, B: TScriptInt;
begin
  A := Sender.ScriptIntValue(Args[0]);
  B := Sender.ScriptIntValue(Args[1]);
  if IntCompare(A, B) * Order < 0 then
    A := B;
  if A.Neg then
    SetInt(Res, Int64(IntBits(A)))
  else
    SetQWord(Res, A.Mag);
end;

procedure TMathFuncs.Max(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  I1, I2: Int64;
  F1, F2: TFloat80;
  Int1, Int2: Boolean;
begin
  Int1 := GetNumber(Sender, Args[0], I1, F1);
  Int2 := GetNumber(Sender, Args[1], I2, F2);
  if Int1 and Int2 and ((Args[0].Kind = vkQWord) or (Args[1].Kind = vkQWord)) then
    SetOneOf(Sender, Res, Args, 1)
  else if Int1 and Int2 then
    SetInt(Res, Math.Max(I1, I2))
  else if F1 > F2 then
    SetFloat(Res, F1)
  else
    SetFloat(Res, F2);
end;

procedure TMathFuncs.Min(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  I1, I2: Int64;
  F1, F2: TFloat80;
  Int1, Int2: Boolean;
begin
  Int1 := GetNumber(Sender, Args[0], I1, F1);
  Int2 := GetNumber(Sender, Args[1], I2, F2);
  if Int1 and Int2 and ((Args[0].Kind = vkQWord) or (Args[1].Kind = vkQWord)) then
    SetOneOf(Sender, Res, Args, -1)
  else if Int1 and Int2 then
    SetInt(Res, Math.Min(I1, I2))
  else if F1 < F2 then
    SetFloat(Res, F1)
  else
    SetFloat(Res, F2);
end;

procedure TMathFuncs.Random(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  SetFloat(Res, System.Random);
end;

// the start of the random numbers, also of the script function RANDOM
procedure TMathFuncs.SetRandom(Sender: TCustomPlugin; const Value: TPluginVar);
var
  I: Int64;
  F: TFloat80;
  Low: LongInt absolute F;
begin
  if GetNumber(Sender, Value, I, F) then
    RandSeed := LongInt(I)
  else
    RandSeed := Low;
end;

initialization
  RegisterModule(TMathFuncs);

end.
