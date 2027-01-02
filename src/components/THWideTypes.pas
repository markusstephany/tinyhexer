(*
  Tiny Hexer - data types
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ data types that no type of the compiler holds: integers and floating point
  numbers with 128 bits, the decimal of .net and binary coded decimals. they
  register themselves in the list of THDataTypes }
unit THWideTypes;

{$mode delphi}{$H+}

interface

uses
  THFloat80, THDataTypes;

type
  { 128 bits. no TNumberType: a TFloat80 has only 64 bits, the similarity
    comparison would find different numbers equal }
  TWideIntType = class(TDataType)
  private
    FSigned: Boolean;
  public
    constructor Create(const AId, AName, AShort: string; ASigned: Boolean);
    function HasBase: Boolean; override;
    function Common: Boolean; override;
    function Kind: TNumberKind; override;
    procedure GetWhole(const B; out V: TWholeNumber); override;
    procedure GetRange(out Lo, Hi: Double); override;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

implementation

uses
  SysUtils, Math, THBigNum, THBytes;

type
  // 96 bits, a sign and the number of decimals
  TDecimalType = class(TDataType)
  private
    FOle: Boolean;
  public
    { AOle: flags, high, low, middle as the variable in memory; else low, middle,
      high, flags as .net writes it to a file }
    constructor Create(const AId, AName, AShort: string; AOle: Boolean);
    procedure ChangeOrder(var B); override;
    function Common: Boolean; override;
    function Kind: TNumberKind; override;
    function ToFloat80(const B): TFloat80; override;
    procedure GetRange(out Lo, Hi: Double); override;
    function Valid(const B): Boolean; override;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

  // ieee binary128: sign, 15 bit exponent, 112 bit fraction
  TQuadType = class(TDataType)
  public
    function Kind: TNumberKind; override;
    function ToFloat80(const B): TFloat80; override;
    procedure GetRange(out Lo, Hi: Double); override;
    function Common: Boolean; override;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

  // two digits in each byte; with 10 bytes that of the x87 unit: 18 digits, the
  // last byte is the sign
  TBcdType = class(TNumberType)
  private
    function Digits: Integer;
    function AsInt(const B): Int64;
  public
    function Common: Boolean; override;
    function Whole: Boolean; override;
    procedure GetWhole(const B; out V: TWholeNumber); override;
    procedure GetRange(out Lo, Hi: Double); override;
    function Valid(const B): Boolean; override;
    function AsFloat(const B): TFloat80; override;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

  TWords4 = packed array[0..3] of LongWord;

const
  RADIX: array[TDataBase] of LongWord = (8, 10, 16);

function ToBin(const W: array of LongWord): TBin;
begin
  Result := nil;
  SetLength(Result, Length(W));
  Move(W[0], Result[0], Length(W) * 4);
  BinTrim(Result);
end;

// the lower words, 0 above them
procedure FromBin(const A: TBin; out W: TWords4);
begin
  FillChar(W, SizeOf(W), 0);
  if Length(A) > 0 then
    Move(A[0], W, Length(A) * 4);
end;

// at least MinLen digits
function BinToText(A: TBin; Radix: LongWord; MinLen: Integer): string;
const
  DIGIT: array[0..15] of Char = '0123456789ABCDEF';
begin
  Result := '';
  A := Copy(A);
  while (Length(A) > 0) or (Length(Result) < MinLen) do
    Result := DIGIT[BinDivMod(A, Radix)] + Result;
end;

// False for no number or more than MaxBits bits
function TextToBin(const S: string; Radix: LongWord; MaxBits: Integer; out A: TBin): Boolean;
var
  C: Char;
  V: LongWord;
begin
  Result := False;
  SetLength(A, 0);
  if S = '' then
    Exit;
  for C in S do
  begin
    case C of
      '0'..'9': V := Ord(C) - Ord('0');
      'a'..'f': V := Ord(C) - Ord('a') + 10;
      'A'..'F': V := Ord(C) - Ord('A') + 10;
    else
      Exit;
    end;
    if V >= Radix then
      Exit;
    BinMulAdd(A, Radix, V);
    if BinBits(A) > MaxBits then
      Exit;
  end;
  Result := True;
end;

procedure Negate(var W: TWords4);
var
  i: Integer;
  C: QWord;
begin
  C := 1;
  for i := 0 to 3 do
  begin
    C := C + not W[i];
    W[i] := LongWord(C);
    C := C shr 32;
  end;
