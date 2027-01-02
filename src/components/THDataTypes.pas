(*
  Tiny Hexer - data types
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the data types of the value editor, the status window, the similarity
  comparison and the tool "interpret": one small class for each type, that
  registers itself. a new type is a class here (or in a unit of its own) with
  a call of RegisterDataType, the windows show it without a change.

  all methods get the bytes in the order of the processor (little endian);
  ChangeOrder turns big endian data into this order and back. }
unit THDataTypes;

{$mode delphi}{$H+}

interface

uses
  SysUtils, THFloat80;

var
  { how floating point numbers become text, a setting of the program: as
    short as possible with the same bytes when read again, or with up to 18 digits }
  ShortFloats: Boolean = False;

const
  MAX_DATA_SIZE = 16; // bytes of the largest type

type
  TDataBytes = packed array[0..MAX_DATA_SIZE - 1] of Byte;
  TDataBase = (dbOct, dbDec, dbHex);

  TNumberKind = (nkNone, nkWhole, nkFloat);
  // 192 bits with a sign, the lowest word first: any whole number of the types
  // and the sum of all of a file
  TWholeNumber = array[0..2] of QWord;

  // the bytes have no value of this type, or the text is none
  EDataValue = class(Exception);

  TDataType = class
  private
    FId, FName, FShort, FScriptType: string;
    FSize: Integer;
  protected
    procedure NoValue;
  public
    { AId: stored in settings, never changes; AName: shown in the lists;
      AShort: name of the line of "interpret", '' for none; AScriptType: type
      that computes an "=expression", '' for none }
    constructor Create(const AId, AName, AShort, AScriptType: string; ASize: Integer);
    // big endian <-> little endian, in place
    procedure ChangeOrder(var B); virtual;
    // the bytes are a value of this type
    function Valid(const B): Boolean; virtual;
    // the text depends on the number base
    function HasBase: Boolean; virtual;
    // in the status window without choosing it
    function Common: Boolean; virtual;
    // the numbers of this type: the kind tells which of the functions below work
    function Kind: TNumberKind; virtual;
    // nkWhole: the number of valid bytes
    procedure GetWhole(const B; out V: TWholeNumber); virtual;
    // nkFloat: the number of valid bytes, rounded if 80 bits cannot hold it
    function ToFloat80(const B): TFloat80; virtual;
    // the number of valid bytes if a double always holds it; a faster way, the
    // default is False
    function ToDouble(const B; out V: Double): Boolean; virtual;
    // the smallest and the largest number, within the range of a double
    procedure GetRange(out Lo, Hi: Double); virtual;
    // where the type comes from the data is big endian
    function UsuallyBigEndian: Boolean; virtual;
    // both raise an exception if there is no value; B is only written to
    // when the text is valid
    function ToText(const B; Base: TDataBase): string; virtual; abstract;
    procedure FromText(const S: string; Base: TDataBase; var B); virtual; abstract;
    property Id: string read FId;
    property Name: string read FName;
    property Short: string read FShort;
    property ScriptType: string read FScriptType;
    property Size: Integer read FSize;
  end;

  // a type with a number, so that two values can be compared
  TNumberType = class(TDataType)
  public
    function AsFloat(const B): TFloat80; virtual; abstract;
    // only whole numbers
    function Whole: Boolean; virtual;
    function Kind: TNumberKind; override;
    function ToFloat80(const B): TFloat80; override;
    // P1 and P2 differ by at most Bias. nan is different from everything,
    // an infinite value is only similar to itself
    function Similar(P1, P2: Pointer; BigEndian: Boolean; const Bias: TFloat80): Boolean;
  end;

  TIntegerType = class(TNumberType)
  private
    FSigned: Boolean;
  public
    constructor Create(const AId, AName, AShort, AScriptType: string; ASize: Integer;
      ASigned: Boolean);
    function HasBase: Boolean; override;
    function Whole: Boolean; override;
    // sign or zero extended; the bits of a QWord for 64 bits without sign
    function AsInt(const B): Int64;
    // the lower bytes of V
    procedure SetInt(V: Int64; var B);
    procedure GetWhole(const B; out V: TWholeNumber); override;
    function ToDouble(const B; out V: Double): Boolean; override;
    procedure GetRange(out Lo, Hi: Double); override;
    function AsFloat(const B): TFloat80; override;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
    property Signed: Boolean read FSigned;
  end;

  // an ansi or utf-16 character: quoted text, control characters as number
  TCharType = class(TDataType)
  public
    function HasBase: Boolean; override;
    // the first character of a text without quotes
    procedure SetChar(const S: string; var B);
    procedure SetInt(V: Int64; var B);
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

  TFloatType = class(TNumberType)
  public
    procedure SetFloat(const V: TFloat80; var B); virtual; abstract;
    procedure GetRange(out Lo, Hi: Double); override;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

  { a point in time, counted in ticks of 100 ns from 0001-01-01 }
  TTimeType = class(TDataType)
  private
    FZone: string;
  public
    // AUtc: the type is defined as utc, the text says so
    constructor Create(const AId, AName, AShort: string; ASize: Integer; AUtc: Boolean);
    function Common: Boolean; override;
    function Valid(const B): Boolean; override;
    // False if the bytes are no time from 0001 to 9999
    function GetTicks(const B; out Ticks: Int64): Boolean; virtual; abstract;
    // False if the type cannot hold this time exactly
    function SetTicks(const Ticks: Int64; var B): Boolean; virtual; abstract;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

// the range of whole numbers with Bits bits
procedure WholeRange(Bits: Integer; Signed: Boolean; out Lo, Hi: Double);

{ the fewest digits that give A again when they are read as a T (nil: 80 bits). A is finite and
  above 0. the value is 0.Digits * 10^Exponent, no 0 at the end of Digits }
