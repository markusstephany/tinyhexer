(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the numbers of the statistics dialog (uStatChart.StatNumberText) and the
  exact count, sum, minimum and maximum (uStatValues) }
unit tcStats;

{$mode delphi}

interface

uses
  SysUtils, Math, fpcunit, testregistry, uStatChart, uStatValues, uStatFigures, uStatRun, THFloat80,
  THDataTypes;

type
  TTestStats = class(TTestCase)
  published
    procedure NumberText;
    procedure TickTexts;
    procedure WholeSum;
    procedure WholeLimits;
    procedure WholeRounded;
    procedure IntMinMax;
    procedure IntMean;
    procedure Float80Exact;
    procedure Float80Sum;
    procedure FloatShortest;
    procedure F80ToDoubleSafe;
    procedure F80Number;
    procedure AllTypes;
    procedure WideInts;
    procedure Bcd;
    procedure DecimalAndQuad;
    procedure Ranges;
    procedure FiguresOfBytes;
    procedure FiguresBetween;
    procedure FiguresNone;
    procedure FiguresTotals;
    procedure FiguresOrder;
    procedure FiguresAsBytes;
    procedure FiguresLater;
    procedure FiguresSaved;
    procedure ShortTexts;
    procedure Overview;
    procedure InBackground;
  end;

implementation

procedure TTestStats.NumberText;
var
  Thousandths: Int64;
begin
  // a percentage like the dialog computes it
  Thousandths := 402;
  AssertEquals('0.402', StatNumberText(Thousandths / 1000));
  AssertEquals('0.4', StatNumberText(0.4));
  AssertEquals('100', StatNumberText(100));
  AssertEquals('0', StatNumberText(0));
  AssertEquals('127.5', StatNumberText(127.5));
  AssertEquals('0.333333333333333', StatNumberText(1 / 3));
  AssertEquals('5.34893683543071E18', StatNumberText(5.34893683543070822E18));
end;

// the decimal separator of windows does not matter
procedure TTestStats.TickTexts;
var
  Old: Char;
begin
  Old := DefaultFormatSettings.DecimalSeparator;
  try
    DefaultFormatSettings.DecimalSeparator := ',';
    AssertEquals('1800000', TickText(1800000, 100000));
    AssertEquals('-250', TickText(-250, 10));
    AssertEquals('0.3', TickText(3 * 0.1, 0.1));
    AssertEquals('0', TickText(1E-17, 0.1));
    AssertEquals('2.2E307', TickText(2.2E307, 1E306));
    AssertEquals('-1.5E-7', TickText(-1.5E-7, 1E-8));
  finally
    DefaultFormatSettings.DecimalSeparator := Old;
  end;
end;

function Bits80(Mantissa: QWord; SignExp: Word): TFloat80;
begin
  PQWord(@Result)^ := Mantissa;
  PWord(PByte(@Result) + 8)^ := SignExp;
end;

function Point: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
end;

function Whole(V: Int64): TWholeNumber;
begin
  FindDataType('s64').GetWhole(V, Result);
end;

function TypeF(const Id: string): TFloatType;
begin
  Result := FindDataType(Id) as TFloatType;
end;

function IntNumbers(const V: array of Int64): TStatNumbers;
var
  i: Integer;
begin
  StatInit(Result, True);
  for i := 0 to High(V) do
    StatAddWhole(Result, Whole(V[i]));
end;

function SumOf(const V: array of Int64): string;
var
  N: TStatNumbers;
begin
  N := IntNumbers(V);
  Result := WholeText(N.WholeSum);
end;

function FloatNumbers(const V: array of TFloat80): TStatNumbers;
var
  i: Integer;
begin
  StatInit(Result, False);
  for i := 0 to High(V) do
    StatAddFloat(Result, V[i]);
end;

function F80(D: Double): TFloat80;
begin
  Result := D;
end;

function F80S(S: Single): TFloat80;
begin
  Result := S;
end;

procedure TTestStats.WholeSum;
const
  P62 = Int64(1) shl 62;
begin
  AssertEquals('2 x (2^62 + 1)', '9223372036854775810', SumOf([P62 + 1, P62 + 1]));
  AssertEquals('2 x low', '-18446744073709551616', SumOf([Low(Int64), Low(Int64)]));
  AssertEquals('4 x high', '36893488147419103228',
    SumOf([High(Int64), High(Int64), High(Int64), High(Int64)]));
  AssertEquals('low + high', '-1', SumOf([Low(Int64), High(Int64)]));
  AssertEquals('-1 + 1', '0', SumOf([-1, 1]));
  AssertEquals('5 - 7', '-2', SumOf([5, -7]));
  AssertEquals('nothing', '0', SumOf([]));
end;

