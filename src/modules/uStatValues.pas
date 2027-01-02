(*
  Tiny Hexer - exact numbers of the statistics dialog
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the count, sum, minimum and maximum of the values of the statistics dialog,
  without the lcl and without the host (the unit tests use it directly):
  integers are summed up in 192 bits (exact for all 128 bit values a file can
  hold), floats in TFloat80 with the compensation of Neumaier.
  minimum and maximum keep the values themselves. the texts give all digits of
  an integer and the shortest decimal text that reads back as the same float.
*)

unit uStatValues;

{$mode delphi}

interface

uses
  SysUtils, Math, THFloat80, THDataTypes;

type
  // the data as values of a type that has numbers (TDataType.Kind)
  TStatData = record
  private
    function Bytes(Index: Int64; var Buf: TDataBytes): PByte;
  public
    Data: PByte;
    Count: Int64;
    DataType: TDataType;
    BigEndian: Boolean;
    procedure Init(AData: PByte; ASize: Int64; AType: TDataType; ABigEndian: Boolean);
    // False if the bytes are no value of the type (bcd)
    function Whole(Index: Int64; out V: TWholeNumber): Boolean;
    // nan if the bytes are no value of the type
    function Float(Index: Int64): TFloat80;
    // any type in double: nan as above, +-infinity beyond its range
    function Number(Index: Int64): Double;
  end;

  TStatNumbers = record
    IsWhole: Boolean;
    Count: Int64;                     // all values, also those that are no number
    WholeSum, WholeMin, WholeMax: TWholeNumber;
    FltSum, FltComp: TFloat80;        // the sum and its compensation
    FltMin, FltMax: TFloat80;
    HasMinMax: Boolean;               // a value (not a nan) was added
    SumValid: Boolean;                // only numbers, no infinity, no overflow
  end;

// an 80 bit float with the integer bit cleared but an exponent (unnormal,
// pseudo nan, pseudo infinity) is no number: every calculation with it raises
// EInvalidOp; it gives a nan, any other value stays (by the bits, no fpu)
function StatF80Number(const E: TFloat80): TFloat80;
// S := S + V, without a check: 2^63 values of 128 bits fit
procedure WholeAdd(var S: TWholeNumber; const V: TWholeNumber); inline;
function WholeCompare(const A, B: TWholeNumber): Integer;
// all decimal digits, '-' for a negative value
function WholeText(const V: TWholeNumber): string;
// rounded
function WholeToF80(const V: TWholeNumber): TFloat80;
function WholeToDouble(const V: TWholeNumber): Double;

procedure StatInit(var N: TStatNumbers; IsWhole: Boolean);
procedure StatAddWhole(var N: TStatNumbers; const V: TWholeNumber);
// a value that is no number
procedure StatAddInvalid(var N: TStatNumbers);
procedure StatAddFloat(var N: TStatNumbers; const V: TFloat80);
// the sum as TFloat80 (integers: rounded; floats: with the compensation)
function StatSumF80(const N: TStatNumbers): TFloat80;
// the arithmetic mean in double; False without values, with an invalid sum or
// outside of the double range
function StatMean(const N: TStatNumbers; out Mean: Double): Boolean;

// TFloat80 to double without an exception: beyond the double range +-infinity,
// below it 0 or a denormal
function StatF80ToDouble(const X: TFloat80): Double;
// the shortest text that reads back as X in the type T, nil for 80 bits: '.' as the
// decimal separator, an exponent as 'E-5' or 'E15' (no '+'); 'NAN', 'INF',
// '-INF', and '0' for both zeros
function StatFloatText(const X: TFloat80; T: TFloatType = nil): string;
// the value (-)0.Digits * 10^Exp10 as text (Digits without trailing zeros):
// plainly for -4 < Exp10 <= 15, else as d.ddd E n
function StatDigitsText(Neg: Boolean; const Digits: string; Exp10: Integer): string;

