(*
  Tiny Hexer - the figures of the statistics dialog
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the figures the user can choose, on top of the exact numbers of uStatValues.
  those that need the values in order (median, quartiles, most frequent value,
  different values, entropy) are only worked out when one of them is wanted:
  values of one or two bytes are counted, longer ones sorted by a key of 8 or
  16 bytes that has the order of the values.
*)

unit uStatFigures;

{$mode delphi}

interface

uses
  SysUtils, Math, THFloat80, THDataTypes, uStatValues;

type
  // in the order of the list
  TStatFigure = (sfMean, sfSum, sfStdDev, sfEntropy, sfMedian, sfQuartiles, sfGeoMean,
    sfHarmonicMean, sfMode, sfVariance, sfRange, sfMinimum, sfMaximum, sfDistinct, sfChiSquare);
  TStatFigures = set of TStatFigure;

  TStatResult = record
    Known: Boolean;          // worked out
    Valid: Boolean;
    Text: string;            // the value, or why there is none
    Levels: array of Double; // the lines of the chart
  end;

  // False: cancelled
  TStatProgress = function(Percent: Byte): Boolean of object;

  TStatCalc = class
  private
    FData: TStatData;
    FNumbers: TStatNumbers;
    FResults: array[TStatFigure] of TStatResult;
    FFinite: Boolean;        // all values are finite numbers
    FProgress: TStatProgress;
    function GetResult(F: TStatFigure): TStatResult;
    procedure Report(Done, Total: Int64; First, Last: Integer);
    procedure SetValue(F: TStatFigure; const Text: string; const Levels: array of Double);
    procedure SetNumber(F: TStatFigure; Value: Double; Level: Boolean = False);
    procedure SetReason(Figures: TStatFigures; const Reason: string);
    procedure CalcNumbers(out LnSum, InvSum: Double; out Positive: Boolean);
    procedure CalcDeviation;
    procedure CalcRange;
    procedure CalcTotals;
    procedure CalcChiSquare;
    procedure CalcOrdered;
  public
    // all figures but the ordered ones; Abort raises EAbort and leaves nothing
    procedure Calculate(const Data: TStatData; Wanted: TStatFigures; Progress: TStatProgress = nil);
    // the ordered ones, if one is wanted and they are not known yet
    procedure Complete(Wanted: TStatFigures; Progress: TStatProgress = nil);
    procedure Clear;
    property Numbers: TStatNumbers read FNumbers;
    property Results[F: TStatFigure]: TStatResult read GetResult; default;
  end;

const
  ORDERED_FIGURES = [sfEntropy, sfMedian, sfQuartiles, sfMode, sfDistinct];
  DEFAULT_FIGURES = [sfMean, sfStdDev, sfEntropy];

function StatFigureName(F: TStatFigure; DataType: TDataType): string;
// for the settings: the names of the figures with commas
function StatFiguresToText(Figures: TStatFigures): string;
function TextToStatFigures(const S: string): TStatFigures;

{ a number of the results as it is shown: decimals with four digits behind the
  point, very large and small ones as d.dddd E n; whole numbers stay as they are,
  with Decimals only what is no number does. other words of S stay }
function ShortNumbers(const S: string; Decimals: Boolean): string;

// a calculation in Double without exceptions: what cannot be shown is nan or infinite
function BeginQuietFpu: TFPUExceptionMask;
procedure EndQuietFpu(OldMask: TFPUExceptionMask);

