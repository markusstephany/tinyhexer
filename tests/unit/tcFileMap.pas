(*
  Tiny Hexer - tests of the file map
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit tcFileMap;

{$mode delphi}

interface

uses
  Types, SysUtils, Math, fpcunit, testregistry, THDataTypes, uFileMap;

type
  TTestFileMap = class(TTestCase)
  private
    function Calc(const S: RawByteString; Order: TMapOrder; W, H: Integer;
      Piece: Int64 = MaxInt): TMapCalc;
  published
    procedure HilbertNeighbours;
    procedure PointsAndCells;
    procedure BytesAndCells;
    procedure HugeFile;
    procedure SizeOfTheCells;
    procedure Kinds;
    procedure MostFrequentKind;
    procedure EntropyOfBlocks;
    procedure SlidingWindow;
    procedure InPieces;
    procedure Values;
    procedure ValuesInParts;
    procedure NoNumbers;
    procedure RangeOfValues;
    procedure Nothing;
    procedure FixedRows;
    procedure FixedRowsScale;
    procedure FixedRowsLimit;
    procedure ValuesFromStart;
    procedure ZoomKeepsThePlace;
  end;

implementation

// also if there are fewer bytes than cells, or the cells get another size
procedure TTestFileMap.ZoomKeepsThePlace;
const
  LENGTHS: array[0..2] of Int64 = (200000, 100000, 300);
  SIZES: array[0..2] of TPoint = ((X: 640; Y: 380), (X: 641; Y: 383), (X: 90; Y: 300));
var
  O: TMapOrder;
  A, B: TMapLayout;
  S, P, Q: TPoint;
  Pos, Len, F: Int64;
begin
  for O := Low(TMapOrder) to High(TMapOrder) do
    for S in SIZES do
      for Len in LENGTHS do
      begin
        A.Init(O, S.X, S.Y, 0, 2 * Len);
        Pos := Len * 3 div 4;
        P := A.PointOf(A.CellOf(Pos));
        F := A.ZoomFirst(A.CellOf(Pos), S.X, S.Y, Len);
        if (F < 0) or (F + Len > 2 * Len) then
          Continue;
        B.Init(O, S.X, S.Y, F, Len);
        Q := B.PointOf(B.CellOf(Pos));
        P := Point(P.X * A.Scale + A.Scale div 2 + (S.X - A.Cols * A.Scale) div 2,
          P.Y * A.Scale + A.Scale div 2 + (S.Y - A.Rows * A.Scale) div 2);
        Q := Point(Q.X * B.Scale + B.Scale div 2 + (S.X - B.Cols * B.Scale) div 2,
          Q.Y * B.Scale + B.Scale div 2 + (S.Y - B.Rows * B.Scale) div 2);
        AssertTrue(Format('%d: %dx%d, %d: %d,%d / %d,%d', [Ord(O), S.X, S.Y, Len, P.X, P.Y, Q.X, Q.Y]),
          (Abs(P.X - Q.X) <= A.Scale + B.Scale) and (Abs(P.Y - Q.Y) <= A.Scale + B.Scale));
      end;
end;

function TTestFileMap.Calc(const S: RawByteString; Order: TMapOrder; W, H: Integer;
  Piece: Int64): TMapCalc;
var
  L: TMapLayout;
begin
  L.Init(Order, W, H, 0, Length(S));
  Result := TMapCalc.Create(L, Length(S));
  while Result.Step(PByte(S), Piece) do
    ;
end;

// each cell one value, each row under the one before; the last value is cut off
procedure TTestFileMap.FixedRows;
var
  L: TMapLayout;
  C: TMapCalc;
  S: RawByteString;
  i: Integer;
begin
  // a head of 3 bytes, values 0..9 of 2 bytes, one byte more
  S := 'abc';
  for i := 0 to 9 do
    S := S + Chr(i) + #0;
  S := S + #7;
  L.InitRows(4, 2, 100, 100, 1, 3, Length(S) - 3);
  CheckEquals(4, L.Cols, 'cols');
  CheckEquals(3, L.Rows, 'rows');
  CheckEquals(11, L.Count, 'count');
  Check(L.IsFinest, 'finest');
  CheckEquals(3, L.CellStart(0), 'first');
  CheckEquals(13, L.CellStart(5), 'start');
  CheckEquals(Length(S), L.CellStart(11), 'end');
  CheckEquals(-1, L.CellOf(2), 'head');
  CheckEquals(5, L.CellOf(14), 'second byte');
  CheckEquals(10, L.CellOf(Length(S) - 1), 'last');
  CheckEquals(-1, L.CellOf(Length(S)), 'behind');
  CheckEquals(5, L.CellAt(1, 1), 'at');
  CheckEquals(1, L.PointOf(5).X, 'x');
  CheckEquals(1, L.PointOf(5).Y, 'y');
  CheckEquals(-1, L.CellAt(3, 2), 'behind the last value');
  C := TMapCalc.Create(L, Length(S), FindDataType('u16'));
  try
    while C.Step(PByte(S), 5) do
      ;
    for i := 0 to 9 do
      CheckEquals(i, C.Cells[i].Value, 0, 'value ' + IntToStr(i));
    Check(IsNan(C.Cells[10].Value), 'cut off');
  finally
    C.Free;
  end;
end;

procedure TTestFileMap.FixedRowsScale;
var
  L: TMapLayout;
begin
  L.InitRows(10, 1, 100, 50, 0, 0, 100);
  CheckEquals(5, L.Scale, 'fits');
  L.InitRows(200, 1, 100, 50, 0, 0, 1000);
  CheckEquals(1, L.Scale, 'too wide');
  L.InitRows(200, 1, 100, 50, 3, 0, 1000);
  CheckEquals(3, L.Scale, 'given');
  L.InitRows(10, 1, 100, 50, 0, 0, 0);
  CheckEquals(0, L.Count, 'nothing');
  CheckEquals(-1, L.CellAt(0, 0), 'no cell');
end;

procedure TTestFileMap.FixedRowsLimit;
var
  L: TMapLayout;
begin
  L.InitRows(1000, 8, 100, 50, 0, 5, Int64(1) shl 40);
  CheckEquals(MAX_ROW_CELLS div 1000, L.Rows, 'rows');
  CheckEquals(L.Rows * 1000, L.Count, 'count');
  CheckEquals(Int64(L.Count) * 8, L.Length, 'length');
end;

// also without a fixed length of the rows
procedure TTestFileMap.ValuesFromStart;
var
  L: TMapLayout;
  C: TMapCalc;
  S: RawByteString;
begin
  S := #9#1#0#2#0#3#0#4#0;
  L.Init(moRows, 4, 1, 1, 8, 1);
  C := TMapCalc.Create(L, Length(S), FindDataType('u16'));
  try
    while C.Step(PByte(S), MaxInt) do
      ;
    CheckEquals(4, L.Count, 'count');
    CheckEquals(1, C.Cells[0].Value, 0, 'first');
    CheckEquals(4, C.Cells[3].Value, 0, 'last');
  finally
    C.Free;
  end;
end;

// each cell is beside the one before
procedure TTestFileMap.HilbertNeighbours;
const
  SIZES: array[0..5] of TPoint = ((X: 64; Y: 64), (X: 71; Y: 64), (X: 384; Y: 381),
    (X: 30; Y: 200), (X: 250; Y: 6), (X: 98; Y: 62));
var
  S: TPoint;
  L: TMapLayout;
  i: Integer;
  P, Q: TPoint;
begin
  for S in SIZES do
  begin
    L.Init(moHilbert, S.X, S.Y, 0, 1000000);
    AssertEquals('width', S.X and not 1, L.Cols);
    AssertEquals('height', S.Y and not 1, L.Rows);
    AssertEquals('all are used', L.Cols * L.Rows, L.Count);
    P := L.PointOf(0);
    for i := 1 to L.Count - 1 do
    begin
      Q := L.PointOf(i);
      AssertEquals(Format('%dx%d, distance at %d', [S.X, S.Y, i]), 1,
        Abs(P.X - Q.X) + Abs(P.Y - Q.Y));
      P := Q;
    end;
  end;
end;

procedure TTestFileMap.PointsAndCells;
var
  Order: TMapOrder;
  L: TMapLayout;
  i: Integer;
  P: TPoint;
begin
  for Order := Low(Order) to High(Order) do
  begin
    L.Init(Order, 50, 40, 0, 1500);
    for i := 0 to L.Count - 1 do
    begin
      P := L.PointOf(i);
      AssertTrue('inside', (P.X >= 0) and (P.Y >= 0) and (P.X < L.Cols) and (P.Y < L.Rows));
      AssertEquals('back', i, L.CellAt(P.X, P.Y));
    end;
    AssertEquals('outside', -1, L.CellAt(L.Cols, 0));
    AssertEquals('before', -1, L.CellAt(-1, 0));
  end;
end;

procedure TTestFileMap.BytesAndCells;
var
  L: TMapLayout;
  i: Integer;
  Pos: Int64;
begin
  L.Init(moHilbert, 16, 16, 100, 1003);
  AssertEquals('cells', 256, L.Count);
  AssertEquals('begin', 100, L.CellStart(0));
  AssertEquals('end', 1103, L.CellStart(L.Count));
  for i := 0 to L.Count - 1 do
  begin
    AssertTrue('not empty', L.CellStart(i + 1) > L.CellStart(i));
    for Pos := L.CellStart(i) to L.CellStart(i + 1) - 1 do
      AssertEquals('cell of ' + IntToStr(Pos), i, L.CellOf(Pos));
  end;
  AssertEquals('before', -1, L.CellOf(99));
  AssertEquals('behind', -1, L.CellOf(1103));
end;

procedure TTestFileMap.HugeFile;
var
  L: TMapLayout;
  Size: Int64;
  i: Integer;
begin
  Size := Int64(1) shl 50 + 12345;
  L.Init(moHilbert, 2000, 2000, 0, Size);
  AssertEquals('cells', 1000 * 1000, L.Count);
  AssertEquals('end', Size, L.CellStart(L.Count));
  i := 0;
  while i < L.Count do
  begin
    AssertEquals('first', i, L.CellOf(L.CellStart(i)));
    AssertEquals('last', i, L.CellOf(L.CellStart(i + 1) - 1));
    Inc(i, 997);
  end;
end;

// a small file has large cells, one for each byte
procedure TTestFileMap.SizeOfTheCells;
var
  L: TMapLayout;
begin
  L.Init(moHilbert, 300, 260, 0, 60);
  AssertEquals('side', 18, L.Cols);
  AssertEquals('scale', 16, L.Scale);
  AssertEquals('cells', 60, L.Count);
  AssertTrue('finest', L.IsFinest);
  L.Init(moRows, 300, 260, 0, 60);
  AssertEquals('row', 300 div 16, L.Cols);
  AssertTrue('rows, finest', L.IsFinest);
  L.Init(moRows, 300, 260, 0, 1000000);
  AssertEquals('large, row', 300, L.Cols);
  AssertEquals('large, cells', 300 * 260, L.Count);
  AssertFalse('large, finest', L.IsFinest);
end;

procedure TTestFileMap.Kinds;
begin
  AssertTrue('zero', ByteKindOf(0) = bkZero);
  AssertTrue('full', ByteKindOf(255) = bkFull);
  AssertTrue('text', ByteKindOf(Ord('A')) = bkText);
  AssertTrue('blank', ByteKindOf(32) = bkText);
  AssertTrue('end of line', ByteKindOf(10) = bkText);
  AssertTrue('control', ByteKindOf(1) = bkControl);
  AssertTrue('delete', ByteKindOf(127) = bkControl);
  AssertTrue('other', ByteKindOf($80) = bkOther);
end;

procedure TTestFileMap.MostFrequentKind;
var
  C: TMapCalc;
begin
  // 4 cells of 4 bytes
  C := Calc('abc'#0#0#0#0'x'#255#255#255#1#1#2#3#200, moRows, 4, 1);
  try
    AssertEquals('cells', 4, C.Ready);
    AssertTrue('text', C.Cells[0].Kind = bkText);
    AssertTrue('zero', C.Cells[1].Kind = bkZero);
    AssertTrue('full', C.Cells[2].Kind = bkFull);
    AssertTrue('control', C.Cells[3].Kind = bkControl);
  finally
    C.Free;
  end;
end;

procedure TTestFileMap.EntropyOfBlocks;
var
  S: RawByteString;
  i: Integer;
  C: TMapCalc;
begin
  SetLength(S, 4096);
  for i := 0 to 1023 do
  begin
    S[1 + i] := #7;
    S[1025 + i] := AnsiChar(i and 1);
    S[2049 + i] := AnsiChar(i and 255);
    S[3073 + i] := #255;
  end;
  C := Calc(S, moRows, 4, 1);
  try
    AssertEquals('one value', 0, C.Cells[0].Entropy, 1e-6);
    AssertEquals('two values', 1, C.Cells[1].Entropy, 1e-6);
    AssertEquals('all values', 8, C.Cells[2].Entropy, 1e-6);
  finally
    C.Free;
  end;
end;

// the sliding window gives the same as counting anew for each cell
procedure TTestFileMap.SlidingWindow;
var
  S: RawByteString;
  Counts: array[Byte] of Integer;
  i, Mid, From, j: Integer;
  E: Double;
  C: TMapCalc;
begin
  RandSeed := 4711;
  SetLength(S, 3000);
  for i := 1 to Length(S) do
    S[i] := AnsiChar(Random(1 + i div 12));
  C := Calc(S, moHilbert, 32, 32);
  try
    AssertEquals('cells', 1024, C.Ready);
    for i := 0 to C.Ready - 1 do
    begin
      Mid := (C.Layout.CellStart(i) + C.Layout.CellStart(i + 1)) div 2;
      From := EnsureRange(Mid - 128, 0, Length(S) - 256);
      FillChar(Counts, SizeOf(Counts), 0);
      for j := From to From + 255 do
        Inc(Counts[Ord(S[1 + j])]);
      E := 0;
      for j := 0 to 255 do
        if Counts[j] > 0 then
          E := E - Counts[j] / 256 * Log2(Counts[j] / 256);
      AssertEquals('cell ' + IntToStr(i), E, C.Cells[i].Entropy, 1e-4);
    end;
  finally
    C.Free;
  end;
end;

procedure TTestFileMap.InPieces;
var
  S: RawByteString;
  i: Integer;
  A, B: TMapCalc;
begin
  SetLength(S, 100000);
  for i := 1 to Length(S) do
    S[i] := AnsiChar((i * i) shr 7);
  A := Calc(S, moHilbert, 64, 64);
  B := Calc(S, moHilbert, 64, 64, 700);
  try
    AssertEquals('all', 4096, B.Ready);
    for i := 0 to 4095 do
    begin
      AssertTrue('kind', A.Cells[i].Kind = B.Cells[i].Kind);
      AssertEquals('entropy', A.Cells[i].Entropy, B.Cells[i].Entropy, 0);
    end;
  finally
    A.Free;
    B.Free;
  end;
end;

procedure TTestFileMap.Nothing;
var
  C: TMapCalc;
begin
  C := Calc('', moHilbert, 100, 100);
  try
    AssertEquals('no cell', 0, C.Ready);
    AssertEquals('at', -1, C.Layout.CellAt(0, 0));
  finally
    C.Free;
  end;
  C := Calc('x', moRows, 100, 100);
  try
    AssertEquals('one cell', 1, C.Ready);
    AssertEquals('one byte', 0, C.Cells[0].Entropy, 0);
  finally
    C.Free;
  end;
end;

function ValueCalc(const S: RawByteString; const AType: string; Cols, Rows: Integer;
  Big: Boolean = False; First: Int64 = 0; Len: Int64 = -1): TMapCalc;
var
  L: TMapLayout;
begin
  if Len < 0 then
    Len := Length(S);
  L.Init(moRows, Cols, Rows, First, Len);
  Result := TMapCalc.Create(L, Length(S), FindDataType(AType), Big);
  while Result.Step(PByte(S), 100) do;
end;

procedure TTestFileMap.Values;
const
  S: RawByteString = #1#0#2#0#3#0#5#0#0#1#0#3#7#0#9#0;
var
  C: TMapCalc;
begin
  // cells of 4 bytes: the mean of two values
  C := ValueCalc(S, 'u16', 4, 1);
  try
    AssertEquals('cells', 4, C.Layout.Count);
    AssertEquals('mean', 1.5, C.Cells[0].Value, 0);
    AssertEquals('mean 2', 4, C.Cells[1].Value, 0);
    AssertEquals('mean 3', 512, C.Cells[2].Value, 0);
  finally
    C.Free;
  end;
  C := ValueCalc(S, 'u16', 4, 1, True);
  try
    AssertEquals('big endian', 384, C.Cells[0].Value, 0);
    AssertEquals('big endian 3', 2, C.Cells[2].Value, 0);
  finally
    C.Free;
  end;
end;

// cells smaller than a value, a part that begins within one, the last bytes
procedure TTestFileMap.ValuesInParts;
const
  S: RawByteString = #1#0#0#0#2#0#0#0#3#0;
var
  C: TMapCalc;
  i: Integer;
begin
  C := ValueCalc(S, 'u32', 2, 4, False, 2, 8);
  try
    AssertEquals('cells', 8, C.Layout.Count);
    for i := 0 to 1 do
      AssertEquals('first', 1, C.Cells[i].Value, 0);
    for i := 2 to 5 do
      AssertEquals('second', 2, C.Cells[i].Value, 0);
    for i := 6 to 7 do
      AssertTrue('no whole value', IsNan(C.Cells[i].Value));
  finally
    C.Free;
  end;
end;

procedure TTestFileMap.NoNumbers;
const
  V: array[0..7] of LongWord = ($3F800000, $7FC00000, $7F800000, $7FC00000, $7F7FFFFF, $7F7FFFFF,
    $40000000, $40000000);
var
  S: RawByteString;
  C: TMapCalc;
  Lo, Hi: Double;
begin
  SetString(S, PAnsiChar(@V), SizeOf(V));
  C := ValueCalc(S, 'float32', 4, 1);
  try
    AssertEquals('beside a nan', 1, C.Cells[0].Value, 0);
    AssertTrue('nan and infinity', IsNan(C.Cells[1].Value));
    AssertTrue('largest', C.Cells[2].Value > 3.4e38);
    AssertTrue('range', C.GetRange(Lo, Hi));
    AssertEquals('low', 1, Lo, 0);
  finally
    C.Free;
  end;
  C := ValueCalc(Copy(S, 5, 4), 'float32', 1, 1);
  try
    AssertFalse('no range', C.GetRange(Lo, Hi));
  finally
    C.Free;
  end;
end;

procedure TTestFileMap.RangeOfValues;
var
  S: RawByteString;
  i: Integer;
  C: TMapCalc;
  Lo, Hi: Double;
begin
  SetLength(S, 1000);
  for i := 1 to 1000 do
    S[i] := AnsiChar(100 + i mod 10);
  S[500] := #255;
  S[600] := #0;
  C := ValueCalc(S, 'u8', 100, 10);
  try
    AssertTrue('range', C.GetRange(Lo, Hi));
    AssertEquals('low', 100, Lo, 0);
    AssertEquals('high', 109, Hi, 0);
  finally
    C.Free;
  end;
  AssertEquals('below', 0, ScalePosition(-5, 0, 10), 0);
  AssertEquals('above', 1, ScalePosition(50, 0, 10), 0);
  AssertEquals('between', 0.25, ScalePosition(2.5, 0, 10), 1e-12);
  AssertEquals('one value only', 0, ScalePosition(3, 3, 3), 0);
  AssertEquals('whole range of a double', 0.5, ScalePosition(0, -1.7e308, 1.7e308), 1e-12);
end;

initialization
  RegisterTest(TTestFileMap);

end.