procedure ShortestDigits(const A: TFloat80; T: TFloatType; out Digits: string; out Exponent: Integer);
// the ieee types with 4 and 8 bytes
function SingleFloat: TFloatType;
function DoubleFloat: TFloatType;
// V is a number of the type T (nil: 80 bits)
function FloatToText(const V: TFloat80; T: TFloatType; Short: Boolean): string;

procedure RegisterDataType(T: TDataType);
function DataTypeCount: Integer;
function DataTypes(Index: Integer): TDataType;
// nil if there is no such type
function FindDataType(const Id: string): TDataType;

// ibm hexadecimal floating point (sign, 7 bit exponent to the base of 16,
// 24 or 56 bit fraction) from and to a native number. the ibm value lies in
// the bits of a single or double variable
function IBMSingleToIEEESingle(from: single): TFloat80;
function IEEESingleToIBMSingle(from: TFloat80): single;
function IBMDoubleToIEEEDouble(from: Double): TFloat80;
function IEEEDoubleToIBMDouble(from: TFloat80): Double;

implementation

uses
  Math, THBytes, THAnsiText, THBigNum, THHexEditor;

resourcestring
  ERR_NO_VALUE = 'invalid';

var
  Types: array of TDataType;

procedure RegisterDataType(T: TDataType);
begin
  Assert((T.Size > 0) and (T.Size <= MAX_DATA_SIZE) and (FindDataType(T.Id) = nil));
  SetLength(Types, Length(Types) + 1);
  Types[High(Types)] := T;
end;

function DataTypeCount: Integer;
begin
  Result := Length(Types);
end;

function DataTypes(Index: Integer): TDataType;
begin
  Result := Types[Index];
end;

function FindDataType(const Id: string): TDataType;
var
  T: TDataType;
begin
  for T in Types do
    if SameText(T.Id, Id) then
      Exit(T);
  Result := nil;
end;

// value of an ibm number with a fraction of FracBits bits
function IBMToFloat(const Bits: QWord; const FracBits: integer): TFloat80;
var
  frac: QWord;
  f: TFloat80;
  e: integer;
begin
  frac := Bits and ((QWord(1) shl FracBits) - 1);
  e := (Bits shr FracBits) and $7F;
  f := frac;
  if frac = 0 then
    Result := 0
  else
    Result := F80LdExp(f, 4 * (e - 64) - FracBits);
  if (Bits shr (FracBits + 7)) and 1 <> 0 then
    Result := -Result;
end;

// ibm bits of a value, rounded; too large values and infinity give the
// largest ibm number, too small values 0, nan the largest positive number
function FloatToIBM(const Value: TFloat80; const FracBits: integer): QWord;
var
  a, m: TFloat80;
  p, e, shift: integer;
  frac, fmax: QWord;
  neg: boolean;
begin
  fmax := (QWord(1) shl FracBits) - 1;
  if F80IsNan(Value) then
    Exit((QWord($7F) shl FracBits) or fmax);
  neg := Value < 0;
  a := F80Abs(Value);
  if a = 0 then
    // -0 by its bits
    Exit(QWord(PWord(PByte(@Value) + 8)^ shr 15) shl (FracBits + 7));
  if F80IsInfinite(a) then
    frac := fmax + 1 // overflow below
  else
  begin
    F80Frexp(a, m, p); // a = m * 2^p, 0.5 <= m < 1
    e := p div 4; // rounds towards zero, that is up for negative p
    if p mod 4 > 0 then
      Inc(e);
    shift := 4 * e - p; // 0..3
    frac := F80Trunc(F80LdExp(m, FracBits - shift) + 0.5);
    if frac > fmax then
    begin
      frac := frac shr 4;
      Inc(e);
    end;
    e := e + 64;
    if e < 0 then
    begin
      // not normalized below the smallest exponent
      if -e * 4 >= FracBits then
        frac := 0
      else
        frac := frac shr (-e * 4);
      e := 0;
      if frac = 0 then
        Exit(0);
    end;
    if e <= $7F then
    begin
      Result := (QWord(e) shl FracBits) or frac;
      if neg then
        Result := Result or (QWord(1) shl (FracBits + 7));
      Exit;
    end;
  end;
  Result := (QWord($7F) shl FracBits) or fmax;
  if neg then
    Result := Result or (QWord(1) shl (FracBits + 7));
end;

function IBMSingleToIEEESingle(from: single): TFloat80;
var
  b: LongWord absolute from;
begin
  Result := IBMToFloat(b, 24);
end;

function IBMDoubleToIEEEDouble(from: double): TFloat80;
var
  b: QWord absolute from;
begin
  Result := IBMToFloat(b, 56);
end;

// the ibm bits in a single (as a carrier only): copied, an "absolute
// Result" of a float type is not kept in memory on win64
function IEEESingleToIBMSingle(from: TFloat80): single;
var
  b: LongWord;
begin
  b := LongWord(FloatToIBM(from, 24));
  Move(b, Result, SizeOf(b));
end;

function IEEEDoubleToIBMDouble(from: TFloat80): double;
var
  b: QWord;
begin
  b := FloatToIBM(from, 56);
  Move(b, Result, SizeOf(b));
end;

{ TDataType }

constructor TDataType.Create(const AId, AName, AShort, AScriptType: string; ASize: Integer);
begin
  inherited Create;
  FId := AId;
  FName := AName;
  FShort := AShort;
  FScriptType := AScriptType;
  FSize := ASize;
end;

procedure TDataType.NoValue;
begin
  raise EDataValue.Create(ERR_NO_VALUE);
end;

procedure TDataType.ChangeOrder(var B);
begin
  ReverseBytes(B, B, FSize);
end;

