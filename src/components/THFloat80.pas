{ Tiny Hexer - the 80 bit float (x87 extended) on win32 and win64
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/. }

{ Tiny Hexer reads and writes 80 bit floats (10 bytes) and calculates with
  them. On win32 this is the Extended of the compiler. On win64 fpc has no
  80 bit type (Extended is Double there), but the processor still has the x87
  unit: TFloat80 is a record of 10 bytes with operators, the calculations run
  on the x87 unit in small assembler routines.

  The functions below (F80Sqrt, F80ToDecimal, StrToFloat80, ...) exist on
  both platforms, so the code that uses them is the same. Tiny Hexer itself is
  built for win64 only; the win32 branch stays as the reference of the test
  tests\float80, which compares the results of both. }
unit THFloat80;

{$MODE DELPHI}
{$MODESWITCH ADVANCEDRECORDS}

interface

uses
  SysUtils;

type
{$IFDEF FPC_HAS_TYPE_EXTENDED}
  TFloat80 = Extended;
{$ELSE}
  TFloat80 = packed record
    Mantissa: QWord;
    SignExp: Word;
    class operator Implicit(const V: Double): TFloat80;
    class operator Implicit(const V: Single): TFloat80;
    class operator Implicit(const V: Int64): TFloat80;
    // without it a QWord would go through Single
    class operator Implicit(const V: QWord): TFloat80;
    // to a double only by an explicit cast: no silent loss of precision
    class operator Explicit(const V: TFloat80): Double;
    class operator Explicit(const V: TFloat80): Single;
    class operator Add(const A, B: TFloat80): TFloat80;
    class operator Subtract(const A, B: TFloat80): TFloat80;
    class operator Multiply(const A, B: TFloat80): TFloat80;
    class operator Divide(const A, B: TFloat80): TFloat80;
    class operator Negative(const A: TFloat80): TFloat80;
    class operator Positive(const A: TFloat80): TFloat80;
    class operator Equal(const A, B: TFloat80): Boolean;
    class operator NotEqual(const A, B: TFloat80): Boolean;
    class operator LessThan(const A, B: TFloat80): Boolean;
    class operator LessThanOrEqual(const A, B: TFloat80): Boolean;
    class operator GreaterThan(const A, B: TFloat80): Boolean;
    class operator GreaterThanOrEqual(const A, B: TFloat80): Boolean;
  end;
{$ENDIF}
  PFloat80 = ^TFloat80;

const
  FLOAT80_SIZE = 10;

// the functions of the math unit and of the system unit for TFloat80
function F80Sqrt(const X: TFloat80): TFloat80;
function F80Sin(const X: TFloat80): TFloat80;
function F80Cos(const X: TFloat80): TFloat80;
function F80Tan(const X: TFloat80): TFloat80;
function F80ArcTan(const X: TFloat80): TFloat80;
function F80ArcTan2(const Y, X: TFloat80): TFloat80;
function F80ArcSin(const X: TFloat80): TFloat80;
function F80ArcCos(const X: TFloat80): TFloat80;
function F80Ln(const X: TFloat80): TFloat80;
function F80Log10(const X: TFloat80): TFloat80;
function F80Log2(const X: TFloat80): TFloat80;
function F80Exp(const X: TFloat80): TFloat80;
function F80Power(const Base, Exponent: TFloat80): TFloat80;
function F80IntPower(const Base: TFloat80; Exponent: Integer): TFloat80;
function F80Int(const X: TFloat80): TFloat80;
function F80Frac(const X: TFloat80): TFloat80;
function F80Abs(const X: TFloat80): TFloat80;
function F80Trunc(const X: TFloat80): Int64;
function F80Round(const X: TFloat80): Int64;   // to even on .5, as Round
function F80Floor(const X: TFloat80): Int64;
function F80Ceil(const X: TFloat80): Int64;
// X * 2^N
function F80LdExp(const X: TFloat80; N: Integer): TFloat80;
// X = Mantissa * 2^Exponent, 0.5 <= |Mantissa| < 1 (0 for 0)
procedure F80Frexp(const X: TFloat80; out Mantissa: TFloat80; out Exponent: Integer);

function F80IsNan(const X: TFloat80): Boolean;
function F80IsInfinite(const X: TFloat80): Boolean;
function F80Nan: TFloat80;
function F80Infinity: TFloat80;
// pi with 64 bits (Pi of fpc is a Double on win64)
function F80Pi: TFloat80;
function F80FromInt64(I: Int64): TFloat80;
function F80FromQWord(Q: QWord): TFloat80;
// from -2^63 to 2^64-1, the bits
function F80TruncToQWord(const X: TFloat80): QWord;
function F80ToDouble(const X: TFloat80): Double;
function F80ToSingle(const X: TFloat80): Single;
// to the Extended of the compiler: the same on win32, a Double on win64
function F80ToExtended(const X: TFloat80): Extended;