procedure TTestStats.WholeLimits;
var
  S: TWholeNumber;
begin
  S[0] := 0;
  S[1] := 0;
  S[2] := QWord(1) shl 63;
  AssertEquals('-2^191', '-3138550867693340381917894711603833208051177722232017256448', WholeText(S));
  S[0] := High(QWord);
  S[1] := High(QWord);
  S[2] := High(QWord) shr 1;
  AssertEquals('2^191 - 1', '3138550867693340381917894711603833208051177722232017256447', WholeText(S));
  // the carry through all words
  S[2] := 0;
  WholeAdd(S, Whole(1));
  AssertEquals('2^128', '340282366920938463463374607431768211456', WholeText(S));
  WholeAdd(S, Whole(-1));
  AssertEquals('2^128 - 1', '340282366920938463463374607431768211455', WholeText(S));
  AssertEquals('compare', 1, WholeCompare(S, Whole(-1)));
  AssertEquals('compare negative', -1, WholeCompare(Whole(-2), Whole(-1)));
  AssertEquals('compare equal', 0, WholeCompare(S, S));
end;

procedure TTestStats.WholeRounded;
var
  S: TWholeNumber;
begin
  // -2^64 - 2^40: exact in a double
  S := Whole(-Int64(1) shl 40);
  S[1] := High(QWord) - 1;
  AssertEquals('text', '-18446745173221179392', WholeText(S));
  AssertEquals('double', -18446745173221179392.0, WholeToDouble(S), 0);
  AssertEquals('f80', '-1.8446745173221179392E19', StatFloatText(WholeToF80(S)));
  AssertEquals('small', -3.0, WholeToDouble(Whole(-3)), 0);
end;

procedure TTestStats.IntMinMax;
const
  P62 = Int64(1) shl 62;
var
  N: TStatNumbers;
  M: Double;
begin
  N := IntNumbers([P62 + 1, P62, Low(Int64), High(Int64)]);
  AssertEquals('min of the limits', '-9223372036854775808', StatMinText(N));
  AssertEquals('max of the limits', '9223372036854775807', StatMaxText(N));
  AssertEquals('sum of the limits', '9223372036854775808', StatSumText(N));
  N := IntNumbers([P62, P62 + 1]);
  AssertEquals('min near 2^62', '4611686018427387904', StatMinText(N));
  AssertEquals('max near 2^62', '4611686018427387905', StatMaxText(N));
  N := IntNumbers([$FFFFFFFF, $FFFFFFFF, $FFFFFFFF]);
  AssertEquals('3 x $FFFFFFFF', '12884901885', StatSumText(N));
  N := IntNumbers([]);
  AssertEquals('empty sum', '', StatSumText(N));
  AssertEquals('empty min', '', StatMinText(N));
  AssertEquals('empty max', '', StatMaxText(N));
  AssertFalse('empty mean', StatMean(N, M));
end;

procedure TTestStats.IntMean;
const
  P62 = Int64(1) shl 62;
var
  N: TStatNumbers;
  M: Double;
begin
  N := IntNumbers([P62 + 1, P62 + 1]);
  AssertTrue('mean near 2^62', StatMean(N, M));
  AssertEquals('mean 2^62', 4611686018427387904.0, M, 0);
  N := IntNumbers([High(Int64), High(Int64)]);
  AssertTrue('mean of 2 x high', StatMean(N, M));
  AssertEquals('mean 2^63', 9223372036854775808.0, M, 0);
end;

procedure TTestStats.Float80Exact;
var
  X, Y: TFloat80;
  S: string;
begin
  X := F80(1.0) + F80LdExp(F80(1.0), -60);
  S := StatFloatText(X);
  AssertTrue('1 + 2^-60 more than 17 digits: ' + S, Length(StringReplace(S, '.', '', [])) > 17);
  Y := StrToFloat80(S, Point);
  AssertTrue('1 + 2^-60 reads back', Y = X);
  AssertEquals('1 + 2^-60 as double', 1.0, F80ToDouble(X), 0);

  AssertEquals('2^64', '1.8446744073709551616E19', StatFloatText(F80LdExp(F80(1.0), 64)));
  AssertEquals('1E4000', '1E4000', StatFloatText(StrToFloat80('1E4000', Point)));

  // the smallest denormal: 3.6451995318824746025E-4951
  X := Bits80(1, 0);
  S := StatFloatText(X);
  AssertEquals('denormal', '4E-4951', S);
  Y := StrToFloat80(S, Point);
  AssertTrue('denormal reads back', Y = X);
end;

procedure TTestStats.Float80Sum;
var
  N: TStatNumbers;
  M: Double;
  Big: TFloat80;