resourcestring
  STR_FIG_MEAN = 'Arithmetic mean';
  STR_FIG_SUM = 'Sum';
  STR_FIG_STDDEV = 'Standard deviation';
  STR_FIG_ENTROPY_BYTE = 'Entropy (bits per byte)';
  STR_FIG_ENTROPY = 'Entropy (bits per value)';
  STR_FIG_MEDIAN = 'Median';
  STR_FIG_QUARTILES = 'Quartiles';
  STR_FIG_GEOMEAN = 'Geometric mean';
  STR_FIG_HARMMEAN = 'Harmonic mean';
  STR_FIG_MODE = 'Most frequent value';
  STR_FIG_VARIANCE = 'Variance';
  STR_FIG_RANGE = 'Range';
  STR_FIG_MIN = 'Minimum';
  STR_FIG_MAX = 'Maximum';
  STR_FIG_DISTINCT = 'Different values';
  STR_FIG_CHI = 'Chi-square (bytes)';
  STR_FIG_TIMES = '%s (%d times)';
  STR_WHY_EMPTY = 'no values';
  STR_WHY_POSITIVE = 'only for values above 0';
  STR_WHY_TWO = 'only for two or more values';
  STR_WHY_FINITE = 'a value is no finite number';
  STR_WHY_LIMIT = 'out of range';
  STR_WHY_DIFFER = 'all values are different';
  STR_WHY_MEMORY = 'not enough memory';

implementation

uses
  uStatChart;

const
  FIGURE_IDS: array[TStatFigure] of string = ('mean', 'sum', 'stddev', 'entropy', 'median',
    'quartiles', 'geomean', 'harmmean', 'mode', 'variance', 'range', 'minimum', 'maximum', 'distinct',
    'chisquare');
  SIGN_BIT = QWord(1) shl 63;

function BeginQuietFpu: TFPUExceptionMask;
begin
  Result := SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow,
    exUnderflow, exPrecision]);
end;

procedure EndQuietFpu(OldMask: TFPUExceptionMask);
begin
  ClearExceptions(False);
  SetExceptionMask(OldMask);
end;

function StatFigureName(F: TStatFigure; DataType: TDataType): string;
begin
  case F of
    sfMean: Result := STR_FIG_MEAN;
    sfSum: Result := STR_FIG_SUM;
    sfStdDev: Result := STR_FIG_STDDEV;
    sfEntropy:
      if DataType.Size = 1 then
        Result := STR_FIG_ENTROPY_BYTE
      else
        Result := STR_FIG_ENTROPY;
    sfMedian: Result := STR_FIG_MEDIAN;
    sfQuartiles: Result := STR_FIG_QUARTILES;
    sfGeoMean: Result := STR_FIG_GEOMEAN;
    sfHarmonicMean: Result := STR_FIG_HARMMEAN;
    sfMode: Result := STR_FIG_MODE;
    sfVariance: Result := STR_FIG_VARIANCE;
    sfRange: Result := STR_FIG_RANGE;
    sfMinimum: Result := STR_FIG_MIN;
    sfMaximum: Result := STR_FIG_MAX;
    sfDistinct: Result := STR_FIG_DISTINCT;
  else
    Result := STR_FIG_CHI;
  end;
end;

function StatFiguresToText(Figures: TStatFigures): string;
var
  F: TStatFigure;
begin
  Result := '';
  for F in Figures do
  begin
    if Result <> '' then
      Result := Result + ',';
    Result := Result + FIGURE_IDS[F];
  end;
end;

function TextToStatFigures(const S: string): TStatFigures;
var
  F: TStatFigure;
begin
  Result := [];
  for F := Low(F) to High(F) do
    if Pos(',' + FIGURE_IDS[F] + ',', ',' + S + ',') > 0 then
      Include(Result, F);
end;

// one number, any other text as it is
function ShortNumber(const S: string; Decimals: Boolean): string;
const
  PLACES = 4;
var
  Digits: string;
  i, Point, Exp10, Keep: Integer;
  Neg, IsWhole: Boolean;

  // Digits to Keep places, half up
  procedure RoundDigits;
  var
    i: Integer;
    Up: Boolean;
  begin
    Digits := Digits + StringOfChar('0', Keep + 1 - Length(Digits));
    Up := Digits[Keep + 1] >= '5';
    SetLength(Digits, Keep);
    i := Keep;
    while Up and (i > 0) do
    begin
      Up := Digits[i] = '9';
      if Up then
        Digits[i] := '0'
      else
        Inc(Digits[i]);
      Dec(i);
    end;
    if Up then
    begin
      Digits := '1' + Digits;
      Inc(Exp10);
    end;
  end;