// the texts of the dialog, '' when there is nothing to show
function StatSumText(const N: TStatNumbers): string;
function StatMinText(const N: TStatNumbers; T: TFloatType = nil): string;
function StatMaxText(const N: TStatNumbers; T: TFloatType = nil): string;

implementation

uses
  THBigNum;

const
  INT_BIT = QWord($8000000000000000);

function BitsExp(const X: TFloat80): Word; inline;
begin
  Result := PWord(PByte(@X) + 8)^ and $7FFF;
end;

function BitsNeg(const X: TFloat80): Boolean; inline;
begin
  Result := PWord(PByte(@X) + 8)^ and $8000 <> 0;
end;

function BitsMant(const X: TFloat80): QWord; inline;
begin
  Result := PQWord(@X)^;
end;

function StatF80Number(const E: TFloat80): TFloat80;
begin
  if (BitsExp(E) <> 0) and (BitsMant(E) and INT_BIT = 0) then
    Result := F80Nan
  else
    Result := E;
end;

{ ---------------------------------------------------------------------------
  whole numbers of 192 bits }

{$PUSH}{$Q-}{$R-}
procedure WholeAdd(var S: TWholeNumber; const V: TWholeNumber); inline;
var
  A, C: QWord;
begin
  A := S[0] + V[0];
  C := Ord(A < V[0]);
  S[0] := A;
  A := S[1] + C;
  C := Ord(A < C);
  A := A + V[1];
  C := C + Ord(A < V[1]);
  S[1] := A;
  S[2] := S[2] + V[2] + C;
end;

// V := |V|, True for a negative value
function WholeAbs(var V: TWholeNumber): Boolean;
var
  i: Integer;
  C: QWord;
begin
  Result := V[2] shr 63 <> 0;
  if not Result then
    Exit;
  C := 1;
  for i := 0 to 2 do
  begin
    V[i] := not V[i] + C;
    C := Ord((C <> 0) and (V[i] = 0));
  end;
end;

// the amount as bits
function WholeBin(V: TWholeNumber; out Neg: Boolean): TBin;
begin
  Neg := WholeAbs(V);
  Result := nil;
  SetLength(Result, 6);
  Move(V, Result[0], SizeOf(V));
  BinTrim(Result);
end;
{$POP}

function WholeCompare(const A, B: TWholeNumber): Integer;
begin
  if A[2] <> B[2] then
    Result := Ord(Int64(A[2]) > Int64(B[2])) * 2 - 1
  else if A[1] <> B[1] then
    Result := Ord(A[1] > B[1]) * 2 - 1
  else if A[0] <> B[0] then
    Result := Ord(A[0] > B[0]) * 2 - 1
  else
    Result := 0;
end;

function WholeText(const V: TWholeNumber): string;
var
  A: TBin;
  Neg: Boolean;
begin
  A := WholeBin(V, Neg);
  Result := '';
  repeat
    Result := Format('%.9d', [BinDivMod(A, 1000000000)]) + Result;
  until Length(A) = 0;
  while (Length(Result) > 1) and (Result[1] = '0') do
    Delete(Result, 1, 1);
  if Neg then
    Result := '-' + Result;
end;

// a number of 64 bits with a sign
function IsInt64(const V: TWholeNumber): Boolean; inline;
begin
  Result := (V[1] = V[2]) and (V[1] = QWord(SarInt64(Int64(V[0]), 63)));
end;

function WholeToF80(const V: TWholeNumber): TFloat80;
var
  A: TWholeNumber;
  Neg: Boolean;
begin
  if IsInt64(V) then
    Exit(Int64(V[0]));
  // the amount: with the parts of a negative value a rounded addition would
  // lose most of the digits
  A := V;
  Neg := WholeAbs(A);
  Result := F80LdExp(TFloat80(A[2]), 128) + (F80LdExp(TFloat80(A[1]), 64) + TFloat80(A[0]));
  if Neg then
    Result := -Result;
end;