begin
  N := FloatNumbers([F80LdExp(F80(1.0), 70), F80(1.0), -F80LdExp(F80(1.0), 70)]);
  AssertEquals('compensated', '1', StatSumText(N));
  Big := StrToFloat80('1E4000', Point);
  N := FloatNumbers([Big, Big]);
  AssertEquals('beyond double', '2E4000', StatSumText(N));
  AssertFalse('mean beyond double', StatMean(N, M));
  AssertEquals('max beyond double', '1E4000', StatMaxText(N));
  N := FloatNumbers([F80(2.0), F80Nan, F80(-3.0)]);
  AssertEquals('nan: no sum', '', StatSumText(N));
  AssertEquals('nan: min', '-3', StatMinText(N));
  AssertEquals('nan: max', '2', StatMaxText(N));
  AssertFalse('nan: no mean', StatMean(N, M));
  AssertEquals('nan: count', 3, N.Count);
  N := FloatNumbers([F80(2.0), F80Infinity]);
  AssertEquals('infinity: max', 'INF', StatMaxText(N));
  AssertEquals('infinity: min', '2', StatMinText(N));
  AssertEquals('infinity: no sum', '', StatSumText(N));
  N := FloatNumbers([F80Nan]);
  AssertEquals('only nan: no min', '', StatMinText(N));
  AssertFalse('only nan: no range', N.HasMinMax);
end;

procedure TTestStats.FloatShortest;
var
  S: Single;
begin
  S := 0.1;
  AssertEquals('single 0.1', '0.1', StatFloatText(F80S(S), TypeF('float32')));
  AssertEquals('double 0.1', '0.1', StatFloatText(F80(0.1), TypeF('float64')));
  AssertEquals('2^53 + 2', '9.007199254740994E15',
    StatFloatText(F80(9007199254740994.0), TypeF('float64')));
  AssertEquals('1E15', '1E15', StatFloatText(F80(1E15), TypeF('float64')));
  AssertEquals('0.0001', '0.0001', StatFloatText(F80(0.0001), TypeF('float64')));
  AssertEquals('1E-5', '1E-5', StatFloatText(F80(1E-5), TypeF('float64')));
  AssertEquals('-0', '0', StatFloatText(Bits80(0, $8000), TypeF('float64')));
  AssertEquals('negative', '-2.5', StatFloatText(F80(-2.5), TypeF('float64')));
  S := MaxSingle;
  AssertEquals('max single', '3.4028235E38', StatFloatText(F80S(S), TypeF('float32')));
  AssertEquals('max double', '1.7976931348623157E308',
    StatFloatText(F80(MaxDouble), TypeF('float64')));
  AssertEquals('nan', 'NAN', StatFloatText(F80Nan, TypeF('float64')));
  AssertEquals('-inf', '-INF', StatFloatText(-F80Infinity, TypeF('float64')));
end;

procedure TTestStats.F80ToDoubleSafe;
begin
  AssertTrue('1E4000', IsInfinite(StatF80ToDouble(StrToFloat80('1E4000', Point))));
  AssertTrue('1E4000 positive', StatF80ToDouble(StrToFloat80('1E4000', Point)) > 0);
  AssertTrue('-1E4000', StatF80ToDouble(StrToFloat80('-1E4000', Point)) = NegInfinity);
  AssertTrue('nan', IsNan(StatF80ToDouble(F80Nan)));
  // rounds up to 2^1024
  AssertTrue('rounds beyond double',
    StatF80ToDouble(Bits80(QWord($FFFFFFFFFFFFFFFF), 16383 + 1023)) = Infinity);
  // 2^-16445
  AssertEquals('below double', 0.0, StatF80ToDouble(Bits80(1, 0)), 0);
  AssertEquals('normal', 1.5, StatF80ToDouble(F80(1.5)), 0);
end;

procedure TTestStats.F80Number;
var
  X, Y: TFloat80;
  LS: LongWord;
  LD: QWord;
begin
  AssertTrue('unnormal', F80IsNan(StatF80Number(Bits80(QWord($4000000000000000), $3FFF))));
  AssertTrue('pseudo nan', F80IsNan(StatF80Number(Bits80(QWord($4000000000000001), $7FFF))));
  AssertTrue('pseudo infinity', F80IsNan(StatF80Number(Bits80(0, $7FFF))));
  X := StatF80Number(F80(1.5));
  Y := Bits80(QWord($C000000000000000), $3FFF);
  AssertTrue('normal', CompareMem(@X, @Y, 10));
  X := StatF80Number(Bits80(1, 0));
  AssertTrue('denormal stays', PQWord(@X)^ = 1);
  LS := $7F800001;
  AssertTrue('single snan', F80IsNan(TypeF('float32').ToFloat80(LS)));
  LD := QWord($7FF0000000000001);
  AssertTrue('double snan', F80IsNan(TypeF('float64').ToFloat80(LD)));
  LS := $7F800000;
  AssertTrue('single infinity', F80IsInfinite(TypeF('float32').ToFloat80(LS)));