end;

{ TWideIntType }

constructor TWideIntType.Create(const AId, AName, AShort: string; ASigned: Boolean);
begin
  inherited Create(AId, AName, AShort, '', 16);
  FSigned := ASigned;
end;

function TWideIntType.HasBase: Boolean;
begin
  Result := True;
end;

function TWideIntType.Common: Boolean;
begin
  Result := False;
end;

function TWideIntType.Kind: TNumberKind;
begin
  Result := nkWhole;
end;

procedure TWideIntType.GetWhole(const B; out V: TWholeNumber);
begin
  Move(B, V, 16);
  if FSigned and (V[1] shr 63 <> 0) then
    V[2] := High(QWord)
  else
    V[2] := 0;
end;

procedure TWideIntType.GetRange(out Lo, Hi: Double);
begin
  WholeRange(128, FSigned, Lo, Hi);
end;

function TWideIntType.ToText(const B; Base: TDataBase): string;
var
  W: TWords4;
begin
  Move(B, W, SizeOf(W));
  case Base of
    dbOct: Result := BinToText(ToBin(W), 8, 43);
    dbHex: Result := BinToText(ToBin(W), 16, 32);
  else
    if FSigned and (W[3] shr 31 <> 0) then
    begin
      Negate(W);
      Result := '-' + BinToText(ToBin(W), 10, 1);
    end
    else
      Result := BinToText(ToBin(W), 10, 1);
  end;
end;

// as TIntegerType: a minus sign is allowed without sign too, $ before a hex number
procedure TWideIntType.FromText(const S: string; Base: TDataBase; var B);
var
  T: string;
  Neg: Boolean;
  A: TBin;
  W: TWords4;
  R: LongWord;
begin
  T := Trim(S);
  R := RADIX[Base];
  Neg := Copy(T, 1, 1) = '-';
  if Neg then
    Delete(T, 1, 1);
  if (Base = dbDec) and (Copy(T, 1, 1) = '$') then
  begin
    R := 16;
    Delete(T, 1, 1);
  end;
  if not TextToBin(T, R, 128, A) then
    NoValue;
  // -2^127 is the smallest number, 2^127 only fits without sign
  if (BinBits(A) = 128) and (Neg and ((BinAnyBelow(A, 127))) or
    not Neg and FSigned and (R = 10)) then
    NoValue;
  FromBin(A, W);
  if Neg then
    Negate(W);
  Move(W, B, SizeOf(W));
end;

{ TDecimalType }

constructor TDecimalType.Create(const AId, AName, AShort: string; AOle: Boolean);
begin
  inherited Create(AId, AName, AShort, '', 16);
  FOle := AOle;
end;

// the parts keep their places
procedure TDecimalType.ChangeOrder(var B);
var
  P: PByte;
  i: Integer;
begin
  P := @B;
  if FOle then
  begin
    ReverseBytes(P[0], P[0], 4);
    ReverseBytes(P[4], P[4], 4);
    ReverseBytes(P[8], P[8], 8);
  end
  else
    for i := 0 to 3 do
      ReverseBytes(P[4 * i], P[4 * i], 4);
end;

function TDecimalType.Common: Boolean;
begin
  Result := False;
end;

const
  DEC_SIGN = LongWord($80000000);
  DEC_MAX_SCALE = 28;

function TDecimalType.Valid(const B): Boolean;
var
  Flags: LongWord;
begin
  if FOle then
    Flags := TWords4(B)[0]
  else
    Flags := TWords4(B)[3];
  Result := (Flags and not (DEC_SIGN or $FF0000) = 0) and
    ((Flags shr 16) and $FF <= DEC_MAX_SCALE);
end;

function TDecimalType.Kind: TNumberKind;
begin
  Result := nkFloat;
end;

function TDecimalType.ToFloat80(const B): TFloat80;
var
  W: TWords4;
  Flags: LongWord;
  L: QWord;
  P: TFloat80;
  i: Integer;
begin
  Move(B, W, SizeOf(W));
  if FOle then
  begin
    Flags := W[0];
    W[0] := W[2];
    W[2] := W[1];
    W[1] := W[3];
  end
  else
    Flags := W[3];
  L := QWord(W[1]) shl 32 or W[0];
  Result := L;
  if W[2] <> 0 then
    Result := F80LdExp(TFloat80(Int64(W[2])), 64) + Result;
  // up to 10^27 the power is exact
  P := Int64(1);
  for i := 1 to (Flags shr 16) and $FF do
    P := P * TFloat80(Int64(10));
  Result := Result / P;
  if Flags and DEC_SIGN <> 0 then
    Result := -Result;