function TDataType.Valid(const B): Boolean;
begin
  Result := True;
end;

function TDataType.HasBase: Boolean;
begin
  Result := False;
end;

function TDataType.Common: Boolean;
begin
  Result := True;
end;

function TDataType.UsuallyBigEndian: Boolean;
begin
  Result := False;
end;

function TDataType.Kind: TNumberKind;
begin
  Result := nkNone;
end;

procedure TDataType.GetWhole(const B; out V: TWholeNumber);
begin
  NoValue;
end;

function TDataType.ToFloat80(const B): TFloat80;
begin
  Result := Default(TFloat80);
  NoValue;
end;

function TDataType.ToDouble(const B; out V: Double): Boolean;
begin
  Result := False;
end;

procedure TDataType.GetRange(out Lo, Hi: Double);
begin
  NoValue;
end;

procedure WholeRange(Bits: Integer; Signed: Boolean; out Lo, Hi: Double);
begin
  if Signed then
  begin
    Hi := LdExp(1.0, Bits - 1) - 1;
    Lo := -LdExp(1.0, Bits - 1);
  end
  else
  begin
    Hi := LdExp(1.0, Bits) - 1;
    Lo := 0;
  end;
end;

{ TNumberType }

function TNumberType.Whole: Boolean;
begin
  Result := False;
end;

function TNumberType.Kind: TNumberKind;
begin
  if Whole then
    Result := nkWhole
  else
    Result := nkFloat;
end;

function TNumberType.ToFloat80(const B): TFloat80;
begin
  Result := AsFloat(B);
end;

function TNumberType.Similar(P1, P2: Pointer; BigEndian: Boolean; const Bias: TFloat80): Boolean;
var
  B1, B2: TDataBytes;
  V1, V2: TFloat80;
begin
  Move(P1^, B1, FSize);
  Move(P2^, B2, FSize);
  if BigEndian then
  begin
    ChangeOrder(B1);
    ChangeOrder(B2);
  end;
  // no number, the processor refuses to calculate with it
  if not Valid(B1) or not Valid(B2) then
    Exit(False);
  V1 := AsFloat(B1);
  V2 := AsFloat(B2);
  if F80IsNan(V1) or F80IsNan(V2) then
    Result := False
  else if F80IsInfinite(V1) or F80IsInfinite(V2) then
    Result := V1 = V2
  else
    Result := F80Abs(V1 - V2) <= Bias;
end;

// a number in a base, with an optional '-'; Bits are 8 * size
function TextToInt(S: string; Base: TDataBase; AllowMinus: Boolean; Bits: Integer): Int64;
var
  Neg: Boolean;
  Q: QWord;
begin
  Neg := AllowMinus and (Copy(S, 1, 1) = '-');
  if Neg then
    Delete(S, 1, 1);
  case Base of
    dbOct: Result := RadixToInt64(S, 8);
    dbHex: Result := RadixToInt64(S, 16);
  else
    // above the range of Int64 only without sign
    if (Bits = 64) and not Neg and TryStrToQWord(S, Q) then
      Result := Int64(Q)
    else
      Result := StrToInt64(S);
  end;
  if Neg then
    Result := -Result;
end;

// V fits into Bits bits, with or without a sign
function FitsInt(V: Int64; Bits: Integer): Boolean;
begin
  Result := (Bits = 64) or
    ((V >= -(Int64(1) shl (Bits - 1))) and (V < Int64(1) shl Bits));
end;

{ TIntegerType }

constructor TIntegerType.Create(const AId, AName, AShort, AScriptType: string; ASize: Integer;
  ASigned: Boolean);
begin
  inherited Create(AId, AName, AShort, AScriptType, ASize);
  FSigned := ASigned;
end;

function TIntegerType.HasBase: Boolean;
begin
  Result := True;
end;

function TIntegerType.Whole: Boolean;
begin
  Result := True;
end;

function TIntegerType.AsInt(const B): Int64;
begin
  Result := 0;
  Move(B, Result, FSize);
  if FSigned then
    case FSize of
      1: Result := ShortInt(Result);
      2: Result := SmallInt(Result);
      4: Result := LongInt(Result);
    end;
end;

procedure TIntegerType.GetWhole(const B; out V: TWholeNumber);
var
  I: Int64;
begin
  I := AsInt(B);
  V[0] := QWord(I);
  if FSigned and (I < 0) then
    V[1] := High(QWord)
  else
    V[1] := 0;
  V[2] := V[1];
end;

function TIntegerType.ToDouble(const B; out V: Double): Boolean;
begin
  Result := FSize < 8;
  if Result then
    V := AsInt(B);
end;

procedure TIntegerType.GetRange(out Lo, Hi: Double);
begin
  WholeRange(FSize * 8, FSigned, Lo, Hi);
end;

procedure TIntegerType.SetInt(V: Int64; var B);
begin
  Move(V, B, FSize);
end;

function TIntegerType.AsFloat(const B): TFloat80;
begin
  if (FSize = 8) and not FSigned then
    Result := QWord(AsInt(B))
  else
    Result := AsInt(B);
end;

function TIntegerType.ToText(const B; Base: TDataBase): string;
var
  U: QWord;
begin
  U := 0;
  Move(B, U, FSize);
  case Base of
    dbOct: Result := IntToRadixLen64(Int64(U), 8, FSize * 3);
    dbHex: Result := IntToRadixLen64(Int64(U), 16, FSize * 2);
  else
    if FSigned then
      Result := IntToStr(AsInt(B))
    else
      Result := UIntToStr(U);
  end;
end;

procedure TIntegerType.FromText(const S: string; Base: TDataBase; var B);
var
  V: Int64;
