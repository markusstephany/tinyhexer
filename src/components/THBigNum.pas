(*
  Tiny Hexer - big numbers
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ whole numbers of any size, for the exact way between text and the large
  floating point and integer types (THFloat80, THWideTypes) }
unit THBigNum;

{$mode delphi}{$H+}

interface

type
  TBin = array of LongWord;   // base 2^32, the lowest word first; 0 is empty

procedure BinTrim(var A: TBin);
// A := A * M + Add
procedure BinMulAdd(var A: TBin; M, Add: LongWord);
// A := A div M, the rest is the result
function BinDivMod(var A: TBin; M: LongWord): LongWord;
// number of bits without leading zeros
function BinBits(const A: TBin): Integer;
function BinBit(const A: TBin; N: Integer): Boolean;
// any bit below N set?
function BinAnyBelow(const A: TBin; N: Integer): Boolean;
function BinShl(const A: TBin; N: Integer): TBin;
function BinCompare(const A, B: TBin): Integer;
procedure BinSub(var A: TBin; const B: TBin);   // A >= B

{ the top bits of N * 10^Exp10: Q holds at least MinBits bits, the value is
  (Q + Rest) * 2^Shift with 0 <= Rest < 1 (Sticky: Rest <> 0) }
procedure ExactBits(const N: TBin; Exp10, MinBits: Integer; out Q: TBin; out Shift: Integer;
  out Sticky: Boolean);

{ Count decimal digits of M * 2^K: the value is 0.Digits * 10^Exponent, rounded
  to the nearest (a tie away from zero, as Str) }
procedure ExactDecimal(M: TBin; K, Count: Integer; out Digits: string; out Exponent: Integer);

{ [+-]digits[separator digits][E[+-]digits], blanks around are allowed. the value
  is N * 10^Exp10, N has Digits digits. after MaxDigits digits More only tells
  whether one of the others is not 0. False for an invalid text }
function TextToDecimal(const S: string; DecimalSeparator: Char; MaxDigits: Integer;
  out Neg: Boolean; out N: TBin; out Digits, Exp10: Integer; out More: Boolean): Boolean;

{ the text of 0.D * 10^X without zeros at the end; with an exponent for more than
  MaxDigits digits before the separator and for very small values }
function DecimalToText(D: string; X, MaxDigits: Integer; Neg: Boolean;
  DecimalSeparator: Char): string;

implementation

uses
  SysUtils;

procedure BinTrim(var A: TBin);
var
  L: Integer;
begin
  L := Length(A);
  while (L > 0) and (A[L - 1] = 0) do
    Dec(L);
  SetLength(A, L);
end;

procedure BinMulAdd(var A: TBin; M, Add: LongWord);
var
  i: Integer;
  C: QWord;
begin
  C := Add;
  for i := 0 to High(A) do
  begin
    C := QWord(A[i]) * M + C;
    A[i] := LongWord(C);
    C := C shr 32;
  end;
  if C <> 0 then
  begin
    SetLength(A, Length(A) + 1);
    A[High(A)] := LongWord(C);
  end;
end;

function BinBits(const A: TBin): Integer;
var
  W: LongWord;
begin
  Result := 0;
  if Length(A) = 0 then
    Exit;
  W := A[High(A)];
  Result := High(A) * 32;
  while W <> 0 do
  begin
    Inc(Result);
    W := W shr 1;
  end;
end;

function BinBit(const A: TBin; N: Integer): Boolean;
begin
  Result := (N >= 0) and (N shr 5 < Length(A)) and (A[N shr 5] and (LongWord(1) shl (N and 31)) <> 0);
end;

function BinAnyBelow(const A: TBin; N: Integer): Boolean;
var
  i: Integer;
begin
  Result := False;
  if N <= 0 then
    Exit;
  for i := 0 to (N - 1) shr 5 do
    if i < Length(A) then
    begin
      if (i < (N - 1) shr 5) and (A[i] <> 0) then
        Exit(True);
      if (i = (N - 1) shr 5) and (A[i] and (LongWord($FFFFFFFF) shr (31 - ((N - 1) and 31))) <> 0) then
        Exit(True);
    end;
end;

function BinShl(const A: TBin; N: Integer): TBin;
var
  W, B, i: Integer;
  C: QWord;
begin
  W := N shr 5;
  B := N and 31;
  Result := nil;
  SetLength(Result, Length(A) + W + 1);
  for i := 0 to High(Result) do
    Result[i] := 0;
  for i := 0 to High(A) do
  begin
    C := QWord(A[i]) shl B;
    Result[i + W] := Result[i + W] or LongWord(C);
    Result[i + W + 1] := LongWord(C shr 32);
  end;
  BinTrim(Result);
end;

function BinCompare(const A, B: TBin): Integer;
var
  i: Integer;