{ the decimal digits of a finite X (normal, denormal or pseudo-denormal; the
  sign is ignored): Digits holds Count digits, the value is
  0.Digits * 10^Exponent, rounded to the nearest (a tie away from zero, as
  Str). }
procedure F80ToDecimal(const X: TFloat80; Count: Integer; out Digits: string;
  out Exponent: Integer);
{ the same (F80ToDecimal calls it; the tests compare it with Str on win32) }
procedure F80ToDecimalExact(const X: TFloat80; Count: Integer; out Digits: string;
  out Exponent: Integer);

{ text to TFloat80: [+-]digits[sep digits][E[+-]digits]; leading and trailing
  blanks are allowed. False for an invalid text; too large gives infinity
  (as TryStrToFloat on win32). }
function TryStrToFloat80(const S: string; out Value: TFloat80;
  const FS: TFormatSettings): Boolean;
function StrToFloat80(const S: string; const FS: TFormatSettings): TFloat80;
// number to text like FloatToStr of delphi 2006 (format ffGeneral, 18 digits), but -0 has its sign
function F80ToText(const Value: TFloat80; DecimalSeparator: Char = '.'): string;

implementation

uses
  Math, SysConst, THBigNum;

procedure F80ToDecimalExact(const X: TFloat80; Count: Integer; out Digits: string;
  out Exponent: Integer);
var
  M: TBin;
  E: Integer;
begin
  SetLength(M, 2);
  Move(X, M[0], 8);
  E := PWord(PByte(@X) + 8)^ and $7FFF;
  // exponent 0 (denormal, pseudo-denormal) means 2^(1 - 16383), as exponent 1
  if E = 0 then
    E := 1;
  ExactDecimal(M, E - 16383 - 63, Count, Digits, Exponent);
end;

{$IFDEF FPC_HAS_TYPE_EXTENDED}