end;

var
  // the bytes of the last NumbersOf, its Data points to them
  Buf: array of Byte;

// the numbers of Values (texts of the type), both byte orders give the same
function NumbersOf(const Id: string; const Values: array of string; BigEndian: Boolean;
  out Data: TStatData): TStatNumbers;
var
  T: TDataType;
  i: Integer;
  V: TWholeNumber;
begin
  T := FindDataType(Id);
  SetLength(Buf, Length(Values) * T.Size);
  for i := 0 to High(Values) do
  begin
    T.FromText(Values[i], dbDec, Buf[i * T.Size]);
    if BigEndian then
      T.ChangeOrder(Buf[i * T.Size]);
  end;
  Data.Init(@Buf[0], Length(Buf), T, BigEndian);
  StatInit(Result, T.Kind = nkWhole);
  for i := 0 to Data.Count - 1 do
    if T.Kind <> nkWhole then
      StatAddFloat(Result, Data.Float(i))
    else if Data.Whole(i, V) then
      StatAddWhole(Result, V)
    else
      StatAddInvalid(Result);
end;

procedure TTestStats.AllTypes;
var
  i, Found: Integer;
  BE: Boolean;
  T: TDataType;
  N: TStatNumbers;
  D: TStatData;
  M: Double;
begin
  Found := 0;
  for i := 0 to DataTypeCount - 1 do
  begin
    T := DataTypes(i);
    if T.Kind = nkNone then
      Continue;
    Inc(Found);
    for BE := False to True do
    begin
      N := NumbersOf(T.Id, ['5', '1', '6'], BE, D);
      AssertEquals(T.Id + ' sum', '12', StatSumText(N));
      AssertEquals(T.Id + ' min', '1', StatMinText(N));
      AssertEquals(T.Id + ' max', '6', StatMaxText(N));
      AssertTrue(T.Id + ' mean', StatMean(N, M) and (M = 4));
      AssertEquals(T.Id + ' number', 5.0, D.Number(0), 0);
    end;
  end;
  AssertTrue('types', Found >= 24);
end;

procedure TTestStats.WideInts;
const
  MAX_U = '340282366920938463463374607431768211455';
  MIN_S = '-170141183460469231731687303715884105728';
var
  N: TStatNumbers;
  D: TStatData;
begin
  N := NumbersOf('u128', [MAX_U, '0', MAX_U, MAX_U], False, D);
  AssertEquals('u128 sum', '1020847100762815390390123822295304634365', StatSumText(N));
  AssertEquals('u128 min', '0', StatMinText(N));
  AssertEquals('u128 max', MAX_U, StatMaxText(N));
  N := NumbersOf('s128', [MIN_S, '1', MIN_S], True, D);
  AssertEquals('s128 sum', '-340282366920938463463374607431768211455', StatSumText(N));
  AssertEquals('s128 min', MIN_S, StatMinText(N));
  AssertEquals('s128 max', '1', StatMaxText(N));
  N := NumbersOf('u64', ['18446744073709551615', '1'], False, D);
  AssertEquals('u64 sum', '18446744073709551616', StatSumText(N));
  AssertEquals('u64 max', '18446744073709551615', StatMaxText(N));
end;

procedure TTestStats.Bcd;
var
  N: TStatNumbers;
  D: TStatData;
  B: array[0..1] of Byte;
  V: TWholeNumber;
  M: Double;
begin
  N := NumbersOf('bcd80', ['-999999999999999999', '-1'], False, D);
  AssertEquals('sum', '-1000000000000000000', StatSumText(N));
  AssertEquals('max', '-1', StatMaxText(N));
  // not two digits
  B[0] := $1A;
  B[1] := $42;
  D.Init(@B[0], 2, FindDataType('bcd8'), False);
  AssertFalse('no value', D.Whole(0, V));
  AssertTrue('no number', IsNan(D.Number(0)));
  AssertEquals('number', 42.0, D.Number(1), 0);
  StatInit(N, True);
  StatAddInvalid(N);
  AssertTrue(D.Whole(1, V));
  StatAddWhole(N, V);
  AssertEquals('no sum', '', StatSumText(N));
  AssertEquals('min', '42', StatMinText(N));
  AssertFalse('no mean', StatMean(N, M));
end;

procedure TTestStats.DecimalAndQuad;
var
  N: TStatNumbers;
  D: TStatData;
  Q: array[0..1] of QWord;
  X: TFloat80;