begin
  Result := S;
  Neg := Copy(S, 1, 1) = '-';
  i := 1 + Ord(Neg);
  Digits := '';
  Point := -1;
  while (i <= Length(S)) and (S[i] in ['0'..'9', '.']) do
  begin
    if S[i] <> '.' then
      Digits := Digits + S[i]
    else if Point >= 0 then
      Exit
    else
      Point := Length(Digits);
    Inc(i);
  end;
  if Digits = '' then
    Exit;
  IsWhole := (Point < 0) and (i > Length(S));
  if IsWhole and not Decimals then
    Exit;
  Exp10 := 0;
  if (i <= Length(S)) and ((S[i] <> 'E') or not TryStrToInt(Copy(S, i + 1, MaxInt), Exp10)) then
    Exit;
  if Point < 0 then
    Point := Length(Digits);
  Inc(Exp10, Point);
  // the value is 0.Digits * 10^Exp10
  while (Digits <> '') and (Digits[1] = '0') do
  begin
    Delete(Digits, 1, 1);
    Dec(Exp10);
  end;
  if Digits = '' then
    Exit('0');
  if (Exp10 >= -1) and (Exp10 <= 10) then
  begin
    Keep := Exp10 + PLACES;
    RoundDigits;
    if Exp10 <= 0 then
    begin
      Digits := StringOfChar('0', 1 - Exp10) + Digits;
      Exp10 := 1;
    end;
    Result := Copy(Digits, 1, Exp10) + '.' + Copy(Digits, Exp10 + 1, PLACES);
  end
  else
  begin
    Keep := PLACES + 1;
    RoundDigits;
    Result := Digits[1] + '.' + Copy(Digits, 2, PLACES) + 'E' + IntToStr(Exp10 - 1);
  end;
  if Neg then
    Result := '-' + Result;
end;

function ShortNumbers(const S: string; Decimals: Boolean): string;
var
  Word: string;
begin
  Result := '';
  for Word in S.Split([' ']) do
  begin
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + ShortNumber(Word, Decimals);
  end;
end;

{ ---------------------------------------------------------------------------
  keys: numbers without a sign in the order of the values }

type
  TKey = record
    Lo, Hi: QWord;           // Hi: 0 for keys of 8 bytes
  end;
  PKey = ^TKey;

  TKeyMaker = record
    IsWhole, Signed: Boolean;
    Size: Integer;           // 8 or 16
    FloatType: TFloatType;   // nil: rounded to 80 bits
    procedure Init(T: TDataType);
    function Make(const D: TStatData; Index: Int64): TKey;
    function Float(const K: TKey): TFloat80;
    function Whole(const K: TKey): TWholeNumber;
    function Text(const K: TKey): string;
    function Number(const K: TKey): Double;
  end;

procedure TKeyMaker.Init(T: TDataType);
var
  Lo, Hi: Double;
begin
  IsWhole := T.Kind = nkWhole;
  T.GetRange(Lo, Hi);
  Signed := Lo < 0;
  FloatType := nil;
  if T is TFloatType then
    FloatType := TFloatType(T);
  // a double holds these floats
  if (IsWhole and (T.Size <= 8)) or (not IsWhole and ((T.Size <= 4) or (T.Id = 'float64'))) then
    Size := 8
  else
    Size := 16;
end;

function TKeyMaker.Make(const D: TStatData; Index: Int64): TKey;
var
  W: TWholeNumber;
  F: TFloat80;
  N: Double;
  E: Word;