end;

procedure TDecimalType.GetRange(out Lo, Hi: Double);
begin
  Hi := LdExp(1.0, 96);
  Lo := -Hi;
end;

// with all its decimals: 1.50 is another decimal than 1.5
function TDecimalType.ToText(const B; Base: TDataBase): string;
var
  W: TWords4;
  Flags: LongWord;
  Scale: Integer;
begin
  if not Valid(B) then
    NoValue;
  Move(B, W, SizeOf(W));
  if FOle then
  begin
    Flags := W[0];
    Scale := (Flags shr 16) and $FF;
    Result := BinToText(ToBin([W[2], W[3], W[1]]), 10, Scale + 1);
  end
  else
  begin
    Flags := W[3];
    Scale := (Flags shr 16) and $FF;
    Result := BinToText(ToBin([W[0], W[1], W[2]]), 10, Scale + 1);
  end;
  if Scale > 0 then
    Insert('.', Result, Length(Result) - Scale + 1);
  if Flags and DEC_SIGN <> 0 then
    Result := '-' + Result;
end;

// the decimal separator of windows or a dot
function DecimalOf(const S: string; MaxDigits: Integer; out Neg: Boolean; out N: TBin;
  out Digits, Exp10: Integer; out More: Boolean): Boolean;
begin
  Result := TextToDecimal(S, FormatSettings.DecimalSeparator, MaxDigits, Neg, N, Digits, Exp10,
    More) or TextToDecimal(S, '.', MaxDigits, Neg, N, Digits, Exp10, More);
end;

// a number that does not fit exactly is refused, not rounded
procedure TDecimalType.FromText(const S: string; Base: TDataBase; var B);
var
  Neg, More: Boolean;
  N: TBin;
  Digits, Exp10: Integer;
  W, V: TWords4;
  Flags: LongWord;
begin
  if not DecimalOf(S, 60, Neg, N, Digits, Exp10, More) or More or (Exp10 < -DEC_MAX_SCALE) then
    NoValue;
  while (Exp10 > 0) and (BinBits(N) in [1..96]) do
  begin
    BinMulAdd(N, 10, 0);
    Dec(Exp10);
  end;
  if BinBits(N) > 96 then
    NoValue;
  FromBin(N, V);
  Flags := 0;
  if Exp10 < 0 then
    Flags := LongWord(-Exp10) shl 16;
  if Neg then
    Flags := Flags or DEC_SIGN;
  if FOle then
  begin
    W[0] := Flags;
    W[1] := V[2];
    W[2] := V[0];
    W[3] := V[1];
  end
  else
  begin
    W := V;
    W[3] := Flags;
  end;
  Move(W, B, SizeOf(W));
end;

{ TQuadType }

const
  QUAD_BIAS = 16383;
  QUAD_DIGITS = 36; // always enough to get the same bits back

function TQuadType.Common: Boolean;
begin
  Result := False;
end;

function TQuadType.Kind: TNumberKind;
begin
  Result := nkFloat;
end;

// sign and exponent are the same, the fraction is rounded to 63 bits (a tie to even)
function TQuadType.ToFloat80(const B): TFloat80;
var
  W: array[0..1] of QWord;
  M, Rest: QWord;
  E: Word;
begin
  Move(B, W, SizeOf(W));
  E := (W[1] shr 48) and $7FFF;
  M := (W[1] and QWord($FFFFFFFFFFFF)) shl 15 or W[0] shr 49;
  Rest := W[0] and (QWord(1) shl 49 - 1);
  if (E = $7FFF) and ((M <> 0) or (Rest <> 0)) then
    Exit(F80Nan);
  if E <> 0 then
    M := M or QWord(1) shl 63;
  if (Rest > QWord(1) shl 48) or (Rest = QWord(1) shl 48) and Odd(M) then
    if M = High(QWord) then
    begin
      M := QWord(1) shl 63;
      Inc(E);
    end
    else
      Inc(M);
  // rounded up to the smallest normal number
  if (E = 0) and (M shr 63 <> 0) then
    E := 1;
  Move(M, Result, 8);
  PWord(PByte(@Result) + 8)^ := E or Word(W[1] shr 48) and $8000;