begin
  if Length(A) <> Length(B) then
    Exit(Ord(Length(A) > Length(B)) * 2 - 1);
  for i := High(A) downto 0 do
    if A[i] <> B[i] then
      Exit(Ord(A[i] > B[i]) * 2 - 1);
  Result := 0;
end;

procedure BinSub(var A: TBin; const B: TBin);
var
  i: Integer;
  D: Int64;
  Borrow: Int64;
begin
  Borrow := 0;
  for i := 0 to High(A) do
  begin
    D := Int64(A[i]) - Borrow;
    if i <= High(B) then
      D := D - B[i];
    if D < 0 then
    begin
      Inc(D, Int64(1) shl 32);
      Borrow := 1;
    end
    else
      Borrow := 0;
    A[i] := LongWord(D);
  end;
  BinTrim(A);
end;

function BinDivMod(var A: TBin; M: LongWord): LongWord;
var
  i: Integer;
  C: QWord;
begin
  C := 0;
  for i := High(A) downto 0 do
  begin
    C := (C shl 32) or A[i];
    A[i] := LongWord(C div M);
    C := C mod M;
  end;
  BinTrim(A);
  Result := LongWord(C);
end;

procedure ExactBits(const N: TBin; Exp10, MinBits: Integer; out Q: TBin; out Shift: Integer;
  out Sticky: Boolean);
var
  D, R, DS: TBin;
  i, S, T, QB: Integer;
begin
  if Exp10 >= 0 then
  begin
    Q := Copy(N);
    for i := 1 to Exp10 do
      BinMulAdd(Q, 10, 0);
    Shift := 0;
    Sticky := False;
    Exit;
  end;
  // N / 10^-Exp10: N * 2^S divided bit by bit
  SetLength(D, 1);
  D[0] := 1;
  for i := 1 to -Exp10 do
    BinMulAdd(D, 10, 0);
  S := BinBits(D) - BinBits(N) + MinBits + 2;
  if S < 0 then
    S := 0;
  R := BinShl(N, S);
  T := BinBits(R) - BinBits(D);
  SetLength(Q, (T + 32) shr 5 + 1);
  for i := 0 to High(Q) do
    Q[i] := 0;
  if T >= 0 then
  begin
    DS := BinShl(D, T);
    for QB := T downto 0 do
    begin
      if BinCompare(R, DS) >= 0 then
      begin
        BinSub(R, DS);
        Q[QB shr 5] := Q[QB shr 5] or (LongWord(1) shl (QB and 31));
      end;
      // DS := DS / 2
      for i := 0 to High(DS) do
      begin
        DS[i] := DS[i] shr 1;
        if i < High(DS) then
          DS[i] := DS[i] or (DS[i + 1] shl 31);
      end;
      BinTrim(DS);
    end;
  end;
  BinTrim(Q);
  Shift := -S;
  Sticky := Length(R) <> 0;
end;

{ decimal digits: K >= 0 gives N = M * 2^K, K < 0 gives N = M * 5^-K and the
  value N * 10^K }

type
  TBig = array of LongWord;   // base 1e9, the lowest digit group first

const
  BIG_BASE = 1000000000;

procedure BigMulAdd(var N: TBig; M, Add: LongWord);
var
  i: Integer;
  C: QWord;
begin
  C := Add;
  for i := 0 to High(N) do
  begin
    C := QWord(N[i]) * M + C;
    N[i] := LongWord(C mod BIG_BASE);
    C := C div BIG_BASE;
  end;
  while C <> 0 do
  begin
    SetLength(N, Length(N) + 1);
    N[High(N)] := LongWord(C mod BIG_BASE);
    C := C div BIG_BASE;
  end;
end;

procedure BigMul(var N: TBig; M: LongWord);
begin
  BigMulAdd(N, M, 0);
end;

function BigToStr(const N: TBig): string;
var
  i: Integer;
begin
  Result := IntToStr(N[High(N)]);
  for i := High(N) - 1 downto 0 do
    Result := Result + Format('%.9d', [N[i]]);
end;

procedure ExactDecimal(M: TBin; K, Count: Integer; out Digits: string; out Exponent: Integer);
var
  L, i: Integer;
  N: TBig;
  S: string;
  RoundUp: Boolean;