begin
  Result.Hi := 0;
  if IsWhole then
  begin
    D.Whole(Index, W);
    Result.Lo := W[0];
    if Size = 16 then
      Result.Hi := W[1];
    if Signed then
      if Size = 16 then
        Result.Hi := Result.Hi xor SIGN_BIT
      else
        Result.Lo := Result.Lo xor SIGN_BIT;
  end
  else if Size = 8 then
  begin
    N := D.Number(Index);
    Result.Lo := PQWord(@N)^;
    if Result.Lo = SIGN_BIT then   // -0
      Result.Lo := 0;
    if Result.Lo and SIGN_BIT <> 0 then
      Result.Lo := not Result.Lo
    else
      Result.Lo := Result.Lo xor SIGN_BIT;
  end
  else
  begin
    F := D.Float(Index);
    Result.Lo := PQWord(@F)^;
    E := PWord(PByte(@F) + 8)^;
    if (Result.Lo = 0) and (E = $8000) then
      E := 0;
    if E and $8000 <> 0 then
    begin
      Result.Lo := not Result.Lo;
      E := not E;
    end
    else
      E := E xor $8000;
    Result.Hi := E;
  end;
end;

function TKeyMaker.Whole(const K: TKey): TWholeNumber;
begin
  Result[0] := K.Lo;
  Result[1] := K.Hi;
  Result[2] := 0;
  if not Signed then
    Exit;
  if Size = 16 then
    Result[1] := K.Hi xor SIGN_BIT
  else
  begin
    Result[0] := K.Lo xor SIGN_BIT;
    Result[1] := QWord(SarInt64(Int64(Result[0]), 63));
  end;
  Result[2] := QWord(SarInt64(Int64(Result[1]), 63));
end;

function TKeyMaker.Float(const K: TKey): TFloat80;
var
  Q: QWord;
  N: Double;
  E: Word;
begin
  if Size = 8 then
  begin
    if K.Lo and SIGN_BIT = 0 then
      Q := not K.Lo
    else
      Q := K.Lo xor SIGN_BIT;
    PQWord(@N)^ := Q;
    Exit(N);
  end;
  Q := K.Lo;
  E := Word(K.Hi);
  if E and $8000 = 0 then
  begin
    Q := not Q;
    E := not E;
  end
  else
    E := E xor $8000;
  FillChar(Result, SizeOf(Result), 0);
  PQWord(@Result)^ := Q;
  PWord(PByte(@Result) + 8)^ := E;
end;

function TKeyMaker.Text(const K: TKey): string;
begin
  if IsWhole then
    Result := WholeText(Whole(K))
  else
    Result := StatFloatText(Float(K), FloatType);
end;

function TKeyMaker.Number(const K: TKey): Double;
begin
  if IsWhole then
    Result := WholeToDouble(Whole(K))
  else
    Result := StatF80ToDouble(Float(K));
end;

type
  TPassEvent = procedure(Done, Total: Int64; First, Last: Integer) of object;

{ sorts Count elements of Words (1 or 2) qwords by their first KeyBytes bytes,
  the lowest first; Temp has the same size. the result is in Buf }
procedure RadixSort(var Buf, Temp: PQWord; Count: Int64; Words, KeyBytes: Integer; OnPass: TPassEvent);
var
  Counts: array of array[Byte] of Int64;
  P, Q, T: PQWord;
  B: PByte;
  i, Sum, C: Int64;
  Pass, V: Integer;
begin
  SetLength(Counts, KeyBytes);
  B := PByte(Buf);
  i := 0;
  while i < Count do
  begin
    for Pass := 0 to KeyBytes - 1 do
      Inc(Counts[Pass][B[Pass]]);
    Inc(B, Words * 8);
    Inc(i);
  end;
  for Pass := 0 to KeyBytes - 1 do
  begin
    // the same byte everywhere
    if (Count = 0) or (Counts[Pass][PByte(Buf)[Pass]] = Count) then
      Continue;
    Sum := 0;
    for V := 0 to 255 do
    begin
      C := Counts[Pass][V];
      Counts[Pass][V] := Sum;
      Inc(Sum, C);
    end;
    P := Buf;
    i := 0;
    while i < Count do
    begin
      if (i and $FFFF = 0) and Assigned(OnPass) then
        OnPass(Pass * Count + i, KeyBytes * Count, 70, 90);
      V := PByte(P)[Pass];
      Q := Temp + Counts[Pass][V] * Words;
      Inc(Counts[Pass][V]);
      Q^ := P^;
      if Words = 2 then
        Q[1] := P[1];
      Inc(P, Words);
      Inc(i);
    end;
    T := Buf;
    Buf := Temp;
    Temp := T;
  end;
