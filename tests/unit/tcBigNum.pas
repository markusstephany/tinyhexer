(*
  Tiny Hexer - unit tests: numbers of any size
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit tcBigNum;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, THBigNum;

type
  { the expected values are computed with the integers of python }
  TTestBigNum = class(TTestCase)
  published
    procedure Arithmetic;
    procedure Bits;
    procedure Digits;
    procedure QuotientBits;
    procedure Texts;
    procedure WrongTexts;
    procedure ToText;
  end;

implementation

// of hex digits, and back
function Big(const AHex: string): TBin;
var
  i: Integer;
begin
  Result := nil;
  for i := 1 to Length(AHex) do
    BinMulAdd(Result, 16, StrToInt('$' + AHex[i]));
end;

function Hex(const A: TBin): string;
var
  i: Integer;
begin
  Result := '';
  for i := High(A) downto 0 do
    Result := Result + LowerCase(IntToHex(A[i], 8));
  while (Result <> '') and (Result[1] = '0') do
    Delete(Result, 1, 1);
end;

procedure TTestBigNum.Arithmetic;
var
  A: TBin;
begin
  AssertEquals('there and back', '21a61dbe22e44158bae97ba94d0eda82f', Hex(Big('21a61dbe22e44158bae97ba94d0eda82f')));
  AssertEquals('zero is empty', 0, Length(Big('0000')));
  A := Big('21a61dbe22e44158bae97ba94d0eda82f');
  BinMulAdd(A, $FFFFFFFF, $FFFFFFFF);
  AssertEquals('multiplied', '21a61dbe013e239a98053a5092255ed9b2f1257d0', Hex(A));
  A := Big('21a61dbe22e44158bae97ba94d0eda82f');
  AssertEquals('rest', 115081343, BinDivMod(A, 1000000007));
  AssertEquals('divided', '908558d6e11dba63c34edeed0', Hex(A));
  A := Big('21a61dbe22e44158bae97ba94d0eda82f');
  BinSub(A, Big('301850c5a38fd547923a7369'));
  AssertEquals('difference', '21a61dbe1fe2bc4c60b07e54d3eb334c6', Hex(A));
  // the borrow runs through all words, the leading ones go away
  A := Big('1000000000000000000000000');
  BinSub(A, Big('1'));
  AssertEquals('borrow', 'ffffffffffffffffffffffff', Hex(A));
  AssertEquals('words', 3, Length(A));
  BinSub(A, Copy(A));
  AssertEquals('nothing left', 0, Length(A));
  AssertEquals('shifted by 0', '301850c5a38fd547923a7369', Hex(BinShl(Big('301850c5a38fd547923a7369'), 0)));
  AssertEquals('shifted by 32', '301850c5a38fd547923a736900000000', Hex(BinShl(Big('301850c5a38fd547923a7369'), 32)));
  AssertEquals('shifted by 77', '6030a18b471faa8f2474e6d20000000000000000000', Hex(BinShl(Big('301850c5a38fd547923a7369'), 77)));
  AssertEquals('less', -1, BinCompare(Big('301850c5a38fd547923a7369'), Big('21a61dbe22e44158bae97ba94d0eda82f')));
  AssertEquals('more', 1, BinCompare(Big('21a61dbe22e44158bae97ba94d0eda82f'), Big('21a61dbe22e44158bae97ba94d0eda82e')));
  AssertEquals('same', 0, BinCompare(Big('21a61dbe22e44158bae97ba94d0eda82f'), Big('21a61dbe22e44158bae97ba94d0eda82f')));
end;

procedure TTestBigNum.Bits;
var
  A: TBin;
begin
  A := Big('80000001' + '00000000');
  AssertEquals('bits', 64, BinBits(A));
  AssertEquals('bits of 0', 0, BinBits(nil));
  AssertEquals('bits of 1', 1, BinBits(Big('1')));
  AssertTrue('bit 32', BinBit(A, 32));
  AssertFalse('bit 33', BinBit(A, 33));
  AssertTrue('bit 63', BinBit(A, 63));
  AssertFalse('behind the end', BinBit(A, 64));
  AssertFalse('before the start', BinBit(A, -1));
  AssertFalse('none below 32', BinAnyBelow(A, 32));
  AssertTrue('one below 33', BinAnyBelow(A, 33));
  AssertTrue('behind the end, any', BinAnyBelow(A, 1000));
  AssertFalse('below 0', BinAnyBelow(A, 0));
end;

procedure TTestBigNum.Digits;

  procedure Test(const AHex: string; K, Count: Integer; const AWant: string; AExp: Integer);
  var
    S: string;
    E: Integer;
  begin
    ExactDecimal(Big(AHex), K, Count, S, E);
    AssertEquals(AHex + ' * 2^' + IntToStr(K), AWant + ' ' + IntToStr(AExp), S + ' ' + IntToStr(E));
  end;

begin
  Test('0', 5, 4, '0000', 0);
  Test('1', 0, 5, '10000', 1);
  Test('1', -1, 5, '50000', 0);
  Test('3', -2, 1, '8', 0);
  Test('5', -1, 1, '3', 1);
  Test('f423f', 0, 3, '100', 7);
  Test('13', -1, 2, '95', 1);
  Test('ffffffffffffffff', 0, 20, '18446744073709551615', 20);
  Test('1', -1074, 17, '49406564584124654', -323);
  Test('1fffffffffffff', 971, 17, '17976931348623157', 309);
  Test('1', 64, 19, '1844674407370955162', 20);
  Test('8000000000000001', -63, 25, '1000000000000000000108420', 1);
  Test('7', -20, 8, '66757202', -5);
  Test('269e0d37f2a74de4', 104, 21, '564393775437985029829', 50);
  Test('128b2', 248, 4, '3435', 80);
  Test('ed904759531985d', 219, 7, '9013816', 84);
  Test('1600a', 144, 14, '20097877587820', 49);
  Test('3d9c1', -208, 18, '613436161880504958', -57);
  Test('d3ac94af0f21ddb6', 279, 4, '1482', 104);
  Test('a170b', 296, 2, '84', 95);
  Test('f0cb1e29c658cda1495e60af5', -74, 2, '63', 8);
end;

procedure TTestBigNum.QuotientBits;

  procedure Test(const AHex: string; AExp10, AMin: Integer; const AWant: string; AShift: Integer;
    ASticky: Boolean);
  var
    Q: TBin;
    LShift: Integer;
    LSticky: Boolean;
    S: string;
  begin
    ExactBits(Big(AHex), AExp10, AMin, Q, LShift, LSticky);
    S := AHex + ' * 10^' + IntToStr(AExp10);
    AssertEquals(S, AWant, Hex(Q));
    AssertEquals(S + ', shift', AShift, LShift);
    AssertEquals(S + ', rest', ASticky, LSticky);
    if AExp10 < 0 then
      AssertTrue(S + ', enough bits', BinBits(Q) >= AMin);
  end;

begin
  Test('1', -1, 64, '33333333333333333', -69, True);
  Test('1', -3, 24, '20c49ba', -35, True);
  Test('7b', -2, 53, '9d70a3d70a3d70', -55, True);
  Test('5', 3, 53, '1388', 0, False);
  Test('de0b6b3a7640001', -19, 24, '6666666', -30, True);
  Test('3', -300, 64, '404a5f48eada0a8be', -1061, True);
  Test('400000000000000001', -20, 24, '2f39421', -22, True);
  Test('1', -40, 64, '22d84c4eeeaf38b18', -198, True);
  Test('271', -4, 53, '80000000000000', -59, False);
  Test('ab54a98ceb1f0ad2', 0, 64, 'ab54a98ceb1f0ad2', 0, False);
end;

procedure TTestBigNum.Texts;

  procedure Test(const S: string; ASep: Char; AMax: Integer; const AWant: string);
  var
    N: TBin;
    LNeg, LMore: Boolean;
    LDigits, LExp: Integer;
  begin
    AssertTrue(S, TextToDecimal(S, ASep, AMax, LNeg, N, LDigits, LExp, LMore));
    AssertEquals(S, AWant, Format('%s%s E%d %d %s', [BoolToStr(LNeg, '-', ''), Hex(N), LExp, LDigits,
      BoolToStr(LMore, 'more', '')]));
  end;

begin
  Test('0', '.', 20, ' E0 0 ');
  Test('-12.50', '.', 20, '-4e2 E-2 4 ');
  Test('  +7  ', '.', 20, '7 E0 1 ');
  Test('1,25', ',', 20, '7d E-2 3 ');
  Test('000123', '.', 20, '7b E0 3 ');
  Test('0.00012', '.', 20, 'c E-5 2 ');
  Test('.5', '.', 20, '5 E-1 1 ');
  Test('5.', '.', 20, '5 E0 1 ');
  Test('1e3', '.', 20, '1 E3 1 ');
  Test('1.5E-3', '.', 20, 'f E-4 2 ');
  Test('123456', '.', 3, '7b E3 3 more');
  Test('100000', '.', 3, '64 E3 3 ');
  Test('1.2345', '.', 3, '7b E-2 3 more');
  Test('1.2000', '.', 3, '78 E-2 3 ');
  Test('12345678901234567890123456789012345678901234567890', '.', 60, '8727f6369aaf83ca15026747af8c7f196ce3f0ad2 E0 50 ');
end;

procedure TTestBigNum.WrongTexts;
const
  WRONG: array[0..10] of string = ('', '   ', '-', '.', '1.2.3', '1,5', '1e', '1e+', 'e5', '1 2', '0x10');
var
  N: TBin;
  LNeg, LMore: Boolean;
  LDigits, LExp, i: Integer;
begin
  for i := 0 to High(WRONG) do
    AssertFalse('"' + WRONG[i] + '"', TextToDecimal(WRONG[i], '.', 20, LNeg, N, LDigits, LExp, LMore));
end;

procedure TTestBigNum.ToText;
begin
  AssertEquals('1.25', DecimalToText('12500', 1, 15, False, '.'));
  AssertEquals('-1,25', DecimalToText('125', 1, 15, True, ','));
  AssertEquals('12500', DecimalToText('125', 5, 15, False, '.'));
  AssertEquals('0.125', DecimalToText('125', 0, 15, False, '.'));
  AssertEquals('0.000125', DecimalToText('125', -3, 15, False, '.'));
  AssertEquals('1.25E-5', DecimalToText('125', -4, 15, False, '.'));
  AssertEquals('100000', DecimalToText('1000000', 6, 6, False, '.'));
  AssertEquals('1E6', DecimalToText('1', 7, 6, False, '.'));
end;

initialization
  RegisterTest(TTestBigNum);
end.