end;

procedure TQuadType.GetRange(out Lo, Hi: Double);
begin
  Hi := MaxDouble;
  Lo := -Hi;
end;

// Digits * 10^Exp10 as quad, rounded to the nearest (a tie to even); More: a little above
procedure DecimalToQuad(const N: TBin; Digits, Exp10: Integer; More, Neg: Boolean; out W: TWords4);
var
  Q, M: TBin;
  Shift, Bits, Biased, Drop, i: Integer;
  Sticky: Boolean;
begin
  FillChar(W, SizeOf(W), 0);
  // the value lies between 10^(Exp10 + Digits - 1) and 10^(Exp10 + Digits)
  if (Length(N) > 0) and (Exp10 + Digits > 4934) then
    W[3] := $7FFF0000
  else if (Length(N) > 0) and (Exp10 + Digits > -4970) then
  begin
    ExactBits(N, Exp10, 116, Q, Shift, Sticky);
    Sticky := Sticky or More;
    Bits := BinBits(Q);
    // value = 1.xxx * 2^(Bits - 1 + Shift); below the smallest exponent fewer bits are kept
    Biased := Bits - 1 + Shift + QUAD_BIAS;
    if Biased < 1 then
      Drop := Bits - 113 + 1 - Biased
    else
      Drop := Bits - 113;
    // the kept bits: from Drop on (a short number is filled with 0)
    SetLength(M, 4);
    for i := 0 to 3 do
      M[i] := 0;
    for i := 0 to 112 do
      if BinBit(Q, Drop + i) then
        M[i shr 5] := M[i shr 5] or (LongWord(1) shl (i and 31));
    if BinBit(Q, Drop - 1) and (Sticky or BinAnyBelow(Q, Drop - 1) or Odd(M[0])) then
      BinMulAdd(M, 1, 1);
    FromBin(M, W);
    // the highest bit is not stored: it adds 1 to the exponent, as a carry does
    if Biased >= 1 then
      Inc(W[3], LongWord(Biased - 1) shl 16);
    if W[3] >= $7FFF0000 then
    begin
      FillChar(W, SizeOf(W), 0);
      W[3] := $7FFF0000;
    end;
  end;
  if Neg then
    W[3] := W[3] or $80000000;
end;

// the shortest of 33 to 36 digits that gives the same bits again
function TQuadType.ToText(const B; Base: TDataBase): string;
var
  W, V: TWords4;
  M, N: TBin;
  Neg, More, N2: Boolean;
  E, X, Count, Digits, Exp10: Integer;
  D: string;
begin
  Move(B, W, SizeOf(W));
  Neg := W[3] shr 31 <> 0;
  W[3] := W[3] and $7FFFFFFF;
  E := W[3] shr 16;
  V := W;
  V[3] := V[3] and $FFFF;
  if E = $7FFF then
  begin
    if V[0] or V[1] or V[2] or V[3] <> 0 then
      Exit('NAN');
    Result := 'INF';
  end
  else if W[0] or W[1] or W[2] or W[3] = 0 then
    Result := '0'
  else
  begin
    if E = 0 then
      E := 1
    else
      V[3] := V[3] or $10000;
    M := ToBin(V);
    for Count := 33 to QUAD_DIGITS do
    begin
      ExactDecimal(M, E - QUAD_BIAS - 112, Count, D, X);
      if Count < QUAD_DIGITS then
      begin
        TextToDecimal(D, '.', Count, N2, N, Digits, Exp10, More);
        DecimalToQuad(N, Digits, X - Count, False, False, V);
        if CompareMem(@V, @W, SizeOf(W)) then
          Break;
      end;
    end;
    Exit(DecimalToText(D, X, QUAD_DIGITS, Neg, '.'));
  end;
  if Neg then
    Result := '-' + Result;
end;

procedure TQuadType.FromText(const S: string; Base: TDataBase; var B);
var
  T: string;
  W: TWords4;
  N: TBin;
  Neg, More: Boolean;
  Digits, Exp10: Integer;
begin
  T := UpperCase(Trim(S));
  FillChar(W, SizeOf(W), 0);
  if T = 'NAN' then
    W[3] := $7FFF8000
  else if T = 'INF' then
    W[3] := $7FFF0000
  else if T = '-INF' then
    W[3] := $FFFF0000
  else
  begin
    if not DecimalOf(T, 200, Neg, N, Digits, Exp10, More) then
      NoValue;
    DecimalToQuad(N, Digits, Exp10, More, Neg, W);
  end;
  Move(W, B, SizeOf(W));