end;

{ ---------------------------------------------------------------------------
  TStatCalc }

function TStatCalc.GetResult(F: TStatFigure): TStatResult;
begin
  Result := FResults[F];
end;

procedure TStatCalc.Clear;
var
  F: TStatFigure;
begin
  FNumbers := Default(TStatNumbers);
  for F := Low(F) to High(F) do
    FResults[F] := Default(TStatResult);
end;

procedure TStatCalc.Report(Done, Total: Int64; First, Last: Integer);
begin
  if Assigned(FProgress) and (Total > 0) and
    not FProgress(First + Trunc(Done / Total * (Last - First))) then
    Abort;
end;

procedure TStatCalc.SetValue(F: TStatFigure; const Text: string; const Levels: array of Double);
var
  i: Integer;
begin
  FResults[F].Known := True;
  FResults[F].Valid := True;
  FResults[F].Text := Text;
  SetLength(FResults[F].Levels, Length(Levels));
  for i := 0 to High(Levels) do
    FResults[F].Levels[i] := Levels[i];
end;

procedure TStatCalc.SetNumber(F: TStatFigure; Value: Double; Level: Boolean);
begin
  if IsNan(Value) or IsInfinite(Value) then
    SetReason([F], STR_WHY_LIMIT)
  else if Level then
    SetValue(F, StatNumberText(Value), [Value])
  else
    SetValue(F, StatNumberText(Value), []);
end;

procedure TStatCalc.SetReason(Figures: TStatFigures; const Reason: string);
var
  F: TStatFigure;
begin
  for F in Figures do
  begin
    FResults[F] := Default(TStatResult);
    FResults[F].Known := True;
    FResults[F].Text := Reason;
  end;
end;

procedure TStatCalc.Calculate(const Data: TStatData; Wanted: TStatFigures; Progress: TStatProgress);
var
  OldMask: TFPUExceptionMask;
  LnSum, InvSum, Mean: Double;
  Positive: Boolean;
begin
  Clear;
  FData := Data;
  FProgress := Progress;
  OldMask := BeginQuietFpu;
  try
    try
      CalcNumbers(LnSum, InvSum, Positive);
      if FNumbers.Count = 0 then
      begin
        SetReason([Low(TStatFigure)..High(TStatFigure)], STR_WHY_EMPTY);
        Exit;
      end;
      CalcChiSquare;
      if not FFinite then
        SetReason([Low(TStatFigure)..High(TStatFigure)] - [sfChiSquare], STR_WHY_FINITE)
      else
      begin
        if not Positive then
          SetReason([sfGeoMean, sfHarmonicMean], STR_WHY_POSITIVE)
        else
        begin
          SetNumber(sfGeoMean, Exp(LnSum / FNumbers.Count), True);
          SetNumber(sfHarmonicMean, FNumbers.Count / InvSum, True);
        end;
        if StatMean(FNumbers, Mean) then
          SetNumber(sfMean, Mean, True)
        else
          SetReason([sfMean], STR_WHY_LIMIT);
        CalcDeviation;
        CalcRange;
      end;
      CalcTotals;
    except
      Clear;
      raise;
    end;
  finally
    EndQuietFpu(OldMask);
  end;
  Complete(Wanted, Progress);
end;

// count, sum, minimum and maximum exactly, the rest in double
procedure TStatCalc.CalcNumbers(out LnSum, InvSum: Double; out Positive: Boolean);
var
  i: Int64;
  V: TWholeNumber;
  R: Double;
  IsWhole: Boolean;