begin
  N := NumbersOf('decimal', ['0.1', '-1.50', '79228162514264337593543950335'], False, D);
  AssertEquals('decimal min', '-1.5', StatMinText(N));
  AssertEquals('decimal max', 7.9228162514264338E28, D.Number(2), 0);
  AssertEquals('decimal 0.1', '0.1', StatFloatText(D.Float(0)));
  N := NumbersOf('oledecimal', ['0.1', '-1.50'], True, D);
  AssertEquals('ole min', '-1.5', StatMinText(N));
  AssertEquals('ole max', '0.1', StatMaxText(N));
  N := NumbersOf('float128', ['0.1', '-2.5', '1E4000'], False, D);
  AssertEquals('quad 0.1', '0.1', StatFloatText(D.Float(0)));
  AssertEquals('quad min', '-2.5', StatMinText(N));
  AssertEquals('quad max', '1E4000', StatMaxText(N));
  N := NumbersOf('float128', ['NAN', '-INF', '1'], False, D);
  AssertTrue('nan', F80IsNan(D.Float(0)));
  AssertEquals('-inf', '-INF', StatMinText(N));
  AssertEquals('no sum', '', StatSumText(N));
  D.Init(@Q[0], 16, FindDataType('float128'), False);
  // the largest number rounds to infinity, the one below 2 to 2
  Q[0] := High(QWord);
  Q[1] := QWord($7FFEFFFFFFFFFFFF);
  AssertTrue('to infinity', F80IsInfinite(D.Float(0)));
  Q[1] := QWord($3FFFFFFFFFFFFFFF);
  AssertEquals('to 2', '2', StatFloatText(D.Float(0)));
  // a tie: to even
  Q[0] := QWord(1) shl 48;
  Q[1] := QWord($3FFF000000000000);
  AssertEquals('tie', '1', StatFloatText(D.Float(0)));
  // the largest denormal gives the smallest normal number
  Q[0] := High(QWord);
  Q[1] := QWord($0000FFFFFFFFFFFF);
  X := D.Float(0);
  AssertEquals('exponent', 1, PWord(PByte(@X) + 8)^);
  AssertTrue('mantissa', PQWord(@X)^ = QWord(1) shl 63);
end;

procedure TTestStats.Ranges;

  procedure Check(const Id: string; ALo, AHi: Double);
  var
    Lo, Hi: Double;
  begin
    FindDataType(Id).GetRange(Lo, Hi);
    AssertEquals(Id + ' low', ALo, Lo, 0);
    AssertEquals(Id + ' high', AHi, Hi, 0);
  end;

begin
  Check('u8', 0, 255);
  Check('s8', -128, 127);
  Check('u32', 0, High(LongWord));
  Check('s32', Low(LongInt), High(LongInt));
  Check('u64', 0, 18446744073709551616.0);
  Check('float16', -65504, 65504);
  Check('float32', -MaxSingle, MaxSingle);
  Check('bcd16', 0, 9999);
  Check('bcd80', -1E18, 1E18);
end;

const
  ALL_FIGURES = [Low(TStatFigure)..High(TStatFigure)];

function Figures(const Id: string; const Values: array of string; BigEndian: Boolean = False;
  Wanted: TStatFigures = ALL_FIGURES): TStatCalc;
var
  D: TStatData;
begin
  NumbersOf(Id, Values, BigEndian, D);
  Result := TStatCalc.Create;
  Result.Calculate(D, Wanted);
end;

procedure TTestStats.FiguresOfBytes;
var
  C: TStatCalc;

  procedure Check(F: TStatFigure; const Text: string; const Levels: array of Double);
  var
    i: Integer;
  begin
    AssertTrue(Text, C[F].Known and C[F].Valid);
    AssertEquals(StatFiguresToText([F]), Text, C[F].Text);
    AssertEquals(Text + ' lines', Length(Levels), Length(C[F].Levels));
    for i := 0 to High(Levels) do
      AssertEquals(Text + ' line', Levels[i], C[F].Levels[i], 1E-12);
  end;

begin
  // mean 5, squares 32; sorted 2 4 4 4 5 5 7 9
  C := Figures('u8', ['2', '4', '4', '4', '5', '5', '7', '9']);
  try
    Check(sfMean, '5', [5]);
    Check(sfVariance, '4.57142857142857', []);
    Check(sfStdDev, '2.1380899352994', [5 - Sqrt(32 / 7), 5 + Sqrt(32 / 7)]);
    Check(sfMedian, '4.5', [4.5]);
    Check(sfQuartiles, '4 / 5.5', [4, 5.5]);
    Check(sfMode, '4 (3 times)', []);
    Check(sfRange, '7', []);
    Check(sfDistinct, '5', []);
    // 3 x 1/8, 1/4, 3/8
    Check(sfEntropy, '2.15563906222957', []);
    // 256 / 8 * (3 * 1 + 4 + 9) - 8
    Check(sfChiSquare, '504', []);
  finally
    C.Free;
  end;
  C := Figures('u16', ['1', '2', '4'], True);
  try
    Check(sfGeoMean, '2', [2]);
    Check(sfHarmonicMean, '1.71428571428571', [12 / 7]);
    Check(sfMedian, '2', [2]);
    AssertEquals('mode', STR_WHY_DIFFER, C[sfMode].Text);
    AssertFalse(C[sfMode].Valid);
  finally
    C.Free;
  end;