end;

{ TBcdType }

function TBcdType.Digits: Integer;
begin
  if Size = 10 then
    Result := 18
  else
    Result := Size * 2;
end;

function TBcdType.Common: Boolean;
begin
  Result := False;
end;

function TBcdType.Whole: Boolean;
begin
  Result := True;
end;

function TBcdType.Valid(const B): Boolean;
var
  i: Integer;
begin
  for i := 0 to Digits div 2 - 1 do
    if (PByte(@B)[i] and 15 > 9) or (PByte(@B)[i] shr 4 > 9) then
      Exit(False);
  Result := True;
end;

function TBcdType.AsInt(const B): Int64;
var
  V: Int64;
  i: Integer;
begin
  V := 0;
  for i := Digits div 2 - 1 downto 0 do
    V := V * 100 + (PByte(@B)[i] shr 4) * 10 + PByte(@B)[i] and 15;
  if (Size = 10) and (PByte(@B)[9] and $80 <> 0) then
    V := -V;
  Result := V;
end;

function TBcdType.AsFloat(const B): TFloat80;
begin
  Result := AsInt(B);
end;

procedure TBcdType.GetWhole(const B; out V: TWholeNumber);
var
  I: Int64;
begin
  I := AsInt(B);
  V[0] := QWord(I);
  if I < 0 then
    V[1] := High(QWord)
  else
    V[1] := 0;
  V[2] := V[1];
end;

procedure TBcdType.GetRange(out Lo, Hi: Double);
begin
  Hi := IntPower(10.0, Digits) - 1;
  Lo := 0;
  if Size = 10 then
    Lo := -Hi;
end;

function TBcdType.ToText(const B; Base: TDataBase): string;
var
  i: Integer;
begin
  if not Valid(B) then
    NoValue;
  Result := '';
  for i := Digits div 2 - 1 downto 0 do
    Result := Result + IntToHex(PByte(@B)[i], 2);
  while (Length(Result) > 1) and (Result[1] = '0') do
    Delete(Result, 1, 1);
  if (Size = 10) and (PByte(@B)[9] and $80 <> 0) then
    Result := '-' + Result;
end;

procedure TBcdType.FromText(const S: string; Base: TDataBase; var B);
var
  T: string;
  C: Char;
  i: Integer;
  V: TDataBytes;
begin
  T := Trim(S);
  FillChar(V, SizeOf(V), 0);
  if (Size = 10) and (Copy(T, 1, 1) = '-') then
  begin
    V[9] := $80;
    Delete(T, 1, 1);
  end;
  if (T = '') or (Length(T) > Digits) then
    NoValue;
  for C in T do
    if not (C in ['0'..'9']) then
      NoValue;
  T := StringOfChar('0', Digits - Length(T)) + T;
  for i := 0 to Digits div 2 - 1 do
    V[i] := StrToInt('$' + Copy(T, Digits - 2 * i - 1, 2));
  Move(V, B, Size);
end;

initialization
  RegisterDataType(TWideIntType.Create('u128', '+ Integer (128 bits)', '128 bit', False));
  RegisterDataType(TWideIntType.Create('s128', #$C2#$B1' Integer (128 bits)', '', True));
  RegisterDataType(TQuadType.Create('float128', 'QUAD Float (IEEE, 128 bits)', 'float128', '', 16));
  RegisterDataType(TDecimalType.Create('decimal', 'Decimal (.NET, 128 bits)', 'decimal', False));
  RegisterDataType(TDecimalType.Create('oledecimal', 'Decimal (OLE, 128 bits)', 'ole dec', True));
  RegisterDataType(TBcdType.Create('bcd8', 'BCD (8 bits)', '', '', 1));
  RegisterDataType(TBcdType.Create('bcd16', 'BCD (16 bits)', '', '', 2));
  RegisterDataType(TBcdType.Create('bcd32', 'BCD (32 bits)', '', '', 4));
  RegisterDataType(TBcdType.Create('bcd64', 'BCD (64 bits)', '', '', 8));
  RegisterDataType(TBcdType.Create('bcd80', 'BCD (x87, 80 bits)', '', '', 10));
end.