begin
  IsWhole := FData.DataType.Kind = nkWhole;
  StatInit(FNumbers, IsWhole);
  LnSum := 0;
  InvSum := 0;
  Positive := True;
  FFinite := True;
  i := 0;
  while i < FData.Count do
  begin
    if i and $FFF = 0 then
      Report(i, FData.Count, 0, 35);
    if not IsWhole then
      StatAddFloat(FNumbers, FData.Float(i))
    else if FData.Whole(i, V) then
      StatAddWhole(FNumbers, V)
    else
    begin
      StatAddInvalid(FNumbers);
      FFinite := False;
    end;
    R := FData.Number(i);
    // a float of 80 bits may be finite and beyond a double
    if not IsWhole and FFinite and (IsNan(R) or IsInfinite(R)) then
      FFinite := not (F80IsNan(FData.Float(i)) or F80IsInfinite(FData.Float(i)));
    if Positive then
      if IsNan(R) or (R <= 0) then
        Positive := False
      else
      begin
        LnSum := LnSum + Ln(R);
        InvSum := InvSum + 1 / R;
      end;
    Inc(i);
  end;
end;

procedure TStatCalc.CalcDeviation;
var
  i: Int64;
  Mean, Sum, SD: Double;
begin
  if FNumbers.Count < 2 then
  begin
    SetReason([sfStdDev, sfVariance], STR_WHY_TWO);
    Exit;
  end;
  if not FResults[sfMean].Valid then
  begin
    SetReason([sfStdDev, sfVariance], STR_WHY_LIMIT);
    Exit;
  end;
  Mean := FResults[sfMean].Levels[0];
  Sum := 0;
  i := 0;
  while i < FData.Count do
  begin
    if i and $FFF = 0 then
      Report(i, FData.Count, 35, 60);
    Sum := Sum + Sqr(Mean - FData.Number(i));
    Inc(i);
  end;
  SetNumber(sfVariance, Sum / (FNumbers.Count - 1));
  SD := Sqrt(Sum / (FNumbers.Count - 1));
  SetNumber(sfStdDev, SD);
  if FResults[sfStdDev].Valid then
    SetValue(sfStdDev, FResults[sfStdDev].Text, [Mean - SD, Mean + SD]);
end;

procedure TStatCalc.CalcRange;
var
  W, Low: TWholeNumber;
  F: TFloat80;
  i: Integer;
begin
  if FNumbers.IsWhole then
  begin
    // max + not min + 1
    W[0] := 1;
    W[1] := 0;
    W[2] := 0;
    WholeAdd(W, FNumbers.WholeMax);
    for i := 0 to 2 do
      Low[i] := not FNumbers.WholeMin[i];
    WholeAdd(W, Low);
    SetValue(sfRange, WholeText(W), []);
    Exit;
  end;
  try
    F := FNumbers.FltMax - FNumbers.FltMin;
  except
    on EMathError do
      F := F80Infinity;
  end;
  if F80IsInfinite(F) then
    SetReason([sfRange], STR_WHY_LIMIT)
  else if F80IsInfinite(StatF80ToDouble(F)) then
    SetValue(sfRange, StatFloatText(F), [])
  else
    SetNumber(sfRange, StatF80ToDouble(F));
end;

// the sum, and the smallest and largest value: also next to values that are no finite number
procedure TStatCalc.CalcTotals;
var
  FloatType: TFloatType;

  procedure SetLimit(F: TStatFigure; const Text: string; Level: Double);
  begin
    if IsInfinite(Level) then
      SetValue(F, Text, [])
    else
      SetValue(F, Text, [Level]);
  end;

begin
  if FNumbers.SumValid then
    SetValue(sfSum, StatSumText(FNumbers), [])
  else if FFinite then
    SetReason([sfSum], STR_WHY_LIMIT)
  else
    SetReason([sfSum], STR_WHY_FINITE);
  if not FNumbers.HasMinMax then
  begin
    SetReason([sfMinimum, sfMaximum], STR_WHY_FINITE);
    Exit;
  end;
  if FNumbers.IsWhole then
  begin
    SetLimit(sfMinimum, StatMinText(FNumbers), WholeToDouble(FNumbers.WholeMin));
    SetLimit(sfMaximum, StatMaxText(FNumbers), WholeToDouble(FNumbers.WholeMax));
    Exit;
  end;
  // the other types with decimals have more than the 80 bits
  FloatType := nil;
  if FData.DataType is TFloatType then
    FloatType := TFloatType(FData.DataType);
  SetLimit(sfMinimum, StatMinText(FNumbers, FloatType), StatF80ToDouble(FNumbers.FltMin));
  SetLimit(sfMaximum, StatMaxText(FNumbers, FloatType), StatF80ToDouble(FNumbers.FltMax));