function WholeToDouble(const V: TWholeNumber): Double;
begin
  if IsInt64(V) then
    Result := Int64(V[0])
  else
    Result := F80ToDouble(WholeToF80(V));
end;

{ ---------------------------------------------------------------------------
  count, sum, minimum and maximum }

procedure StatInit(var N: TStatNumbers; IsWhole: Boolean);
begin
  FillChar(N, SizeOf(N), 0);   // the zero bits are 0 in TFloat80 as well
  N.IsWhole := IsWhole;
  N.SumValid := True;
end;

procedure StatAddWhole(var N: TStatNumbers; const V: TWholeNumber);
begin
  WholeAdd(N.WholeSum, V);
  if not N.HasMinMax then
  begin
    N.WholeMin := V;
    N.WholeMax := V;
    N.HasMinMax := True;
  end
  else if WholeCompare(V, N.WholeMin) < 0 then
    N.WholeMin := V
  else if WholeCompare(V, N.WholeMax) > 0 then
    N.WholeMax := V;
  Inc(N.Count);
end;

procedure StatAddInvalid(var N: TStatNumbers);
begin
  Inc(N.Count);
  N.SumValid := False;
end;

procedure StatAddFloat(var N: TStatNumbers; const V: TFloat80);
var
  T: TFloat80;
begin
  Inc(N.Count);
  // a nan is no number: no minimum, no maximum, and no sum (the fpu would
  // report every compare with it)
  if F80IsNan(V) then
  begin
    N.SumValid := False;
    Exit;
  end;
  if not N.HasMinMax then
  begin
    N.FltMin := V;
    N.FltMax := V;
    N.HasMinMax := True;
  end
  else if V < N.FltMin then
    N.FltMin := V
  else if V > N.FltMax then
    N.FltMax := V;
  if not N.SumValid then
    Exit;
  if F80IsInfinite(V) then
  begin
    N.SumValid := False;
    Exit;
  end;
  // the summation of Neumaier: the compensation collects what the rounding
  // of each addition loses
  try
    T := N.FltSum + V;
    if F80Abs(N.FltSum) >= F80Abs(V) then
      N.FltComp := N.FltComp + ((N.FltSum - T) + V)
    else
      N.FltComp := N.FltComp + ((V - T) + N.FltSum);
    N.FltSum := T;
  except
    on EOverflow do
      N.SumValid := False;
  end;
end;

function StatSumF80(const N: TStatNumbers): TFloat80;
begin
  if N.IsWhole then
    Result := WholeToF80(N.WholeSum)
  else
  try
    Result := N.FltSum + N.FltComp;
  except
    // the rounded sum without the compensation, at the end of the range
    on EOverflow do
      Result := N.FltSum;
  end;
end;

function StatMean(const N: TStatNumbers; out Mean: Double): Boolean;
var
  M: TFloat80;
begin
  Result := False;
  Mean := 0;
  if (N.Count = 0) or not N.SumValid then
    Exit;
  try
    M := StatSumF80(N) / TFloat80(N.Count);
    if F80IsNan(M) or F80IsInfinite(M) then
      Exit;
    Mean := F80ToDouble(M);
    Result := True;
  except
    on EMathError do
    begin
      Mean := 0;
      Result := False;
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  texts }

function StatF80ToDouble(const X: TFloat80): Double;
begin
  if F80IsNan(X) then
    Result := NaN
  else if F80IsInfinite(X) then
  begin
    if BitsNeg(X) then
      Result := NegInfinity
    else
      Result := Infinity;
  end
  else
  try
    // an underflow is not reported (status mask 0Dh): 0 or a denormal
    Result := F80ToDouble(X);
  except
    on EOverflow do
      if BitsNeg(X) then
        Result := NegInfinity
      else
        Result := Infinity;
  end;
end;

function StatDigitsText(Neg: Boolean; const Digits: string; Exp10: Integer): string;
var
  N: Integer;
