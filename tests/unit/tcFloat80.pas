(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ 80-bit floats: storage, arithmetic, functions, text; under 64 bit computed
  by the x87 unit in THFloat80 }
unit tcFloat80;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, THFloat80;

type
  TTestFloat80 = class(TTestCase)
  published
    procedure Storage;
    procedure Arithmetic;
    procedure Precision;
    procedure Functions;
    procedure Rounding;
    procedure Specials;
    procedure Decimal;
    procedure DecimalDenormal;
    procedure Text;
  end;

implementation

uses
  uExpression;

function Bytes(const X: TFloat80): string;
var
  i: Integer;
begin
  Result := '';
  for i := 9 downto 0 do
    Result := Result + IntToHex(PByte(PAnsiChar(@X) + i)^, 2);
end;

procedure TTestFloat80.Storage;
var
  x: TFloat80;
begin
  AssertEquals('size', 10, SizeOf(TFloat80));
  x := 1.0;
  AssertEquals('one', '3FFF8000000000000000', Bytes(x));
  x := -2.0;
  AssertEquals('minus two', 'C0008000000000000000', Bytes(x));
  x := F80Pi;
  AssertEquals('pi', '4000C90FDAA22168C235', Bytes(x));
end;

procedure TTestFloat80.Arithmetic;
var
  a, b: TFloat80;
begin
  a := 7.0;
  b := 2.0;
  AssertTrue('add', a + b = TFloat80(9.0));
  AssertTrue('sub', a - b = TFloat80(5.0));
  AssertTrue('mul', a * b = TFloat80(14.0));
  AssertTrue('div', a / b = TFloat80(3.5));
  AssertTrue('neg', -a = TFloat80(-7.0));
  AssertTrue('less', b < a);
  AssertTrue('not equal', a <> b);
  AssertTrue('int64', F80FromInt64(High(Int64)) > TFloat80(9.2e18));
end;

procedure TTestFloat80.Precision;
var
  a, b: TFloat80;
begin
  // 2^63 + 1 needs 64 mantissa bits: exact in 80 bit, lost in double
  a := F80FromInt64(High(Int64));
  b := a - F80FromInt64(High(Int64) - 1);
  AssertTrue('64-bit mantissa', b = TFloat80(1.0));
  AssertEquals('trunc', High(Int64), F80Trunc(a));
end;

procedure TTestFloat80.Functions;
var
  x: TFloat80;
begin
  x := F80Sqrt(TFloat80(2.0));
  AssertEquals('sqrt', 1.4142135623730951, F80ToDouble(x), 1e-15);
  AssertEquals('sin', 0.0, F80ToDouble(F80Sin(F80Pi)), 1e-18);
  AssertEquals('cos', -1.0, F80ToDouble(F80Cos(F80Pi)), 1e-18);
  AssertEquals('ln', 1.0, F80ToDouble(F80Ln(F80Exp(TFloat80(1.0)))), 1e-18);
  AssertEquals('log10', 3.0, F80ToDouble(F80Log10(TFloat80(1000.0))), 1e-18);
  AssertEquals('power', 1024.0, F80ToDouble(F80Power(TFloat80(2.0), TFloat80(10.0))), 0);
  AssertEquals('intpower', 0.125, F80ToDouble(F80IntPower(TFloat80(2.0), -3)), 0);
  AssertEquals('frac', 0.25, F80ToDouble(F80Frac(TFloat80(3.25))), 0);
end;

procedure TTestFloat80.Rounding;
begin
  AssertEquals('round half even 2.5', 2, F80Round(TFloat80(2.5)));
  AssertEquals('round half even 3.5', 4, F80Round(TFloat80(3.5)));
  AssertEquals('trunc negative', -1, F80Trunc(TFloat80(-1.5)));
  AssertEquals('floor', -2, F80Floor(TFloat80(-1.5)));
  AssertEquals('ceil', 2, F80Ceil(TFloat80(1.25)));
end;

procedure TTestFloat80.Specials;
var
  x: TFloat80;
begin
  AssertTrue('nan', F80IsNan(F80Nan));
  AssertTrue('infinity', F80IsInfinite(F80Infinity));
  AssertFalse('finite', F80IsInfinite(TFloat80(1.0)));
  // beyond double: 1e4000 exists only in 80 bit
  x := StrToFloat80('1e4000', DefaultFormatSettings);
  AssertFalse('1e4000 finite', F80IsInfinite(x));
  // to double it overflows, with the same exception as Extended on win32
  try
    F80ToDouble(x);
    Fail('1e4000 to double: no exception');
  except
    on E: EOverflow do ;
  end;
end;

procedure TTestFloat80.Decimal;
var
  d: string;
  e: Integer;
begin
  F80ToDecimal(F80Pi, 18, d, e);
  AssertEquals('pi digits', '314159265358979324', d);
  AssertEquals('pi exponent', 1, e);
  F80ToDecimal(TFloat80(0.001), 4, d, e);
  AssertEquals('small digits', '1000', d);
  AssertEquals('small exponent', -2, e);
end;

procedure TTestFloat80.DecimalDenormal;
var
  x, n: TFloat80;
  d, dn: string;
  e, en: Integer;
begin
  // the smallest denormal 2^-16445: mantissa 1, exponent 0
  PQWord(@x)^ := 1;
  PWord(PByte(@x) + 8)^ := 0;
  F80ToDecimal(x, 20, d, e);
  AssertEquals('denormal digits', '36451995318824746025', d);
  AssertEquals('denormal exponent', -4950, e);
  // a pseudo-denormal (exponent 0, integer bit set) is 2^-16382
  PQWord(@x)^ := QWord($8000000000000000);
  PWord(PByte(@x) + 8)^ := 0;
  PQWord(@n)^ := QWord($8000000000000000);
  PWord(PByte(@n) + 8)^ := 1;
  F80ToDecimal(x, 20, d, e);
  F80ToDecimal(n, 20, dn, en);
  AssertEquals('pseudo-denormal digits', dn, d);
  AssertEquals('pseudo-denormal exponent', en, e);
end;

procedure TTestFloat80.Text;
var
  x: TFloat80;
  fs: TFormatSettings;
begin
  fs := DefaultFormatSettings;
  fs.DecimalSeparator := '.';
  AssertTrue('valid', TryStrToFloat80(' -1.5E2 ', x, fs));
  AssertTrue('value', x = TFloat80(-150.0));
  AssertFalse('invalid', TryStrToFloat80('1.5x', x, fs));
  x := ExprStrToFloat('0.1');
  AssertTrue('expression round trip', ExprStrToFloat(ExprFloatToStr(x)) = x);
end;

initialization
  RegisterTest(TTestFloat80);
end.