begin
  BinTrim(M);
  if Length(M) = 0 then
  begin
    Digits := StringOfChar('0', Count);
    Exponent := 0;
    Exit;
  end;
  SetLength(N, 0);
  for i := High(M) downto 0 do
  begin
    BigMulAdd(N, $10000, M[i] shr 16);
    BigMulAdd(N, $10000, M[i] and $FFFF);
  end;
  if K >= 0 then
  begin
    i := K;
    while i >= 29 do
    begin
      BigMul(N, LongWord(1) shl 29);
      Dec(i, 29);
    end;
    if i > 0 then
      BigMul(N, LongWord(1) shl i);
    K := 0;
  end
  else
  begin
    i := -K;
    while i >= 12 do
    begin
      BigMul(N, 244140625);   // 5^12
      Dec(i, 12);
    end;
    while i > 0 do
    begin
      BigMul(N, 5);
      Dec(i);
    end;
  end;
  S := BigToStr(N);
  L := Length(S);
  // the value is 0.S * 10^(L + K)
  Exponent := L + K;
  if L <= Count then
  begin
    Digits := S + StringOfChar('0', Count - L);
    Exit;
  end;
  // round to the nearest, a tie away from zero (as Str on win32)
  RoundUp := S[Count + 1] >= '5';
  Digits := Copy(S, 1, Count);
  if RoundUp then
  begin
    i := Count;
    while (i > 0) and (Digits[i] = '9') do
    begin
      Digits[i] := '0';
      Dec(i);
    end;
    if i = 0 then
    begin
      Digits := '1' + Copy(Digits, 1, Count - 1);
      Inc(Exponent);
    end
    else
      Digits[i] := Chr(Ord(Digits[i]) + 1);
  end;
end;

function TextToDecimal(const S: string; DecimalSeparator: Char; MaxDigits: Integer;
  out Neg: Boolean; out N: TBin; out Digits, Exp10: Integer; out More: Boolean): Boolean;
var
  i, L, E: Integer;
  NegE, Any, AnyE: Boolean;
begin
  Result := False;
  i := 1;
  L := Length(S);
  while (i <= L) and (S[i] = ' ') do
    Inc(i);
  while (L >= i) and (S[L] = ' ') do
    Dec(L);
  if i > L then
    Exit;
  Neg := False;
  if S[i] in ['+', '-'] then
  begin
    Neg := S[i] = '-';
    Inc(i);
  end;
  SetLength(N, 0);
  Digits := 0;
  Exp10 := 0;
  Any := False;
  More := False;
  while (i <= L) and (S[i] in ['0'..'9']) do
  begin
    Any := True;
    if Digits < MaxDigits then
    begin
      if (Digits > 0) or (S[i] <> '0') then
      begin
        BinMulAdd(N, 10, Ord(S[i]) - Ord('0'));
        if Length(N) = 0 then
        begin
          SetLength(N, 1);
          N[0] := Ord(S[i]) - Ord('0');
        end;
        Inc(Digits);
      end;
    end
    else
    begin
      Inc(Exp10);
      if S[i] <> '0' then
        More := True;
    end;
    Inc(i);
  end;
  if (i <= L) and (S[i] = DecimalSeparator) then
  begin
    Inc(i);
    while (i <= L) and (S[i] in ['0'..'9']) do
    begin
      Any := True;
      if Digits < MaxDigits then
      begin
        if (Digits > 0) or (S[i] <> '0') then
        begin
          BinMulAdd(N, 10, Ord(S[i]) - Ord('0'));
          if Length(N) = 0 then
          begin
            SetLength(N, 1);
            N[0] := Ord(S[i]) - Ord('0');
          end;
          Inc(Digits);
        end;
        Dec(Exp10);
      end
      else if S[i] <> '0' then
        More := True;
      Inc(i);
    end;
  end;
  if not Any then
    Exit;
  if (i <= L) and (S[i] in ['e', 'E']) then
  begin
    Inc(i);
    NegE := False;
    if (i <= L) and (S[i] in ['+', '-']) then
    begin
      NegE := S[i] = '-';
      Inc(i);
    end;
    E := 0;
    AnyE := False;
    while (i <= L) and (S[i] in ['0'..'9']) do
    begin
      AnyE := True;
      if E < 100000 then
        E := E * 10 + Ord(S[i]) - Ord('0');
      Inc(i);
    end;
    if not AnyE then
      Exit;
    if NegE then
      E := -E;
    Inc(Exp10, E);
  end;
  if i <= L then
    Exit;
  BinTrim(N);
  Result := True;
end;

function DecimalToText(D: string; X, MaxDigits: Integer; Neg: Boolean;
  DecimalSeparator: Char): string;
var
  N: Integer;
begin
  N := Length(D);
  while (N > 1) and (D[N] = '0') do
    Dec(N);
  SetLength(D, N);
  if (X > MaxDigits) or (X < -3) then
  begin
    Result := D[1];
    if N > 1 then
      Result := Result + DecimalSeparator + Copy(D, 2, MaxInt);
    Result := Result + 'E' + IntToStr(X - 1);
  end
  else if X <= 0 then
    Result := '0' + DecimalSeparator + StringOfChar('0', -X) + D
  else if X >= N then
    Result := D + StringOfChar('0', X - N)
  else
    Result := Copy(D, 1, X) + DecimalSeparator + Copy(D, X + 1, MaxInt);
  if Neg then
    Result := '-' + Result;
end;

end.