end;

// every type, both byte orders, also negative values
procedure TTestStats.FiguresOrder;
var
  i: Integer;
  BE: Boolean;
  T: TDataType;
  C: TStatCalc;
  Lo, Hi: Double;
begin
  for i := 0 to DataTypeCount - 1 do
  begin
    T := DataTypes(i);
    if T.Kind = nkNone then
      Continue;
    for BE := False to True do
    begin
      C := Figures(T.Id, ['6', '1', '3', '1', '5'], BE);
      try
        AssertEquals(T.Id + ' median', '3', C[sfMedian].Text);
        AssertEquals(T.Id + ' quartiles', '1 / 5', C[sfQuartiles].Text);
        AssertEquals(T.Id + ' mode', '1 (2 times)', C[sfMode].Text);
        AssertEquals(T.Id + ' distinct', '4', C[sfDistinct].Text);
        AssertEquals(T.Id + ' range', '5', C[sfRange].Text);
      finally
        C.Free;
      end;
      T.GetRange(Lo, Hi);
      if Lo >= 0 then
        Continue;
      C := Figures(T.Id, ['3', '-2', '-5', '0', '-5'], BE);
      try
        AssertEquals(T.Id + ' negative median', '-2', C[sfMedian].Text);
        AssertEquals(T.Id + ' negative quartiles', '-5 / 0', C[sfQuartiles].Text);
        AssertEquals(T.Id + ' negative mode', '-5 (2 times)', C[sfMode].Text);
        AssertEquals(T.Id + ' negative range', '8', C[sfRange].Text);
      finally
        C.Free;
      end;
    end;
  end;
end;

// what a double cannot hold stays exact when it is a value of the data
procedure TTestStats.FiguresBetween;
var
  C: TStatCalc;
begin
  C := Figures('u64', ['18446744073709551615', '18446744073709551614', '18446744073709551615']);
  try
    AssertEquals('18446744073709551615', C[sfMedian].Text);
    AssertEquals('18446744073709551615 (2 times)', C[sfMode].Text);
    AssertEquals('1', C[sfRange].Text);
    AssertEquals('2', C[sfDistinct].Text);
  finally
    C.Free;
  end;
  C := Figures('s128', ['-170141183460469231731687303715884105728',
    '170141183460469231731687303715884105727']);
  try
    AssertEquals('340282366920938463463374607431768211455', C[sfRange].Text);
  finally
    C.Free;
  end;
  C := Figures('float32', ['0.1', '0.1', '0.5']);
  try
    AssertEquals('0.1 (2 times)', C[sfMode].Text);
    AssertEquals('0.1', C[sfMedian].Text);
  finally
    C.Free;
  end;
end;

procedure TTestStats.FiguresNone;
var
  C: TStatCalc;
  F: TStatFigure;
  N: array[0..2] of Double = (1, 0, 2);
  D: TStatData;

  procedure Check(AFigure: TStatFigure; const Reason: string);
  begin
    AssertTrue(C[AFigure].Known);
    AssertFalse(Reason, C[AFigure].Valid);
    AssertEquals(Reason, C[AFigure].Text);
    AssertEquals(0, Length(C[AFigure].Levels));
  end;

begin
  C := Figures('u8', ['0', '3']);
  try
    Check(sfGeoMean, STR_WHY_POSITIVE);
    Check(sfHarmonicMean, STR_WHY_POSITIVE);
  finally
    C.Free;
  end;
  C := Figures('u8', ['3']);
  try
    Check(sfStdDev, STR_WHY_TWO);
    Check(sfVariance, STR_WHY_TWO);
    AssertEquals('one value', '0', C[sfEntropy].Text);
    AssertEquals('one value', '3', C[sfMode].Text);
  finally
    C.Free;
  end;
  C := Figures('u8', []);
  try
    for F := Low(F) to High(F) do
      Check(F, STR_WHY_EMPTY);
  finally
    C.Free;
  end;
  for F := Low(F) to High(F) do
    if not (F in [sfMinimum, sfMaximum, sfChiSquare]) then
    begin
      N[1] := NaN;
      D.Init(@N[0], SizeOf(N), FindDataType('float64'), False);
      C := TStatCalc.Create;
      try
        C.Calculate(D, ALL_FIGURES);
        Check(F, STR_WHY_FINITE);
      finally
        C.Free;
      end;
      C := Figures('float128', ['1', '-INF']);
      try
        Check(F, STR_WHY_FINITE);
      finally
        C.Free;
      end;
    end;
  C := Figures('float64', ['1E308', '-1E308', '1E308']);
  try
    Check(sfStdDev, STR_WHY_LIMIT);
    AssertEquals('1E308', C[sfMedian].Text);
  finally
    C.Free;
  end;