end;

// against the same share for each of the 256 byte values: around 255 for random data
procedure TStatCalc.CalcChiSquare;
var
  Counts: array[Byte] of Int64;
  i, Size: Int64;
  Sum, Share: Double;
  B: Integer;
begin
  FillChar(Counts, SizeOf(Counts), 0);
  Size := FData.Count * FData.DataType.Size;
  i := 0;
  while i < Size do
  begin
    if i and $FFFF = 0 then
      Report(i, Size, 35, 35);
    Inc(Counts[FData.Data[i]]);
    Inc(i);
  end;
  Share := Size / 256;
  Sum := 0;
  for B := 0 to 255 do
    Sum := Sum + Sqr(Counts[B] - Share) / Share;
  SetNumber(sfChiSquare, Sum);
end;

procedure TStatCalc.Complete(Wanted: TStatFigures; Progress: TStatProgress);
var
  OldMask: TFPUExceptionMask;
begin
  if (Wanted * ORDERED_FIGURES = []) or (FNumbers.Count = 0) or FResults[sfMedian].Known then
    Exit;
  FProgress := Progress;
  OldMask := BeginQuietFpu;
  try
    try
      CalcOrdered;
    except
      on EOutOfMemory do
        SetReason(ORDERED_FIGURES, STR_WHY_MEMORY);
    end;
  finally
    EndQuietFpu(OldMask);
  end;
end;

procedure TStatCalc.CalcOrdered;
type
  TPattern = array[0..65535] of Int64;
var
  Maker: TKeyMaker;
  Buf, Temp: PQWord;
  Rank: array[0..5] of Int64;      // lower and upper neighbour of each quartile
  Found: array[0..5] of TKey;
  At: Int64;                       // values before the current run
  Distinct, ModeCount: Int64;
  Mode: TKey;
  Entropy: Double;

  procedure Run(const K: TKey; Count: Int64);
  var
    i: Integer;
  begin
    Inc(Distinct);
    Entropy := Entropy - Count / FNumbers.Count * Log2(Count / FNumbers.Count);
    if Count > ModeCount then
    begin
      ModeCount := Count;
      Mode := K;
    end;
    for i := 0 to High(Rank) do
      if (Rank[i] >= At) and (Rank[i] < At + Count) then
        Found[i] := K;
    Inc(At, Count);
  end;

  procedure ByCounting;
  var
    Counts: ^TPattern;
    One: TStatData;
    Pattern: Word;
    i, Used: Int64;
    K: TKey;
  begin
    New(Counts);
    try
      FillChar(Counts^, SizeOf(TPattern), 0);
      i := 0;
      if FData.DataType.Size = 1 then
        while i < FData.Count do
        begin
          if i and $FFFF = 0 then
            Report(i, FData.Count, 60, 100);
          Inc(Counts^[FData.Data[i]]);
          Inc(i);
        end
      else
        while i < FData.Count do
        begin
          if i and $FFFF = 0 then
            Report(i, FData.Count, 60, 100);
          Inc(Counts^[PWord(FData.Data + i * 2)^]);
          Inc(i);
        end;
      Buf := GetMem(65536 * 16);
      Temp := GetMem(65536 * 16);
      One.Init(@Pattern, FData.DataType.Size, FData.DataType, FData.BigEndian);
      Used := 0;
      for i := 0 to 65535 do
        if Counts^[i] > 0 then
        begin
          Pattern := i;
          K := Maker.Make(One, 0);
          // the count goes along behind the key
          Buf[Used * 2] := K.Lo;
          Buf[Used * 2 + 1] := Counts^[i];
          Inc(Used);
        end;
      RadixSort(Buf, Temp, Used, 2, 8, nil);
      K.Hi := 0;
      i := 0;
      while i < Used do
      begin
        K.Lo := Buf[i * 2];
        Run(K, Buf[i * 2 + 1]);
        Inc(i);
      end;
    finally
      Dispose(Counts);
    end;
  end;

  procedure BySorting;
  var
    Words: Integer;
    i, Start: Int64;
    K, Last: TKey;
  begin
    Words := Maker.Size div 8;
    Buf := GetMem(FData.Count * Maker.Size);
    Temp := GetMem(FData.Count * Maker.Size);
    i := 0;
    while i < FData.Count do
    begin
      if i and $FFF = 0 then
        Report(i, FData.Count, 60, 70);
      K := Maker.Make(FData, i);
      Buf[i * Words] := K.Lo;
      if Words = 2 then
        Buf[i * 2 + 1] := K.Hi;
      Inc(i);
    end;
    RadixSort(Buf, Temp, FData.Count, Words, Maker.Size, Report);
    Start := 0;
    Last.Hi := 0;
    K.Hi := 0;
    i := 0;
    while i < FData.Count do
    begin
      if i and $FFF = 0 then
        Report(i, FData.Count, 90, 100);
      K.Lo := Buf[i * Words];
      if Words = 2 then
        K.Hi := Buf[i * 2 + 1];
      if (i > 0) and ((K.Lo <> Last.Lo) or (K.Hi <> Last.Hi)) then
      begin
        Run(Last, i - Start);
        Start := i;
      end;
      Last := K;
      Inc(i);
    end;
    Run(Last, FData.Count - Start);
  end;

  // the value at a quarter of the way, between two neighbours if need be
  function Quarter(Index: Integer; out Text: string): Double;
  var
    A, B: TKey;
    Part: Double;
  begin
    A := Found[(Index - 1) * 2];
    B := Found[(Index - 1) * 2 + 1];
    if (A.Lo = B.Lo) and (A.Hi = B.Hi) then
    begin
      Text := Maker.Text(A);
      Exit(Maker.Number(A));
    end;
    Part := ((FNumbers.Count - 1) * Index mod 4) / 4;
    Result := Maker.Number(A) * (1 - Part) + Maker.Number(B) * Part;
    Text := StatNumberText(Result);
  end;