begin
  if (FSize = 8) and FSigned and (Base = dbDec) then
    // the range of the signed type
    V := TextToInt(S, Base, True, 63)
  else
    V := TextToInt(S, Base, True, FSize * 8);
  if not FitsInt(V, FSize * 8) then
    NoValue;
  SetInt(V, B);
end;

{ TCharType }

function TCharType.HasBase: Boolean;
begin
  Result := True;
end;

procedure TCharType.SetInt(V: Int64; var B);
begin
  Move(V, B, FSize);
end;

procedure TCharType.SetChar(const S: string; var B);
var
  C: AnsiChar;
  W: WideChar;
begin
  if FSize = 1 then
  begin
    C := (TextToAnsiBytes(S) + #0)[1];
    Move(C, B, 1);
  end
  else
  begin
    W := (UTF8Decode(S) + #0)[1];
    Move(W, B, 2);
  end;
end;

function TCharType.ToText(const B; Base: TDataBase): string;
var
  W: Word;
begin
  W := 0;
  Move(B, W, FSize);
  if W < 32 then
    case Base of
      dbOct: Result := IntToRadixLen64(W, 8, FSize * 3);
      dbHex: Result := IntToRadixLen64(W, 16, FSize * 2);
    else
      Result := IntToStr(W);
    end
  else if FSize = 1 then
    Result := '''' + UTF8Encode(UnicodeString(AnsiByteToWide(AnsiChar(W)))) + ''''
  else
    // a surrogate without its partner gives ''
    Result := '''' + UTF8Encode(UnicodeString(WideChar(W))) + '''';
end;

procedure TCharType.FromText(const S: string; Base: TDataBase; var B);
var
  A: string;
  W: UnicodeString;
  V: Int64;
  Quoted: Boolean;
begin
  V := 0;
  Quoted := True;
  if FSize = 1 then
  begin
    A := Trim(TextToAnsiBytes(S));
    if (A <> '') and not (A[1] in ['''', '"']) then
      Quoted := False
    else if Length(A) > 1 then
      V := Ord(A[2]);
  end
  else
  begin
    W := UTF8Decode(Trim(S));
    if (W <> '') and (W[1] <> '''') and (W[1] <> '"') then
      Quoted := False
    else if Length(W) > 1 then
      V := Ord(W[2]);
  end;
  if not Quoted then
  begin
    if FSize = 1 then
      V := TextToInt(S, Base, False, 8)
    else
      V := TextToInt(Trim(S), Base, False, 16);
    if not FitsInt(V, FSize * 8) or ((FSize = 1) and (V < 0)) then
      NoValue;
  end;
  SetInt(V, B);
end;

procedure ShortestDigits(const A: TFloat80; T: TFloatType; out Digits: string; out Exponent: Integer);
var
  Dot: TFormatSettings;

  // with P digits
  function ReadsBack(P: Integer; out D: string; out E: Integer): Boolean;
  var
    Y: TFloat80;
    B: TDataBytes;
  begin
    F80ToDecimal(A, P, D, E);
    Result := TryStrToFloat80('0.' + D + 'E' + IntToStr(E), Y, Dot);
    // compared by the value, not by the bits: a pseudo-denormal reads back
    // as the normal with the same value. this is the way of FromText too, with
    // its rounding to 80 bits first
    if Result and (T <> nil) then
    try
      T.SetFloat(Y, B);
      Y := T.AsFloat(B);
    except
      on EOverflow do
        Result := False;
    end;
    Result := Result and (Y = A);
  end;

var
  Lo, Hi, P, E, N: Integer;
  D: string;
begin
  Dot := DefaultFormatSettings;
  Dot.DecimalSeparator := '.';
  Lo := 1;
  Hi := 21;   // always enough for 80 bits
  if (T <> nil) and (T.Size <= 4) then
    Hi := 9
  else if (T <> nil) and (T.Size <= 8) then
    Hi := 18; // 56 bits of ibm
  ReadsBack(Hi, Digits, Exponent);
  while Lo < Hi do
  begin
    P := (Lo + Hi) div 2;
    if ReadsBack(P, D, E) then
    begin
      Hi := P;
      Digits := D;
      Exponent := E;
    end
    else
      Lo := P + 1;
  end;
  // next to a power of two one digit more can be further away
  while (Hi > 1) and ReadsBack(Hi - 1, D, E) do
  begin
    Dec(Hi);
    Digits := D;
    Exponent := E;
  end;
  N := Length(Digits);
  while (N > 1) and (Digits[N] = '0') do
    Dec(N);
  SetLength(Digits, N);
end;

function FloatToText(const V: TFloat80; T: TFloatType; Short: Boolean): string;
var
  A: TFloat80;
  E: Word;
  M: QWord;
  D: string;
  X: Integer;
begin
  E := PWord(PByte(@V) + 8)^;
  M := PQWord(@V)^;
  // 0, infinite, nan and what is no number have no digits to leave out
  if not Short or (E and $7FFF = $7FFF) or (M = 0) or
    ((E and $7FFF <> 0) and (M shr 63 = 0)) then
    Exit(F80ToText(V));
  // the sign by the bits
  A := V;
  PWord(PByte(@A) + 8)^ := E and $7FFF;
  ShortestDigits(A, T, D, X);
  Result := DecimalToText(D, X, 18, E and $8000 <> 0, '.');
end;

{ TFloatType }

function TFloatType.ToText(const B; Base: TDataBase): string;
begin
  if not Valid(B) then
    NoValue;
  Result := FloatToText(AsFloat(B), Self, ShortFloats);
end;

procedure TFloatType.GetRange(out Lo, Hi: Double);
begin
  Hi := MaxDouble;
  Lo := -Hi;
end;

procedure TFloatType.FromText(const S: string; Base: TDataBase; var B);
var
  V: TFloat80;
  Dot: TFormatSettings;
  Word_: string;
  Special: TDataBytes;
begin
  Word_ := UpperCase(Trim(S));
  if (Word_ = 'NAN') or (Word_ = 'INF') or (Word_ = '-INF') then
  begin
    if Word_ = 'NAN' then
      V := F80Nan
    else
      V := F80Infinity;
    PWord(PByte(@V) + 8)^ := $7FFF or (Ord(Word_[1] = '-') shl 15);
    SetFloat(V, Special);
    // the ibm types have none
    if F80ToText(AsFloat(Special)) <> Word_ then
      NoValue;
    Move(Special, B, Size);
    Exit;
  end;
  if S = '' then
    V := 0
  else if S = '-' then
    V := StrToFloat80('-0', FormatSettings)
  else if not TryStrToFloat80(S, V, FormatSettings) then
  begin
    // with a dot, or a whole number such as $10
    Dot := FormatSettings;
    Dot.ThousandSeparator := #0;
    Dot.DecimalSeparator := '.';
    if not TryStrToFloat80(S, V, Dot) then
      V := StrToInt64(S);
  end;
  SetFloat(V, B);
end;

type
  TSingleType = class(TFloatType)
    function ToDouble(const B; out V: Double): Boolean; override;
    procedure GetRange(out Lo, Hi: Double); override;
    function AsFloat(const B): TFloat80; override;
    procedure SetFloat(const V: TFloat80; var B); override;
  end;

  TDoubleType = class(TFloatType)
    function ToDouble(const B; out V: Double): Boolean; override;
    function AsFloat(const B): TFloat80; override;
    procedure SetFloat(const V: TFloat80; var B); override;
  end;

  TFloat80Type = class(TFloatType)
    function Valid(const B): Boolean; override;
    function AsFloat(const B): TFloat80; override;
    procedure SetFloat(const V: TFloat80; var B); override;
  end;

  THalfType = class(TFloatType)
    procedure GetRange(out Lo, Hi: Double); override;
    function Common: Boolean; override;
    function AsFloat(const B): TFloat80; override;
    procedure SetFloat(const V: TFloat80; var B); override;
  end;

  TIbmSingleType = class(TFloatType)
    procedure GetRange(out Lo, Hi: Double); override;
    function UsuallyBigEndian: Boolean; override;
    function AsFloat(const B): TFloat80; override;
    procedure SetFloat(const V: TFloat80; var B); override;
  end;

  TIbmDoubleType = class(TFloatType)
    procedure GetRange(out Lo, Hi: Double); override;
    function UsuallyBigEndian: Boolean; override;
    function AsFloat(const B): TFloat80; override;
    procedure SetFloat(const V: TFloat80; var B); override;
  end;

function TSingleType.ToDouble(const B; out V: Double): Boolean;
var
  S: Single;
begin
  Result := True;
  if LongWord(B) and $7FFFFFFF > $7F800000 then
    V := NaN
  else
  begin
    Move(B, S, SizeOf(S));
    V := S;
  end;
end;

procedure TSingleType.GetRange(out Lo, Hi: Double);
begin
  Hi := MaxSingle;
  Lo := -Hi;
end;

function TSingleType.AsFloat(const B): TFloat80;
var
  V: Single;
begin
  // a signaling nan stops the processor when it is loaded
  if LongWord(B) and $7FFFFFFF > $7F800000 then
    Exit(F80Nan);
  Move(B, V, SizeOf(V));
  Result := V;
end;

procedure TSingleType.SetFloat(const V: TFloat80; var B);
var
  F: Single;
begin
  F := F80ToSingle(V);
  Move(F, B, SizeOf(F));
end;

function TDoubleType.ToDouble(const B; out V: Double): Boolean;
begin
  Result := True;
  if QWord(B) and $7FFFFFFFFFFFFFFF > $7FF0000000000000 then
    V := NaN
  else
    Move(B, V, SizeOf(V));
end;

function TDoubleType.AsFloat(const B): TFloat80;
var
  V: Double;
begin
  if QWord(B) and $7FFFFFFFFFFFFFFF > $7FF0000000000000 then
    Exit(F80Nan);
  Move(B, V, SizeOf(V));
  Result := V;
end;

procedure TDoubleType.SetFloat(const V: TFloat80; var B);
var
  F: Double;
begin
  F := F80ToDouble(V);
  Move(F, B, SizeOf(F));
end;

// without the integer bit it is no value, the processor refuses it
function TFloat80Type.Valid(const B): Boolean;
begin
  Result := (PWord(PByte(@B) + 8)^ and $7FFF = 0) or (PByte(PByte(@B) + 7)^ and $80 <> 0);
end;

function TFloat80Type.AsFloat(const B): TFloat80;
begin
  Move(B, Result, SizeOf(Result));
end;

procedure TFloat80Type.SetFloat(const V: TFloat80; var B);
begin
  Move(V, B, SizeOf(V));
end;

procedure THalfType.GetRange(out Lo, Hi: Double);
begin
  Hi := 65504;
  Lo := -Hi;
end;

function THalfType.Common: Boolean;
begin
  Result := False;
end;

// ieee half: sign, 5 bit exponent, 10 bit fraction
function THalfType.AsFloat(const B): TFloat80;
var
  W, E, M: Word;
begin
  Move(B, W, 2);
  E := (W shr 10) and $1F;
  M := W and $3FF;
  if E = $1F then
  begin
    if M = 0 then
      Result := F80Infinity
    else
      Result := F80Nan;
  end
  else if E = 0 then
    Result := F80LdExp(Int64(M), -24)
  else
    Result := F80LdExp(Int64(M or $400), E - 25);
  if W and $8000 <> 0 then
    Result := -Result;
end;

procedure THalfType.SetFloat(const V: TFloat80; var B);
var
  W: Word;
  A, M: TFloat80;
  P: Integer;
  I: Int64;
begin
  A := F80Abs(V);
  if F80IsNan(V) then
    W := $7E00
  else if F80IsInfinite(V) or (A >= Int64(65520)) then // rounds to 65536
    W := $7C00
  else if A = Int64(0) then
    W := 0
  else
  begin
    F80Frexp(A, M, P); // A = M * 2^P, 0.5 <= M < 1
    if P < -13 then
      P := -13; // below the smallest exponent, not normalized
    // the unit of the last place is 2^(P - 11); a carry goes into the exponent
    I := F80Round(F80LdExp(A, 11 - P));
    W := Word((P + 13) shl 10) + Word(I);
  end;
  if not F80IsNan(V) and (PByte(PByte(@V) + 9)^ and $80 <> 0) then
    W := W or $8000;
  Move(W, B, 2);
end;

function TIbmSingleType.UsuallyBigEndian: Boolean;
begin
  Result := True;
end;

procedure TIbmSingleType.GetRange(out Lo, Hi: Double);
begin
  Hi := LdExp(1 - LdExp(1.0, -24), 252);
  Lo := -Hi;
end;

function TIbmSingleType.AsFloat(const B): TFloat80;
var
  V: Single;
begin
  Move(B, V, SizeOf(V));
  Result := IBMSingleToIEEESingle(V);
end;

procedure TIbmSingleType.SetFloat(const V: TFloat80; var B);
var
  F: Single;
begin
  F := IEEESingleToIBMSingle(V);
  Move(F, B, SizeOf(F));
end;

function TIbmDoubleType.UsuallyBigEndian: Boolean;
begin
  Result := True;
end;

procedure TIbmDoubleType.GetRange(out Lo, Hi: Double);
begin
  // rounded up: a double has 53 of the 56 bits
  Hi := LdExp(1.0, 252);
  Lo := -Hi;
end;

function TIbmDoubleType.AsFloat(const B): TFloat80;
var
  V: Double;
begin
  Move(B, V, SizeOf(V));
  Result := IBMDoubleToIEEEDouble(V);
end;

procedure TIbmDoubleType.SetFloat(const V: TFloat80; var B);
var
  F: Double;
begin
  F := IEEEDoubleToIBMDouble(V);
  Move(F, B, SizeOf(F));
end;

{ times }

const
  TICKS_SECOND = Int64(10000000);
  TICKS_DAY = 86400 * TICKS_SECOND;
  DAYS_TO_1899 = 693593; // 0001-01-01 to 1899-12-30, day 0 of TDateTime
  MAX_TICKS = Int64(3652059) * TICKS_DAY - 1; // the end of 9999
  TICKS_1601 = Int64(584388) * TICKS_DAY;
  TICKS_1899 = Int64(DAYS_TO_1899) * TICKS_DAY;
  TICKS_1970 = Int64(719162) * TICKS_DAY;

// False for a day or a time that does not exist
function TryEncodeTicks(Y, M, D, H, N, S: Word; Fraction: Int64; out Ticks: Int64): Boolean;
var
  Day: TDateTime;
begin
  Result := (Y >= 1) and (Y <= 9999) and (H < 24) and (N < 60) and (S < 60) and
    TryEncodeDate(Y, M, D, Day);
  if Result then
    Ticks := (Int64(Trunc(Day)) + DAYS_TO_1899) * TICKS_DAY +
      (Int64(H) * 3600 + N * 60 + S) * TICKS_SECOND + Fraction;
end;

procedure DecodeTicks(Ticks: Int64; out Y, M, D, H, N, S: Word; out Fraction: Int64);
var
  T: Int64;
  Day: TDateTime;
begin
  // not TDateTime(...): this would take the bits
  Day := Ticks div TICKS_DAY - DAYS_TO_1899;
  DecodeDate(Day, Y, M, D);
  T := Ticks mod TICKS_DAY;
  Fraction := T mod TICKS_SECOND;
  T := T div TICKS_SECOND;
  H := T div 3600;
  N := T div 60 mod 60;
  S := T mod 60;
end;

function TicksToText(Ticks: Int64): string;
var
  Y, M, D, H, N, S: Word;
  F: Int64;
begin
  DecodeTicks(Ticks, Y, M, D, H, N, S, F);
  Result := Format('%.4d-%.2d-%.2d %.2d:%.2d:%.2d', [Y, M, D, H, N, S]);
  if F <> 0 then
    if F mod 10000 = 0 then
      Result := Result + Format('.%.3d', [F div 10000])
    else
      Result := Result + Format('.%.7d', [F]);
end;

// yyyy-mm-dd[ hh:nn[:ss[.fffffff]]], a T instead of the blank is allowed
function TextToTicks(const Text: string; out Ticks: Int64): Boolean;
var
  P: Integer;

  // exactly Count digits
  function Digits(Count: Integer; out V: Word): Boolean;
  var
    i: Integer;
  begin
    V := 0;
    Result := False;
    for i := 1 to Count do
    begin
      if (P > Length(Text)) or not (Text[P] in ['0'..'9']) then
        Exit;
      V := V * 10 + Ord(Text[P]) - Ord('0');
      Inc(P);
    end;
    Result := True;
  end;

  function Next(C: Char): Boolean;
  begin
    Result := (P <= Length(Text)) and (Text[P] = C);
    if Result then
      Inc(P);
  end;

var
  Y, M, D, H, N, S: Word;
  F, Weight: Int64;
begin
  Result := False;
  P := 1;
  H := 0;
  N := 0;
  S := 0;
  F := 0;
  if not (Digits(4, Y) and Next('-') and Digits(2, M) and Next('-') and Digits(2, D)) then
    Exit;
  if Next(' ') or Next('T') then
  begin
    if not (Digits(2, H) and Next(':') and Digits(2, N)) then
      Exit;
    if Next(':') then
    begin
      if not Digits(2, S) then
        Exit;
      if Next('.') then
      begin
        Weight := TICKS_SECOND div 10;
        if (P > Length(Text)) then
          Exit;
        while (P <= Length(Text)) and (Text[P] in ['0'..'9']) and (Weight > 0) do
        begin
          Inc(F, Weight * (Ord(Text[P]) - Ord('0')));
          Weight := Weight div 10;
          Inc(P);
        end;
      end;
    end;
  end;
  Result := (P > Length(Text)) and TryEncodeTicks(Y, M, D, H, N, S, F, Ticks);
end;

constructor TTimeType.Create(const AId, AName, AShort: string; ASize: Integer; AUtc: Boolean);
begin
  inherited Create(AId, AName, AShort, '', ASize);
  if AUtc then
    FZone := ' UTC';
end;

function TTimeType.Common: Boolean;
begin
  Result := False;
end;

function TTimeType.Valid(const B): Boolean;
var
  Ticks: Int64;
begin
  Result := GetTicks(B, Ticks);
end;

function TTimeType.ToText(const B; Base: TDataBase): string;
var
  Ticks: Int64;
begin
  if not GetTicks(B, Ticks) then
    NoValue;
  Result := TicksToText(Ticks) + FZone;
end;

procedure TTimeType.FromText(const S: string; Base: TDataBase; var B);
var
  T: string;
  Ticks: Int64;
  Bytes: TDataBytes;
begin
  T := Trim(UpperCase(S));
  if FZone <> '' then
    if Copy(T, Length(T) - 2, 3) = 'UTC' then
      T := TrimRight(Copy(T, 1, Length(T) - 3))
    else if Copy(T, Length(T), 1) = 'Z' then
      SetLength(T, Length(T) - 1);
  if not TextToTicks(T, Ticks) or not SetTicks(Ticks, Bytes) then
    NoValue;
  Move(Bytes, B, FSize);
end;

type
  // seconds since 1970, signed
  TUnixType = class(TTimeType)
    function GetTicks(const B; out Ticks: Int64): Boolean; override;
    function SetTicks(const Ticks: Int64; var B): Boolean; override;
  end;

  // 100 ns since 1601
  TFileTimeType = class(TTimeType)
    function GetTicks(const B; out Ticks: Int64): Boolean; override;
    function SetTicks(const Ticks: Int64; var B): Boolean; override;
  end;

  // time in the lower, date in the upper word, steps of 2 seconds
  TDosTimeType = class(TTimeType)
    function GetTicks(const B; out Ticks: Int64): Boolean; override;
    function SetTicks(const Ticks: Int64; var B): Boolean; override;
  end;

  // a double: days since 1899-12-30, the fraction is the time of the day also
  // for negative days
  TOleTimeType = class(TTimeType)
    function GetTicks(const B; out Ticks: Int64): Boolean; override;
    function SetTicks(const Ticks: Int64; var B): Boolean; override;
  end;

  // the first three fields are numbers, the rest has no byte order
  TGuidType = class(TDataType)
    procedure ChangeOrder(var B); override;
    function Common: Boolean; override;
    function ToText(const B; Base: TDataBase): string; override;
    procedure FromText(const S: string; Base: TDataBase; var B); override;
  end;

function TUnixType.GetTicks(const B; out Ticks: Int64): Boolean;
var
  V: Int64;
begin
  if FSize = 4 then
    V := PLongInt(@B)^
  else
    V := PInt64(@B)^;
  Result := (V >= -(TICKS_1970 div TICKS_SECOND)) and
    (V <= (MAX_TICKS - TICKS_1970) div TICKS_SECOND);
  if Result then
    Ticks := TICKS_1970 + V * TICKS_SECOND;
end;

function TUnixType.SetTicks(const Ticks: Int64; var B): Boolean;
var
  V: Int64;
begin
  V := (Ticks - TICKS_1970) div TICKS_SECOND;
  Result := (Ticks mod TICKS_SECOND = 0) and
    ((FSize = 8) or ((V >= Low(LongInt)) and (V <= High(LongInt))));
  if Result then
    Move(V, B, FSize);
end;

function TFileTimeType.GetTicks(const B; out Ticks: Int64): Boolean;
var
  V: Int64;
begin
  V := PInt64(@B)^;
  Result := (V >= 0) and (V <= MAX_TICKS - TICKS_1601);
  if Result then
    Ticks := TICKS_1601 + V;
end;

function TFileTimeType.SetTicks(const Ticks: Int64; var B): Boolean;
begin
  Result := Ticks >= TICKS_1601;
  if Result then
    PInt64(@B)^ := Ticks - TICKS_1601;
end;

function TDosTimeType.GetTicks(const B; out Ticks: Int64): Boolean;
var
  T, D: Word;
begin
  T := PWord(@B)^;
  D := PWord(PByte(@B) + 2)^;
  Result := TryEncodeTicks(1980 + D shr 9, (D shr 5) and 15, D and 31,
    T shr 11, (T shr 5) and 63, (T and 31) * 2, 0, Ticks);
end;

function TDosTimeType.SetTicks(const Ticks: Int64; var B): Boolean;
var
  Y, M, D, H, N, S: Word;
  F: Int64;
begin
  DecodeTicks(Ticks, Y, M, D, H, N, S, F);
  Result := (Y >= 1980) and (Y <= 2107) and not Odd(S) and (F = 0);
  if Result then
    PLongWord(@B)^ := (LongWord((Y - 1980) shl 9 or M shl 5 or D) shl 16) or
      LongWord(H shl 11 or N shl 5 or S shr 1);
end;

function TOleTimeType.GetTicks(const B; out Ticks: Int64): Boolean;
var
  V: Double;
  Days: Int64;
begin
  Result := (PQWord(@B)^ shr 52) and $7FF < $7FF; // not nan or infinite
  if not Result then
    Exit;
  V := PDouble(@B)^;
  Result := (V > -657435) and (V < 2958466); // 0100 to 9999
  if not Result then
    Exit;
  Days := Trunc(V);
  // to the millisecond, a double has no more
  Ticks := TICKS_1899 + (Days * 86400000 + Round(Abs(V - Days) * 86400000)) * 10000;
  Result := Ticks <= MAX_TICKS;
end;

function TOleTimeType.SetTicks(const Ticks: Int64; var B): Boolean;
var
  Days, Rest: Int64;
  V: Double;
begin
  Days := Ticks div TICKS_DAY - DAYS_TO_1899;
  Rest := Ticks mod TICKS_DAY;
  Result := (Rest mod 10000 = 0) and (Days > -657435);
  if not Result then
    Exit;
  V := Rest div 10000 / 86400000;
  if Days < 0 then
    V := Days - V
  else
    V := Days + V;
  PDouble(@B)^ := V;
end;

{ TGuidType }

procedure TGuidType.ChangeOrder(var B);
var
  P: PByte;
begin
  P := @B;
  ReverseBytes(P[0], P[0], 4);
  ReverseBytes(P[4], P[4], 2);
  ReverseBytes(P[6], P[6], 2);
end;

function TGuidType.Common: Boolean;
begin
  Result := False;
end;

function TGuidType.ToText(const B; Base: TDataBase): string;
begin
  Result := GUIDToString(PGuid(@B)^);
end;

procedure TGuidType.FromText(const S: string; Base: TDataBase; var B);
var
  T: string;
  G: TGuid;
begin
  T := Trim(S);
  if Copy(T, 1, 1) <> '{' then
    T := '{' + T + '}';
  if not TryStringToGUID(T, G) then
    NoValue;
  Move(G, B, SizeOf(G));
end;

var
  TheSingle, TheDouble: TFloatType;

function SingleFloat: TFloatType;
begin
  Result := TheSingle;
end;

function DoubleFloat: TFloatType;
begin
  Result := TheDouble;
end;

procedure RegisterTypes;
const
  PM = #$C2#$B1; // plus-minus sign
begin
  // the order of the lists
  RegisterDataType(TIntegerType.Create('u8', '+ BYTE (8 bits)', '8 bit', 'BYTE', 1, False));
  RegisterDataType(TIntegerType.Create('s8', PM + ' BYTE (8 bits)', '', 'SIGBYTE', 1, True));
  RegisterDataType(TCharType.Create('char', 'CHAR (8 bits)', '', 'CHAR', 1));
  RegisterDataType(TCharType.Create('wchar', 'Wide CHAR (16 bits)', '', 'CHAR', 2));
  RegisterDataType(TIntegerType.Create('u16', '+ WORD (16 bits)', '16 bit', 'WORD', 2, False));
  RegisterDataType(TIntegerType.Create('s16', PM + ' WORD (16 bits)', '', 'SIGWORD', 2, True));
  RegisterDataType(TIntegerType.Create('u32', '+ Long WORD (32 bits)', '32 bit', 'LONGWORD', 4, False));
  RegisterDataType(TIntegerType.Create('s32', PM + ' Long WORD (32 bits)', '', 'SIGLONGWORD', 4, True));
  RegisterDataType(TIntegerType.Create('u64', '+ Quad WORD (64 bits)', '64 bit', 'QWORD', 8, False));
  RegisterDataType(TIntegerType.Create('s64', PM + ' Quad WORD (64 bits)', '', 'SIGQWORD', 8, True));
  RegisterDataType(THalfType.Create('float16', 'HALF Float (IEEE, 16 bits)', 'float16', 'EXTENDED', 2));
  TheSingle := TSingleType.Create('float32', 'SINGLE Float (IEEE, 32 bits)', 'float32', 'SINGLE', 4);
  RegisterDataType(TheSingle);
  TheDouble := TDoubleType.Create('float64', 'DOUBLE Float (IEEE, 64 bits)', 'float64', 'DOUBLE', 8);
  RegisterDataType(TheDouble);
  RegisterDataType(TFloat80Type.Create('float80', 'EXTENDED Float (IEEE, 80 bits)', 'float80', 'EXTENDED', 10));
  RegisterDataType(TIbmSingleType.Create('ibm32', 'SINGLE Float (IBM, 32 bits)', 'ibm32', 'EXTENDED', 4));
  RegisterDataType(TIbmDoubleType.Create('ibm64', 'DOUBLE Float (IBM, 64 bits)', 'ibm64', 'EXTENDED', 8));
  RegisterDataType(TUnixType.Create('unix32', 'Unix time (32 bits)', 'unix32', 4, True));
  RegisterDataType(TUnixType.Create('unix64', 'Unix time (64 bits)', 'unix64', 8, True));
  RegisterDataType(TFileTimeType.Create('filetime', 'FILETIME (64 bits)', 'filetime', 8, True));
  RegisterDataType(TDosTimeType.Create('dostime', 'DOS date and time (32 bits)', 'dostime', 4, False));
  RegisterDataType(TOleTimeType.Create('oledate', 'OLE date (64 bits)', 'oledate', 8, False));
  RegisterDataType(TGuidType.Create('guid', 'GUID (128 bits)', 'guid', '', 16));
end;

procedure FreeTypes;
var
  T: TDataType;
begin
  for T in Types do
    T.Free;
  Types := nil;
end;

initialization
  RegisterTypes;

finalization
  FreeTypes;

end.