{ --------------------------------------------------------------------------
  win32: the compiler's Extended }

function F80Sqrt(const X: TFloat80): TFloat80; begin Result := Sqrt(X); end;
function F80Sin(const X: TFloat80): TFloat80; begin Result := Sin(X); end;
function F80Cos(const X: TFloat80): TFloat80; begin Result := Cos(X); end;
function F80Tan(const X: TFloat80): TFloat80; begin Result := Math.Tan(X); end;
function F80ArcTan(const X: TFloat80): TFloat80; begin Result := ArcTan(X); end;
function F80ArcTan2(const Y, X: TFloat80): TFloat80; begin Result := Math.ArcTan2(Y, X); end;
function F80Ln(const X: TFloat80): TFloat80; begin Result := Ln(X); end;
function F80Log2(const X: TFloat80): TFloat80; begin Result := Math.Log2(X); end;
function F80Exp(const X: TFloat80): TFloat80; begin Result := Exp(X); end;
function F80Int(const X: TFloat80): TFloat80; begin Result := Int(X); end;
function F80Frac(const X: TFloat80): TFloat80; begin Result := Frac(X); end;
function F80Abs(const X: TFloat80): TFloat80; begin Result := Abs(X); end;
function F80Trunc(const X: TFloat80): Int64; begin Result := Trunc(X); end;
function F80Round(const X: TFloat80): Int64; begin Result := Round(X); end;
function F80LdExp(const X: TFloat80; N: Integer): TFloat80; begin Result := Math.LdExp(X, N); end;
function F80IsNan(const X: TFloat80): Boolean; begin Result := Math.IsNan(X); end;
function F80IsInfinite(const X: TFloat80): Boolean; begin Result := Math.IsInfinite(X); end;
function F80Nan: TFloat80; begin Result := Math.NaN; end;
function F80Infinity: TFloat80; begin Result := Math.Infinity; end;
function F80ToDouble(const X: TFloat80): Double; begin Result := X; end;
function F80ToSingle(const X: TFloat80): Single; begin Result := X; end;
function F80ToExtended(const X: TFloat80): Extended; begin Result := X; end;


function TryStrToFloat80(const S: string; out Value: TFloat80;
  const FS: TFormatSettings): Boolean;
begin
  Result := TryStrToFloat(S, Value, FS);
end;

{$ELSE}

{ --------------------------------------------------------------------------
  win64: the x87 unit in assembler. Windows sets its precision to 53 bits:
  each routine sets 64 bits (and all exceptions masked) and restores the
  control word afterwards. The parameters come in rcx, rdx, r8, r9; the home
  area of the caller ([rsp+8]..) holds the control words. }

{$ASMMODE INTEL}

const
  OP_ADD = 0; OP_SUB = 1; OP_MUL = 2; OP_DIV = 3; OP_POWER = 4; OP_ATAN2 = 5; OP_SCALE = 6;
  OP_SQRT = 0; OP_SIN = 1; OP_COS = 2; OP_TAN = 3; OP_ATAN = 4; OP_LN = 5;
  OP_LOG10 = 6; OP_LOG2 = 7; OP_EXP = 8; OP_INT = 9; OP_ABS = 10; OP_NEG = 11;
  OP_RNDINT = 12;

{ R := A op B }
function x87Binary(Op: PtrInt; A, B, R: Pointer): PtrInt; assembler; nostackframe;
asm
  fnstcw word ptr [rsp + 8]
  mov word ptr [rsp + 16], 037Fh
  fldcw word ptr [rsp + 16]
  fld tbyte ptr [r8]        // st1 = B
  fld tbyte ptr [rdx]       // st0 = A
  cmp rcx, 0
  je @@add
  cmp rcx, 1
  je @@sub
  cmp rcx, 2
  je @@mul
  cmp rcx, 3
  je @@div
  cmp rcx, 4
  je @@power
  cmp rcx, 6
  je @@scale
  // atan2: arctan(A / B), fpatan takes st1 / st0
  fxch st(1)
  fpatan
  jmp @@store1
@@add:
  fadd st(0), st(1)
  jmp @@store2
@@sub:
  fsub st(0), st(1)
  jmp @@store2
@@mul:
  fmul st(0), st(1)
  jmp @@store2
@@div:
  fdiv st(0), st(1)
  jmp @@store2
@@power:
  // B * log2(A), then 2^that
  fyl2x
  fld st(0)
  frndint
  fsub st(1), st(0)
  fxch st(1)
  f2xm1
  fld1
  faddp st(1), st(0)
  fscale
  fstp st(1)
  jmp @@store1
@@scale:
  // A * 2^trunc(B)
  fscale
  jmp @@store2
@@store2:
  fstp tbyte ptr [r9]
  fstp st(0)
  jmp @@done
@@store1:
  fstp tbyte ptr [r9]
@@done:
  fnstsw ax
  movzx eax, ax
  and eax, 0Dh
  fnclex
  fldcw word ptr [rsp + 8]
end;

{ R := op(A) }
function x87Unary(Op: PtrInt; A, R: Pointer): PtrInt; assembler; nostackframe;
asm
  fnstcw word ptr [rsp + 8]
  mov word ptr [rsp + 16], 037Fh
  cmp rcx, 9                // int: rounding toward zero
  jne @@cw
  mov word ptr [rsp + 16], 0F7Fh
@@cw:
  fldcw word ptr [rsp + 16]
  fld tbyte ptr [rdx]
  cmp rcx, 0
  je @@sqrt
  cmp rcx, 1
  je @@sin
  cmp rcx, 2
  je @@cos
  cmp rcx, 3
  je @@tan
  cmp rcx, 4
  je @@atan
  cmp rcx, 5
  je @@ln
  cmp rcx, 6
  je @@log10
  cmp rcx, 7
  je @@log2
  cmp rcx, 8
  je @@exp
  cmp rcx, 10
  je @@abs
  cmp rcx, 11
  je @@neg
  // 9 (int) and 12 (round to an integral value): the rounding of the control word
  frndint
  jmp @@store
@@sqrt:
  fsqrt
  jmp @@store
@@sin:
  fsin
  jmp @@store
@@cos:
  fcos
  jmp @@store
@@tan:
  fptan
  fstp st(0)                // fptan pushes 1.0
  jmp @@store
@@atan:
  fld1
  fpatan
  jmp @@store
@@ln:
  fldln2
  fxch st(1)
  fyl2x
  jmp @@store
@@log10:
  fldlg2
  fxch st(1)
  fyl2x
  jmp @@store
@@log2:
  fld1
  fxch st(1)
  fyl2x
  jmp @@store
@@exp:
  // the exp of fpc 3.2.2 on win32 (from the AMath library of Wolfgang
  // Ehrhardt): frac(z) by modular arithmetic, 2^frac by f2xm1
  fldl2e
  fmul st(0), st(1)         // z = d * log2(e)
  frndint                   // st0 = int(z), st1 = d
  mov rax, 3FE62E42FEE00000h  // ln2 hi
  mov [rsp + 24], rax
  fld qword ptr [rsp + 24]
  fmul st(0), st(1)
  fsubp st(2), st(0)
  mov rax, 3DEA39EF35793C76h  // ln2 lo
  mov [rsp + 24], rax
  fld qword ptr [rsp + 24]
  fmul st(0), st(1)
  fsubp st(2), st(0)
  fxch st(1)                // (d - int(z) * ln2 hi) - int(z) * ln2 lo
  fldl2e
  fmulp st(1), st(0)        // frac(z)
  // |frac(z)| > 1 is possible, and frac(z) is a nan for an infinite d
  fld st(0)
  fabs
  fld1
  fcompp
  fnstsw ax
  sahf
  jp @@exp3                 // nan
  jae @@exp1                // |frac(z)| <= 1
  fld st(1)
  fabs
  mov dword ptr [rsp + 24], 46C00000h  // 24576.0
  fcomp dword ptr [rsp + 24]
  fnstsw ax
  sahf
  jb @@exp0                 // |int(z)| < 24576
@@exp3:
  fstp st(0)                // frac(z) := 0
  fldz
  jmp @@exp1
@@exp0:
  // 2^frac(z) - 1 as N * (N + 2), N = 2^(frac(z) / 2) - 1
  mov dword ptr [rsp + 24], 3F000000h  // 0.5
  fmul dword ptr [rsp + 24]
  f2xm1
  fld st(0)
  mov dword ptr [rsp + 24], 40000000h  // 2.0
  fadd dword ptr [rsp + 24]
  fmulp st(1), st(0)
  jmp @@exp2
@@exp1:
  f2xm1
@@exp2:
  fld1
  faddp st(1), st(0)
  fscale
  fstp st(1)
  jmp @@store
@@abs:
  fabs
  jmp @@store
@@neg:
  fchs
@@store:
  fstp tbyte ptr [r8]
  fnstsw ax
  movzx eax, ax
  and eax, 0Dh
  fnclex
  fldcw word ptr [rsp + 8]
end;

{ -1, 0, 1 for A < B, A = B, A > B; 2 if one is a NAN }
function x87Compare(A, B: Pointer): PtrInt; assembler; nostackframe;
asm
  fnstcw word ptr [rsp + 8]
  mov word ptr [rsp + 16], 037Fh
  fldcw word ptr [rsp + 16]
  fld tbyte ptr [rdx]       // st1 = B
  fld tbyte ptr [rcx]       // st0 = A
  fcomip st(0), st(1)
  fstp st(0)
  mov rax, 2
  jp @@done
  mov rax, 0
  je @@done
  mov rax, -1
  jb @@done
  mov rax, 1
@@done:
  mov rdx, rax
  fnstsw ax
  movzx eax, ax
  and eax, 1
  shl eax, 8
  and rdx, 0FFh
  or rax, rdx
  fnclex
  fldcw word ptr [rsp + 8]
end;

function x87FromDouble(D, R: Pointer): PtrInt; assembler; nostackframe;
asm
  fld qword ptr [rcx]
  fstp tbyte ptr [rdx]
  fnstsw ax
  movzx eax, ax
  and eax, 0Dh
  fnclex
end;

function x87FromSingle(S, R: Pointer): PtrInt; assembler; nostackframe;
asm
  fld dword ptr [rcx]
  fstp tbyte ptr [rdx]
  fnstsw ax
  movzx eax, ax
  and eax, 0Dh
  fnclex
end;

procedure x87FromInt64(I, R: Pointer); assembler; nostackframe;
asm
  fild qword ptr [rcx]
  fstp tbyte ptr [rdx]
end;

function x87ToDouble(A, D: Pointer): PtrInt; assembler; nostackframe;
asm
  fnstcw word ptr [rsp + 8]
  mov word ptr [rsp + 16], 037Fh
  fldcw word ptr [rsp + 16]
  fld tbyte ptr [rcx]
  fstp qword ptr [rdx]
  fnstsw ax
  movzx eax, ax
  and eax, 0Dh
  fnclex
  fldcw word ptr [rsp + 8]
end;

function x87ToSingle(A, S: Pointer): PtrInt; assembler; nostackframe;
asm
  fnstcw word ptr [rsp + 8]
  mov word ptr [rsp + 16], 037Fh
  fldcw word ptr [rsp + 16]
  fld tbyte ptr [rcx]
  fstp dword ptr [rdx]
  fnstsw ax
  movzx eax, ax
  and eax, 0Dh
  fnclex
  fldcw word ptr [rsp + 8]
end;

{ I := A as an integer; Chop <> 0: toward zero, else to the nearest (even) }
function x87ToInt64(A, I: Pointer; Chop: PtrInt): PtrInt; assembler; nostackframe;
asm
  fnstcw word ptr [rsp + 8]
  mov word ptr [rsp + 16], 037Fh
  test r8, r8
  jz @@cw
  mov word ptr [rsp + 16], 0F7Fh
@@cw:
  fldcw word ptr [rsp + 16]
  fld tbyte ptr [rcx]
  fistp qword ptr [rdx]
  fnstsw ax
  movzx eax, ax
  and eax, 0Dh
  fnclex
  fldcw word ptr [rsp + 8]
end;

const
  ST_INVALID = 1; ST_ZERODIVIDE = 4; ST_OVERFLOW = 8;

{ the status bits invalid, zero divide and overflow as exceptions: on win32
  fpc unmasks these three, so the same operations raise the same there }
procedure CheckStatus(Status: PtrInt);
begin
  if Status and ST_INVALID <> 0 then
    raise EInvalidOp.Create(SInvalidOp)
  else if Status and ST_ZERODIVIDE <> 0 then
    raise EZeroDivide.Create(SDivByZero)
  else if Status and ST_OVERFLOW <> 0 then
    raise EOverflow.Create(SOverflow);
end;

function Unary(Op: PtrInt; const X: TFloat80): TFloat80;
begin
  CheckStatus(x87Unary(Op, @X, @Result));
end;

function Binary(Op: PtrInt; const A, B: TFloat80): TFloat80;
begin
  CheckStatus(x87Binary(Op, @A, @B, @Result));
end;

function Compare(const A, B: TFloat80): PtrInt;
begin
  Result := x87Compare(@A, @B);
  CheckStatus(Result shr 8);
  Result := Result and $FF;
  if Result = $FF then
    Result := -1;
end;

{ TFloat80 }

class operator TFloat80.Implicit(const V: Double): TFloat80;
begin
  CheckStatus(x87FromDouble(@V, @Result));
end;

class operator TFloat80.Implicit(const V: Single): TFloat80;
begin
  CheckStatus(x87FromSingle(@V, @Result));
end;

class operator TFloat80.Implicit(const V: Int64): TFloat80;
begin
  x87FromInt64(@V, @Result);
end;

class operator TFloat80.Implicit(const V: QWord): TFloat80;
var
  H: Int64;
begin
  if Int64(V) >= 0 then
    x87FromInt64(@V, @Result)
  else
  begin
    // the upper 63 bits doubled (exact), then the lowest bit (64 bits fit)
    H := Int64(V shr 1);
    x87FromInt64(@H, @Result);
    Result := Result + Result + TFloat80(Int64(V and 1));
  end;
end;

class operator TFloat80.Explicit(const V: TFloat80): Double;
begin
  CheckStatus(x87ToDouble(@V, @Result));
end;

class operator TFloat80.Explicit(const V: TFloat80): Single;
begin
  CheckStatus(x87ToSingle(@V, @Result));
end;

class operator TFloat80.Add(const A, B: TFloat80): TFloat80;
begin
  CheckStatus(x87Binary(OP_ADD, @A, @B, @Result));
end;

class operator TFloat80.Subtract(const A, B: TFloat80): TFloat80;
begin
  CheckStatus(x87Binary(OP_SUB, @A, @B, @Result));
end;

class operator TFloat80.Multiply(const A, B: TFloat80): TFloat80;
begin
  CheckStatus(x87Binary(OP_MUL, @A, @B, @Result));
end;

class operator TFloat80.Divide(const A, B: TFloat80): TFloat80;
begin
  CheckStatus(x87Binary(OP_DIV, @A, @B, @Result));
end;

class operator TFloat80.Negative(const A: TFloat80): TFloat80;
begin
  CheckStatus(x87Unary(OP_NEG, @A, @Result));
end;

class operator TFloat80.Positive(const A: TFloat80): TFloat80;
begin
  Result := A;
end;

class operator TFloat80.Equal(const A, B: TFloat80): Boolean;
begin
  Result := Compare(A, B) = 0;
end;

class operator TFloat80.NotEqual(const A, B: TFloat80): Boolean;
begin
  Result := Compare(A, B) <> 0;
end;

class operator TFloat80.LessThan(const A, B: TFloat80): Boolean;
begin
  Result := Compare(A, B) = -1;
end;

class operator TFloat80.LessThanOrEqual(const A, B: TFloat80): Boolean;
var
  C: PtrInt;
begin
  C := Compare(A, B);
  Result := (C = -1) or (C = 0);
end;

class operator TFloat80.GreaterThan(const A, B: TFloat80): Boolean;
begin
  Result := Compare(A, B) = 1;
end;

class operator TFloat80.GreaterThanOrEqual(const A, B: TFloat80): Boolean;
var
  C: PtrInt;
begin
  C := Compare(A, B);
  Result := (C = 1) or (C = 0);
end;

function F80IsNan(const X: TFloat80): Boolean;
begin
  Result := ((X.SignExp and $7FFF) = $7FFF) and ((X.Mantissa shl 1) <> 0);
end;

function F80IsInfinite(const X: TFloat80): Boolean;
begin
  Result := ((X.SignExp and $7FFF) = $7FFF) and ((X.Mantissa shl 1) = 0);
end;

function F80Nan: TFloat80;
begin
  // the quiet nan the fpu gives for 0/0 (the "indefinite")
  Result.Mantissa := QWord($C000000000000000);
  Result.SignExp := $FFFF;
end;

function F80Infinity: TFloat80;
begin
  Result.Mantissa := QWord($8000000000000000);
  Result.SignExp := $7FFF;
end;

function F80ToDouble(const X: TFloat80): Double;
begin
  CheckStatus(x87ToDouble(@X, @Result));
end;

function F80ToExtended(const X: TFloat80): Extended;
begin
  CheckStatus(x87ToDouble(@X, @Result));
end;

function F80ToSingle(const X: TFloat80): Single;
begin
  CheckStatus(x87ToSingle(@X, @Result));
end;

function F80Sqrt(const X: TFloat80): TFloat80; begin Result := Unary(OP_SQRT, X); end;
function F80Sin(const X: TFloat80): TFloat80; begin Result := Unary(OP_SIN, X); end;
function F80Cos(const X: TFloat80): TFloat80; begin Result := Unary(OP_COS, X); end;
function F80Tan(const X: TFloat80): TFloat80; begin Result := Unary(OP_TAN, X); end;
function F80ArcTan(const X: TFloat80): TFloat80; begin Result := Unary(OP_ATAN, X); end;
function F80ArcTan2(const Y, X: TFloat80): TFloat80; begin Result := Binary(OP_ATAN2, Y, X); end;
function F80Ln(const X: TFloat80): TFloat80; begin Result := Unary(OP_LN, X); end;
function F80Log2(const X: TFloat80): TFloat80; begin Result := Unary(OP_LOG2, X); end;
function F80Exp(const X: TFloat80): TFloat80; begin Result := Unary(OP_EXP, X); end;
function F80Int(const X: TFloat80): TFloat80; begin Result := Unary(OP_INT, X); end;
function F80Abs(const X: TFloat80): TFloat80; begin Result := Unary(OP_ABS, X); end;

function F80Frac(const X: TFloat80): TFloat80;
begin
  Result := X - F80Int(X);
end;

{ as Trunc and Round on win32: an invalid operation outside of int64 }
procedure CheckInt64Range(const X: TFloat80);
const
  // 2^63
  LIMIT: TFloat80 = (Mantissa: QWord($8000000000000000); SignExp: $403E);
begin
  if F80IsNan(X) or (X >= LIMIT) or (X < -LIMIT) then
    raise EInvalidOp.Create('Invalid floating point operation');
end;

function F80Trunc(const X: TFloat80): Int64;
begin
  CheckInt64Range(X);
  CheckStatus(x87ToInt64(@X, @Result, 1));
end;

function F80Round(const X: TFloat80): Int64;
begin
  // (a value just below 2^63 may round up to it)
  CheckInt64Range(X);
  CheckStatus(x87ToInt64(@X, @Result, 0));
end;

function F80LdExp(const X: TFloat80; N: Integer): TFloat80;
begin
  Result := Binary(OP_SCALE, X, F80FromInt64(N));
end;


{ text to TFloat80, rounded once to the nearest (a tie to even) as the
  conversion of fpc on win32: the decimal value as a big integer N and a
  power of ten, then the top 64 bits of N * 10^E (or of N * 2^S / 10^-E) and
  whether the rest is above, at or below the half. }

function TryStrToFloat80(const S: string; out Value: TFloat80;
  const FS: TFormatSettings): Boolean;
const
  MAX_DIGITS = 40;            // more significant digits only count as "above 0"
var
  i, Digits, Exp10, Bits, Keep, Biased, Shift: Integer;
  N, Q: TBin;
  Neg, Sticky, MoreDigits, RoundUp: Boolean;
  M: QWord;
begin
  Result := False;
  Value := Int64(0);
  if not TextToDecimal(S, FS.DecimalSeparator, MAX_DIGITS, Neg, N, Digits, Exp10, MoreDigits) then
    Exit;
  Result := True;
  if Length(N) = 0 then
  begin
    if Neg then
      Value := -Value;
    Exit;
  end;
  // the value lies between 10^(Exp10 + Digits - 1) and 10^(Exp10 + Digits)
  if Exp10 + Digits > 4934 then
    Value := F80Infinity
  else if Exp10 + Digits < -4952 then
    Value := Int64(0)
  else
  begin
    ExactBits(N, Exp10, 66, Q, Shift, Sticky);
    Sticky := Sticky or MoreDigits;
    Bits := BinBits(Q);
    // value = 1.xxx * 2^(Bits - 1 + Shift)
    Biased := Bits - 1 + Shift + 16383;
    if Biased >= 1 then
      Keep := 64
    else
      Keep := 64 - (1 - Biased);  // a denormal: fewer bits
    if Keep < 0 then
      Value := Int64(0)
    else
    begin
      // the kept bits: Bits - Keep .. Bits - 1, the round bit below them
      M := 0;
      for i := Bits - 1 downto Bits - Keep do
        M := (M shl 1) or QWord(Ord(BinBit(Q, i)));
      RoundUp := BinBit(Q, Bits - Keep - 1) and (Sticky or BinAnyBelow(Q, Bits - Keep - 1) or Odd(M));
      if RoundUp then
      begin
        Inc(M);
        if (Keep = 64) and (M = 0) then
        begin
          // 1.111..1 rounded up to 10.000..0
          M := QWord($8000000000000000);
          Inc(Biased);
        end
      end;
      if Biased >= 32767 then
        Value := F80Infinity
      else if Keep = 64 then
      begin
        Value.Mantissa := M;
        Value.SignExp := Biased;
      end
      else
      begin
        Value.Mantissa := M;
        Value.SignExp := 0;
        if M and QWord($8000000000000000) <> 0 then
          Value.SignExp := 1;
      end;
    end;
  end;
  if Neg then
    Value := -Value;
end;

{$ENDIF}

{ ---------------------------------------------------------------------------
  both platforms: the formulas of the math unit of fpc 3.2.2, so that win64
  gives the same bits as win32 }

const
  // 1 / ln(10) and pi, as the extended constants of the math unit
  LOG10_E: array[0..9] of Byte = ($95, $71, $28, $37, $A9, $D8, $5B, $DE, $FD, $3F);
  PI_80: array[0..9] of Byte = ($35, $C2, $68, $21, $A2, $DA, $0F, $C9, $00, $40);

function F80FromInt64(I: Int64): TFloat80;
begin
  Result := I;
end;

function F80FromQWord(Q: QWord): TFloat80;
begin
  if Q <= QWord(High(Int64)) then
    Result := F80FromInt64(Int64(Q))
  else // exact, the mantissa has 64 bits
    Result := F80FromInt64(Int64(Q shr 1)) * F80FromInt64(2) + F80FromInt64(Int64(Q and 1));
end;

function F80TruncToQWord(const X: TFloat80): QWord;
var
  Half: TFloat80;
begin
  Half := F80FromQWord(QWord(1) shl 63);
  if X >= Half then
    Result := QWord(F80Trunc(X - Half)) or (QWord(1) shl 63)
  else
    Result := QWord(F80Trunc(X));
end;

function One: TFloat80; inline;
begin
  Result := Int64(1);
end;

function Zero: TFloat80; inline;
begin
  Result := Int64(0);
end;

function F80Pi: TFloat80;
begin
  Result := PFloat80(@PI_80)^;
end;

function F80Log10(const X: TFloat80): TFloat80;
begin
  Result := F80Ln(X) * PFloat80(@LOG10_E)^;
end;

function F80ArcSin(const X: TFloat80): TFloat80;
begin
  Result := F80ArcTan2(X, F80Sqrt((One - X) * (One + X)));
end;

function F80ArcCos(const X: TFloat80): TFloat80;
begin
  if F80Abs(X) = One then
  begin
    if X < Zero then
      Result := PFloat80(@PI_80)^
    else
      Result := Zero;
  end
  else
    Result := F80ArcTan2(F80Sqrt((One - X) * (One + X)), X);
end;

function F80IntPower(const Base: TFloat80; Exponent: Integer): TFloat80;
var
  i: LongInt;
  B: TFloat80;
begin
  B := Base;
  if (B = Zero) and (Exponent = 0) then
    Result := One
  else
  begin
    if Exponent < 0 then
      B := One / B;
    i := Abs(Exponent);
    Result := One;
    while i > 0 do
    begin
      while (i and 1) = 0 do
      begin
        i := i shr 1;
        B := B * B;
      end;
      i := i - 1;
      Result := Result * B;
    end;
  end;
end;

function F80Power(const Base, Exponent: TFloat80): TFloat80;
begin
  if Exponent = Zero then
    Result := One
  else if (Base = Zero) and (Exponent > Zero) then
    Result := Zero
  else if (F80Abs(Exponent) <= F80FromInt64(MaxInt)) and (F80Frac(Exponent) = Zero) then
    Result := F80IntPower(Base, F80Trunc(Exponent))
  else
    Result := F80Exp(Exponent * F80Ln(Base));
end;

{ as Floor64 and Ceil64, but an invalid operation instead of an overflow }
function F80Floor(const X: TFloat80): Int64;
begin
  Result := F80Trunc(X);
  if F80Frac(X) < Zero then
  begin
    if Result = Low(Int64) then
      raise EInvalidOp.Create(SInvalidOp);
    Dec(Result);
  end;
end;

function F80Ceil(const X: TFloat80): Int64;
begin
  Result := F80Trunc(X);
  if F80Frac(X) > Zero then
  begin
    if Result = High(Int64) then
      raise EInvalidOp.Create(SInvalidOp);
    Inc(Result);
  end;
end;

{ both platforms from the bits: Str of fpc rounds the 18th digit wrongly now
  and then (e.g. ...061 for ...0604) }
procedure F80ToDecimal(const X: TFloat80; Count: Integer; out Digits: string;
  out Exponent: Integer);
begin
  F80ToDecimalExact(X, Count, Digits, Exponent);
end;

{ both platforms, by the bits (Math.Frexp loops endlessly on infinity) }
procedure F80Frexp(const X: TFloat80; out Mantissa: TFloat80; out Exponent: Integer);
var
  E: Integer;
  T: TFloat80;
begin
  E := PWord(PByte(@X) + 8)^ and $7FFF;
  if (E = $7FFF) or ((E = 0) and (PQWord(@X)^ = 0)) then
  begin
    // 0, nan, infinity: as the math unit
    Mantissa := X;
    Exponent := 0;
    Exit;
  end;
  if E = 0 then
  begin
    // denormal: normalize first
    T := F80LdExp(X, 64);
    F80Frexp(T, Mantissa, Exponent);
    Dec(Exponent, 64);
    Exit;
  end;
  Mantissa := X;
  PWord(PByte(@Mantissa) + 8)^ := (PWord(PByte(@X) + 8)^ and $8000) or $3FFE;
  Exponent := E - $3FFE;
end;


function StrToFloat80(const S: string; const FS: TFormatSettings): TFloat80;
begin
  if not TryStrToFloat80(S, Result, FS) then
    raise EConvertError.CreateFmt('"%s" is an invalid float', [S]);
end;

{ number to text like FloatToStr of delphi 2006 (format ffGeneral, 18 digits) }
function F80ToText(const Value: TFloat80; DecimalSeparator: Char): string;
var
  D: string;
  X: Integer;
  Neg: Boolean;
  E: Word;
  M: QWord;
begin
  { special values are decided from the bits like delphi's FloatToDecimal:
    exponent 0 is zero (denormals too, they are far below a double), exponent $7FFF is NAN only with the
    top mantissa bit set, else INF. an unnormal is loaded as indefinite by the
    fpu and gives the digits "??<". done without the fpu so that no pending
    exception is left behind. }
  E := PWord(PByte(@Value) + 8)^;
  M := PQWord(@Value)^;
  Neg := E and $8000 <> 0;
  E := E and $7FFF;
  if E = 0 then
    if Neg and (M = 0) then
      Exit('-0')
    else
      Exit('0');
  if E = $7FFF then
    if (M and QWord($8000000000000000) <> 0) and (M <> QWord($8000000000000000)) then
      Exit('NAN')
    else if Neg then
      Exit('-INF')
    else
      Exit('INF');
  if M and QWord($8000000000000000) = 0 then
  begin
    D := '??<';
    X := SarLongint((LongInt(E) - $3FFF) * $4D10, 16) + 2;
  end
  else
  begin
    // 18 digits, as Str gives them; the value is 0.D * 10^X
    F80ToDecimal(Value, 18, D, X);
  end;
  Result := DecimalToText(D, X, 18, Neg, DecimalSeparator);
end;

end.