begin
  N := Length(Digits);
  if (Exp10 > -4) and (Exp10 <= 15) then
  begin
    if Exp10 <= 0 then
      Result := '0.' + StringOfChar('0', -Exp10) + Digits
    else if Exp10 >= N then
      Result := Digits + StringOfChar('0', Exp10 - N)
    else
      Result := Copy(Digits, 1, Exp10) + '.' + Copy(Digits, Exp10 + 1, MaxInt);
  end
  else
  begin
    Result := Digits[1];
    if N > 1 then
      Result := Result + '.' + Copy(Digits, 2, MaxInt);
    Result := Result + 'E' + IntToStr(Exp10 - 1);
  end;
  if Neg then
    Result := '-' + Result;
end;

function StatFloatText(const X: TFloat80; T: TFloatType = nil): string;
var
  V, A: TFloat80;
  D: string;
  E: Integer;
begin
  V := StatF80Number(X);
  if F80IsNan(V) then
    Exit('NAN');
  if F80IsInfinite(V) then
  begin
    if BitsNeg(V) then
      Exit('-INF');
    Exit('INF');
  end;
  if (BitsExp(V) = 0) and (BitsMant(V) = 0) then
    Exit('0');
  // the magnitude by the bits (no fpu: a pseudo-denormal stays as it is)
  A := V;
  PWord(PByte(@A) + 8)^ := PWord(PByte(@A) + 8)^ and $7FFF;
  ShortestDigits(A, T, D, E);
  Result := StatDigitsText(BitsNeg(V), D, E);
end;

function StatSumText(const N: TStatNumbers): string;
begin
  Result := '';
  if (N.Count = 0) or not N.SumValid then
    Exit;
  if N.IsWhole then
    Result := WholeText(N.WholeSum)
  else
    Result := StatFloatText(StatSumF80(N));
end;

function StatMinText(const N: TStatNumbers; T: TFloatType = nil): string;
begin
  Result := '';
  if not N.HasMinMax then
    Exit;
  if N.IsWhole then
    Result := WholeText(N.WholeMin)
  else
    Result := StatFloatText(N.FltMin, T);
end;

function StatMaxText(const N: TStatNumbers; T: TFloatType = nil): string;
begin
  Result := '';
  if not N.HasMinMax then
    Exit;
  if N.IsWhole then
    Result := WholeText(N.WholeMax)
  else
    Result := StatFloatText(N.FltMax, T);
end;

{ ---------------------------------------------------------------------------
  reading the data }

procedure TStatData.Init(AData: PByte; ASize: Int64; AType: TDataType; ABigEndian: Boolean);
begin
  Data := AData;
  DataType := AType;
  Count := ASize div AType.Size;
  BigEndian := ABigEndian and (AType.Size > 1);
end;

function TStatData.Bytes(Index: Int64; var Buf: TDataBytes): PByte;
begin
  Result := Data + Index * DataType.Size;
  if BigEndian then
  begin
    Move(Result^, Buf, DataType.Size);
    DataType.ChangeOrder(Buf);
    Result := @Buf;
  end;
end;

function TStatData.Whole(Index: Int64; out V: TWholeNumber): Boolean;
var
  Buf: TDataBytes;
  P: PByte;
begin
  P := Bytes(Index, Buf);
  Result := DataType.Valid(P^);
  if Result then
    DataType.GetWhole(P^, V);
end;

function TStatData.Float(Index: Int64): TFloat80;
var
  Buf: TDataBytes;
  P: PByte;
begin
  P := Bytes(Index, Buf);
  if DataType.Valid(P^) then
    Result := DataType.ToFloat80(P^)
  else
    Result := F80Nan;
end;

function TStatData.Number(Index: Int64): Double;
var
  V: TWholeNumber;
  Buf: TDataBytes;
begin
  if DataType.ToDouble(Bytes(Index, Buf)^, Result) then
    Exit;
  if DataType.Kind <> nkWhole then
    Result := StatF80ToDouble(Float(Index))
  else if Whole(Index, V) then
    Result := WholeToDouble(V)
  else
    Result := NaN;
end;

end.