var
  i: Integer;
  Q1, Q2, Q3: Double;
  T1, T2, T3: string;
begin
  Maker.Init(FData.DataType);
  Buf := nil;
  Temp := nil;
  At := 0;
  Distinct := 0;
  ModeCount := 0;
  Entropy := 0;
  for i := 1 to 3 do
  begin
    Rank[i * 2 - 2] := (FNumbers.Count - 1) * i div 4;
    Rank[i * 2 - 1] := Rank[i * 2 - 2] + Ord((FNumbers.Count - 1) * i mod 4 <> 0);
  end;
  try
    if FData.DataType.Size <= 2 then
      ByCounting
    else
      BySorting;
  finally
    FreeMem(Buf);
    FreeMem(Temp);
  end;
  Q1 := Quarter(1, T1);
  Q2 := Quarter(2, T2);
  Q3 := Quarter(3, T3);
  if IsInfinite(Q2) or IsNan(Q2) then
    SetValue(sfMedian, T2, [])
  else
    SetValue(sfMedian, T2, [Q2]);
  if IsInfinite(Q1) or IsNan(Q1) or IsInfinite(Q3) or IsNan(Q3) then
    SetValue(sfQuartiles, T1 + ' / ' + T3, [])
  else
    SetValue(sfQuartiles, T1 + ' / ' + T3, [Q1, Q3]);
  // -0 for a single value
  SetNumber(sfEntropy, Abs(Entropy));
  SetValue(sfDistinct, IntToStr(Distinct), []);
  if (ModeCount = 1) and (Distinct > 1) then
    SetReason([sfMode], STR_WHY_DIFFER)
  else if ModeCount = 1 then
    SetValue(sfMode, Maker.Text(Mode), [])
  else
    SetValue(sfMode, Format(STR_FIG_TIMES, [Maker.Text(Mode), ModeCount]), []);
end;

end.