end;

// sum, minimum and maximum, also next to values that are no number
procedure TTestStats.FiguresTotals;
var
  C: TStatCalc;
  N: Double;
  D: TStatData;

  procedure Check(F: TStatFigure; const Text: string; const Levels: array of Double; Valid: Boolean = True);
  var
    i: Integer;
  begin
    AssertTrue(Text, C[F].Known);
    AssertTrue(Text, C[F].Valid = Valid);
    AssertEquals(Text, C[F].Text);
    AssertEquals(Text, Length(Levels), Length(C[F].Levels));
    for i := 0 to High(Levels) do
      AssertTrue(Text, Levels[i] = C[F].Levels[i]);
  end;

  procedure Take(const TypeId: string; const Values: array of string);
  begin
    C.Free;
    C := nil;
    C := Figures(TypeId, Values, False, [sfMean]);
  end;

begin
  C := nil;
  try
    Take('s16', ['-3', '10', '5']);
    Check(sfSum, '12', []);
    Check(sfMinimum, '-3', [-3]);
    Check(sfMaximum, '10', [10]);
    Take('float32', ['0.1', '2.5']);
    Check(sfMinimum, '0.1', [Double(Single(0.1))]);
    Check(sfMaximum, '2.5', [2.5]);
    Take('float128', ['1', '-INF', '4']);
    Check(sfSum, STR_WHY_FINITE, [], False);
    Check(sfMinimum, '-INF', []);
    Check(sfMaximum, '4', [4]);
    Take('float128', ['1', '1E4000']);
    Check(sfMaximum, '1E4000', []);
    N := NaN;
    D.Init(@N, SizeOf(N), FindDataType('float64'), False);
    C.Calculate(D, []);
    Check(sfSum, STR_WHY_FINITE, [], False);
    Check(sfMinimum, STR_WHY_FINITE, [], False);
    Check(sfMaximum, STR_WHY_FINITE, [], False);
    AssertTrue('off at first', DEFAULT_FIGURES * [sfSum, sfMinimum, sfMaximum] = []);
  finally
    C.Free;
  end;
end;

// all byte values once; the same bytes as words
procedure TTestStats.FiguresAsBytes;
var
  B: array[0..255] of Byte;
  i: Integer;
  D: TStatData;
  C: TStatCalc;
begin
  for i := 0 to 255 do
    B[i] := i;
  C := TStatCalc.Create;
  try
    D.Init(@B[0], 256, FindDataType('u8'), False);
    C.Calculate(D, ALL_FIGURES);
    AssertEquals('8', C[sfEntropy].Text);
    AssertEquals('0', C[sfChiSquare].Text);
    AssertEquals('127.5', C[sfMedian].Text);
    AssertEquals('63.75 / 191.25', C[sfQuartiles].Text);
    D.Init(@B[0], 256, FindDataType('u32'), False);
    C.Calculate(D, ALL_FIGURES);
    AssertEquals('64 different values', '6', C[sfEntropy].Text);
    AssertEquals('of the bytes', '0', C[sfChiSquare].Text);
  finally
    C.Free;
  end;
end;

// the ordered figures only when one is wanted
procedure TTestStats.FiguresLater;
var
  C: TStatCalc;
begin
  C := Figures('u32', ['7', '7', '9'], False, [sfMean]);
  try
    AssertTrue(C[sfMean].Valid);
    AssertFalse(C[sfMedian].Known);
    C.Complete([sfMean, sfRange]);
    AssertFalse(C[sfMedian].Known);
    C.Complete([sfMode]);
    AssertEquals('7', C[sfMedian].Text);
    C.Clear;
    AssertFalse(C[sfMean].Known);
    AssertEquals('', C[sfMean].Text);
  finally
    C.Free;
  end;
end;

procedure TTestStats.ShortTexts;

  procedure Check(const Full, Short: string; Decimals: Boolean = False);
  begin
    AssertEquals(Full, Short, ShortNumbers(Full, Decimals));
  end;

begin
  Check('255', '255');
  Check('340282366920938463463374607431768211455', '340282366920938463463374607431768211455');
  Check('255', '255.0000', True);
  Check('0', '0', True);
  Check('94.60071234', '94.6007');
  Check('94.60075', '94.6008');
  Check('9.99996', '10.0000');
  Check('0.01234567', '0.0123');
  Check('0.99999', '1.0000');
  Check('-0.5', '-0.5000');
  Check('0.001234567', '1.2346E-3');
  Check('1234567890.5', '1234567890.5000');
  Check('12345678901.5', '1.2346E10');
  Check('-2.07936492837465E80', '-2.0794E80');
  Check('9.999996E80', '1.0000E81');
  Check('1.5E-4932', '1.5000E-4932');
  Check('1E15', '1.0000E15');
  Check('2.5 / 1E300', '2.5000 / 1.0000E300');
  Check('2.55555 (12 times)', '2.5556 (12 times)', True);
  Check('NAN', 'NAN', True);
  Check('-INF', '-INF', True);
  Check('', '', True);
  Check('only for values above 0', 'only for values above 0');
end;

// the blocks of the graph against all values
procedure TTestStats.Overview;
var
  Values: array of Double;
  O: TStatOverview;
  Lo, Hi: Double;
  i: Integer;

  procedure Check(const Msg: string; First, Last: Int64; ALo, AHi: Double);
  begin
    O.GetRange(First, Last, Lo, Hi);
    AssertTrue(Msg + ' low', Lo = ALo);
    AssertTrue(Msg + ' high', Hi = AHi);
  end;

begin
  SetLength(Values, 100);
  O.Init(100);
  for i := 0 to 99 do
    O.Add(i, i - 50);
  Check('one below 0', 3, 3, -47, 0);
  Check('one above 0', 60, 60, 0, 10);
  Check('all', 0, 99, -50, 49);
  Check('behind the end', 90, 500, 0, 49);
  Check('nothing there', 100, 200, 0, 0);
  O.Init(0);
  Check('empty', 0, 10, 0, 0);
  O.Init(3);
  O.Add(1, NaN);
  O.Add(2, Infinity);
  Check('nan', 0, 1, 0, 0);
  Check('infinity', 0, 2, 0, Infinity);
  // more values than blocks: a single peak is not lost
  O.Init(1000000);
  for i := 0 to 999999 do
    O.Add(i, Ord(i = 777777) * 5 - Ord(i = 999999) * 7);
  Check('peak', 777000, 778000, 0, 5);
  Check('before it', 700000, 777000, 0, 0);
  Check('the last one', 990000, 999999, -7, 0);
end;

procedure TTestStats.InBackground;
var
  Bytes: array of Byte;
  D: TStatData;
  C: TStatCalc;
  R: TStatRun;
  Start: QWord;
  i: Integer;
begin
  SetLength(Bytes, 3000000);
  for i := 0 to High(Bytes) do
    Bytes[i] := (i * 7919) shr 5;
  C := TStatCalc.Create;
  try
    D.Init(@Bytes[0], Length(Bytes), FindDataType('u8'), False);
    R := TStatRun.Create(C, D, [sfMean], @Bytes[0], Length(Bytes));
    try
      R.WaitFor;
      AssertTrue(R.Error, R.Done);
      AssertEquals('values', Length(Bytes), C.Numbers.Count);
      AssertEquals('overview', Length(Bytes), R.Overview.Count);
      Start := 0;
      for i := 0 to 255 do
        Inc(Start, R.Bytes[i]);
      AssertEquals('bytes', Int64(Length(Bytes)), Int64(Start));
      AssertFalse('median', C[sfMedian].Known);
    finally
      R.Free;
    end;
    R := TStatRun.CreateMore(C, [sfMedian]);
    try
      R.WaitFor;
      AssertTrue('more', R.Done and C[sfMedian].Valid);
    finally
      R.Free;
    end;
    // long values are sorted; cancelled at once
    D.Init(@Bytes[0], Length(Bytes), FindDataType('float64'), False);
    R := TStatRun.Create(C, D, ORDERED_FIGURES, @Bytes[0], Length(Bytes));
    R.Terminate;
    R.WaitFor;
    AssertFalse('cancelled', R.Done);
    AssertEquals('no error', '', R.Error);
    R.Free;
  finally
    C.Free;
  end;
end;

procedure TTestStats.FiguresSaved;
var
  F: TStatFigure;
begin
  AssertEquals('mean,stddev,entropy', StatFiguresToText(DEFAULT_FIGURES));
  AssertTrue(TextToStatFigures(StatFiguresToText(ALL_FIGURES)) = ALL_FIGURES);
  for F := Low(F) to High(F) do
    AssertTrue(TextToStatFigures(StatFiguresToText([F])) = [F]);
  AssertTrue('nothing chosen', TextToStatFigures('') = []);
  AssertTrue('unknown name', TextToStatFigures('mode,other') = [sfMode]);
end;

initialization
  RegisterTest(TTestStats);

end.
