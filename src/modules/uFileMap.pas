(*
  Tiny Hexer - the data of a file as a picture
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  each cell of the picture stands for a block of bytes. the cells follow a
  hilbert curve (neighbours in the file stay neighbours in the picture) or run
  in rows. for each block it finds out which kind of bytes is the most frequent
  one and how irregular the data are (entropy). no window, no editor
*)
unit uFileMap;

{$mode delphi}

interface

uses
  Types, THDataTypes;

type
  TMapOrder = (moHilbert, moRows);
  // in the order in which a draw is decided
  TByteKind = (bkText, bkOther, bkControl, bkZero, bkFull);

  { where the cells are and which bytes they stand for }
  TMapLayout = record
    Order: TMapOrder;
    Cols, Rows: Integer;     // of cells
    Scale: Integer;          // pixels of a cell in each direction
    First, Length: Int64;    // the bytes shown
    Count: Integer;          // cells in use, not more than Length
    Origin: Int64;           // where the values begin, not behind First
    // rows of so many cells, each one value of UnitSize bytes; 0: as it fits
    PerRow, UnitSize: Integer;
    // the place (Y * Cols + X) of each cell, and the other way round. not with PerRow
    Places, Cells: array of Integer;
    // the best one for an area of AWidth x AHeight pixels
    procedure Init(AOrder: TMapOrder; AWidth, AHeight: Integer; AFirst, ALength: Int64;
      AOrigin: Int64 = 0);
    { rows of a fixed length, from AFirst. AScale 0: the largest one that fits into the
      area, else 1. Length is shorter than ALength if there are more than MAX_ROW_CELLS }
    procedure InitRows(APerRow, AUnitSize, AWidth, AHeight, AScale: Integer;
      AFirst, ALength: Int64);
    // Y * Cols + X
    function PlaceOf(Cell: Integer): Integer;
    // the first byte of a cell; that of Count is the end
    function CellStart(Cell: Integer): Int64;
    // the cell of a byte, -1 outside
    function CellOf(Pos: Int64): Integer;
    function PointOf(Cell: Integer): TPoint;
    // -1: there is none
    function CellAt(X, Y: Integer): Integer;
    // is a cell one byte or, with PerRow, one value
    function IsFinest: Boolean;
    { zoomed in an area of AWidth x AHeight, so that ALength bytes are shown: the first one
      of them, for that Cell stays where it is seen. may be outside of the data }
    function ZoomFirst(Cell, AWidth, AHeight: Integer; ALength: Int64): Int64;
  end;

  TMapCell = record
    Kind: TByteKind;
    Entropy: Single;         // bits per byte, 0..8
    // the mean of the values that begin here, that around it if none does;
    // nan: no number. only with a data type
    Value: Double;
  end;

  { gets the data in pieces, so that the program goes on meanwhile. Data is the
    begin of all data and may be somewhere else for each piece }
  TMapCalc = class
  private
    FLayout: TMapLayout;
    FSize: Int64;
    FCells: array of TMapCell;
    FNext: Integer;
    FCounts: array[Byte] of Integer;
    FSum: Double;            // of c * log2(c) over FCounts
    FFrom, FTo: Int64;       // the bytes in FCounts
    FDataType: TDataType;
    FBigEndian: Boolean;
    function MeanOf(Data: PByte; A, B: Int64): Double;
    procedure Count(P: PByte; ACount: Int64; Delta: Integer);
    function GetCell(Index: Integer): TMapCell;
    procedure DoCell(Data: PByte);
  public
    // with a data type the cells have values; they count from Origin of the layout
    constructor Create(const ALayout: TMapLayout; ASize: Int64; ADataType: TDataType = nil;
      ABigEndian: Boolean = False);
    // about so many bytes; False: it was the last piece
    function Step(Data: PByte; Bytes: Int64): Boolean;
    { the range of the values ready without the lowest and highest percent: a few
      extreme ones would leave one colour for the others. False: no numbers }
    function GetRange(out Lo, Hi: Double): Boolean;
    property Layout: TMapLayout read FLayout;
    property DataType: TDataType read FDataType;
    property BigEndian: Boolean read FBigEndian;
    // of all data
    property Size: Int64 read FSize;
    // so many cells are ready
    property Ready: Integer read FNext;
    property Cells[Index: Integer]: TMapCell read GetCell;
  end;

const
  { the irregularity of a block smaller than this is that of so many bytes
    around it: a few bytes alone say nothing }
  ENTROPY_WINDOW = 256;
  MAX_CELLS = 1 shl 20;
  MAX_ROW_CELLS = 1 shl 24;
  MAX_PER_ROW = 65535;
  MAX_SCALE = 16;

function ByteKindOf(B: Byte): TByteKind;
// where V lies between Lo and Hi, 0..1
function ScalePosition(const V, Lo, Hi: Double): Double;

implementation

uses
  Math, uStatValues;

var
  // c * log2(c)
  LogTable: array[0..ENTROPY_WINDOW] of Double;

function ByteKindOf(B: Byte): TByteKind;
begin
  case B of
    0: Result := bkZero;
    $FF: Result := bkFull;
    // with the ends of lines and tabs, as texts have them
    9, 10, 13, 32..126: Result := bkText;
    1..8, 11, 12, 14..31, 127: Result := bkControl;
  else
    Result := bkOther;
  end;
end;

{ the generalized hilbert curve (Jakub Cerveny): a hilbert curve that fills any
  rectangle. (AX, AY) is the main direction with its length, (BX, BY) the other
  one. each step goes to a neighbour if the sides are even }
procedure Curve(var L: TMapLayout; var Index: Integer; X, Y, AX, AY, BX, BY: Integer);
var
  W, H, DAX, DAY, DBX, DBY, AX2, AY2, BX2, BY2: Integer;

  procedure Line(Len, DX, DY: Integer);
  begin
    while Len > 0 do
    begin
      L.Places[Index] := Y * L.Cols + X;
      Inc(Index);
      Inc(X, DX);
      Inc(Y, DY);
      Dec(Len);
    end;
  end;

begin
  W := Abs(AX + AY);
  H := Abs(BX + BY);
  DAX := Sign(AX);
  DAY := Sign(AY);
  DBX := Sign(BX);
  DBY := Sign(BY);
  if H = 1 then
    Line(W, DAX, DAY)
  else if W = 1 then
    Line(H, DBX, DBY)
  else
  begin
    // div rounds the other way for negative numbers
    AX2 := SarLongint(AX, 1);
    AY2 := SarLongint(AY, 1);
    BX2 := SarLongint(BX, 1);
    BY2 := SarLongint(BY, 1);
    if 2 * W > 3 * H then
    begin
      if Odd(AX2 + AY2) and (W > 2) then
      begin
        Inc(AX2, DAX);
        Inc(AY2, DAY);
      end;
      Curve(L, Index, X, Y, AX2, AY2, BX, BY);
      Curve(L, Index, X + AX2, Y + AY2, AX - AX2, AY - AY2, BX, BY);
    end
    else
    begin
      if Odd(BX2 + BY2) and (H > 2) then
      begin
        Inc(BX2, DBX);
        Inc(BY2, DBY);
      end;
      Curve(L, Index, X, Y, BX2, BY2, AX2, AY2);
      Curve(L, Index, X + BX2, Y + BY2, AX, AY, BX - BX2, BY - BY2);
      Curve(L, Index, X + AX - DAX + BX2 - DBX, Y + AY - DAY + BY2 - DBY,
        -BX2, -BY2, AX2 - AX, AY2 - AY);
    end;
  end;
end;

{ TMapLayout }

procedure TMapLayout.Init(AOrder: TMapOrder; AWidth, AHeight: Integer; AFirst, ALength: Int64;
  AOrigin: Int64);

  function Side(Size: Integer): Integer;
  begin
    Result := Size div Scale;
    if Result > 1 then
      Result := Result and not 1;
    Result := Max(Result, 1);
  end;

  function Room: Int64;
  begin
    Result := Int64(Side(AWidth)) * Side(AHeight);
  end;

var
  i, n: Integer;
begin
  Order := AOrder;
  PerRow := 0;
  UnitSize := 0;
  Origin := AOrigin;
  First := AFirst;
  Length := Max(ALength, 0);
  Scale := MAX_SCALE;
  while (Scale > 1) and (Room < Length) do
    Dec(Scale);
  while Room > MAX_CELLS do
    Inc(Scale);
  Cols := Side(AWidth);
  Rows := Side(AHeight);
  Count := Min(Int64(Cols) * Rows, Length);
  SetLength(Places, Cols * Rows);
  if Order = moRows then
    for i := 0 to High(Places) do
      Places[i] := i
  else
  begin
    n := 0;
    if Cols >= Rows then
      Curve(Self, n, 0, 0, Cols, 0, 0, Rows)
    else
      Curve(Self, n, 0, 0, 0, Rows, Cols, 0);
  end;
  SetLength(Cells, Cols * Rows);
  for i := 0 to High(Places) do
    if i < Count then
      Cells[Places[i]] := i
    else
      Cells[Places[i]] := -1;
end;

procedure TMapLayout.InitRows(APerRow, AUnitSize, AWidth, AHeight, AScale: Integer;
  AFirst, ALength: Int64);
begin
  Order := moRows;
  PerRow := APerRow;
  UnitSize := AUnitSize;
  Origin := AFirst;
  First := AFirst;
  Cols := PerRow;
  // whole rows
  Length := EnsureRange(ALength, 0, Int64(MAX_ROW_CELLS div Cols) * Cols * UnitSize);
  // the last value may be cut off
  Count := (Length + UnitSize - 1) div UnitSize;
  Rows := Max((Count + Cols - 1) div Cols, 1);
  Places := nil;
  Cells := nil;
  Scale := AScale;
  if Scale = 0 then
  begin
    Scale := MAX_SCALE;
    while (Scale > 1) and ((Int64(Cols) * Scale > AWidth) or (Int64(Rows) * Scale > AHeight)) do
      Dec(Scale);
  end;
end;

function TMapLayout.PlaceOf(Cell: Integer): Integer;
begin
  if PerRow > 0 then
    Result := Cell
  else
    Result := Places[Cell];
end;

function TMapLayout.CellStart(Cell: Integer): Int64;
begin
  if PerRow > 0 then
    Exit(First + Min(Int64(Cell) * UnitSize, Length));
  if Count = 0 then
    Exit(First);
  // without the product of both, which has no room in 64 bits for large files
  Result := First + Cell * (Length div Count) + Cell * (Length mod Count) div Count;
end;

function TMapLayout.CellOf(Pos: Int64): Integer;
begin
  Dec(Pos, First);
  if (Pos < 0) or (Pos >= Length) then
    Exit(-1);
  if PerRow > 0 then
    Exit(Pos div UnitSize);
  Result := Min(Trunc(Pos / Length * Count), Count - 1);
  // the floating point number may be beside it by one
  Inc(Pos, First);
  while CellStart(Result) > Pos do
    Dec(Result);
  while CellStart(Result + 1) <= Pos do
    Inc(Result);
end;

function TMapLayout.PointOf(Cell: Integer): TPoint;
begin
  Result := Point(PlaceOf(Cell) mod Cols, PlaceOf(Cell) div Cols);
end;

function TMapLayout.CellAt(X, Y: Integer): Integer;
begin
  if (X < 0) or (Y < 0) or (X >= Cols) or (Y >= Rows) then
    Exit(-1);
  Result := Y * Cols + X;
  if PerRow = 0 then
    Result := Cells[Result]
  else if Result >= Count then
    Result := -1;
end;

function TMapLayout.IsFinest: Boolean;
begin
  Result := (PerRow > 0) or (Count >= Length);
end;

function TMapLayout.ZoomFirst(Cell, AWidth, AHeight: Integer; ALength: Int64): Int64;
var
  L: TMapLayout;
  P: TPoint;
  i: Integer;
begin
  Result := CellStart(Cell);
  P := PointOf(Cell);
  L.Init(Order, AWidth, AHeight, 0, ALength);
  // both are in the middle of the area
  i := L.CellAt(
    EnsureRange((P.X * Scale + Scale div 2 + (AWidth - Cols * Scale) div 2 -
      (AWidth - L.Cols * L.Scale) div 2) div L.Scale, 0, L.Cols - 1),
    EnsureRange((P.Y * Scale + Scale div 2 + (AHeight - Rows * Scale) div 2 -
      (AHeight - L.Rows * L.Scale) div 2) div L.Scale, 0, L.Rows - 1));
  // the bytes do not fill the area
  if i < 0 then
    i := L.Count - 1;
  Dec(Result, L.CellStart(i));
end;

{ TMapCalc }

function ScalePosition(const V, Lo, Hi: Double): Double;
begin
  if V <= Lo then
    Result := 0
  else if V >= Hi then
    Result := 1
  else
    // the halves: the whole range may be too large for a double
    Result := EnsureRange((V / 2 - Lo / 2) / (Hi / 2 - Lo / 2), 0, 1);
end;

constructor TMapCalc.Create(const ALayout: TMapLayout; ASize: Int64; ADataType: TDataType;
  ABigEndian: Boolean);
begin
  inherited Create;
  FDataType := ADataType;
  FBigEndian := ABigEndian;
  FLayout := ALayout;
  FSize := ASize;
  SetLength(FCells, FLayout.Count);
end;

function TMapCalc.GetCell(Index: Integer): TMapCell;
begin
  Result := FCells[Index];
end;

// Delta 1: they come into the window, -1: they leave it
procedure TMapCalc.Count(P: PByte; ACount: Int64; Delta: Integer);
var
  C: Integer;
begin
  while ACount > 0 do
  begin
    C := FCounts[P^];
    FSum := FSum - LogTable[C] + LogTable[C + Delta];
    FCounts[P^] := C + Delta;
    Inc(P);
    Dec(ACount);
  end;
end;

function TMapCalc.MeanOf(Data: PByte; A, B: Int64): Double;
var
  Values: TStatData;
  i, Last, Count: Int64;
  V: Double;
begin
  Values.Init(Data + FLayout.Origin, FSize - FLayout.Origin, FDataType, FBigEndian);
  Dec(A, FLayout.Origin);
  Dec(B, FLayout.Origin);
  i := (A + FDataType.Size - 1) div FDataType.Size;
  Last := (B + FDataType.Size - 1) div FDataType.Size - 1;
  if i > Last then
  begin
    i := A div FDataType.Size;
    Last := i;
  end;
  // the last bytes may be no whole value
  Last := Min(Last, Values.Count - 1);
  Result := 0;
  Count := 0;
  while i <= Last do
  begin
    V := Values.Number(i);
    if not IsNan(V) and not IsInfinite(V) then
    begin
      Inc(Count);
      // a sum could be too large
      Result := Result - Result / Count + V / Count;
    end;
    Inc(i);
  end;
  if Count = 0 then
    Result := NaN;
end;

function TMapCalc.GetRange(out Lo, Hi: Double): Boolean;
const
  SAMPLES = 20000;
var
  V: array of Double;

  procedure Sort(L, R: Integer);
  var
    i, j: Integer;
    P, T: Double;
  begin
    repeat
      i := L;
      j := R;
      P := V[(L + R) div 2];
      repeat
        while V[i] < P do
          Inc(i);
        while V[j] > P do
          Dec(j);
        if i <= j then
        begin
          T := V[i];
          V[i] := V[j];
          V[j] := T;
          Inc(i);
          Dec(j);
        end;
      until i > j;
      if L < j then
        Sort(L, j);
      L := i;
    until L >= R;
  end;

var
  i, n, Step: Integer;
begin
  Lo := 0;
  Hi := 0;
  if FDataType = nil then
    Exit(False);
  // odd, so that it does not follow the columns of tables
  Step := FNext div SAMPLES or 1;
  SetLength(V, FNext div Step + 1);
  n := 0;
  i := 0;
  while i < FNext do
  begin
    if not IsNan(FCells[i].Value) then
    begin
      V[n] := FCells[i].Value;
      Inc(n);
    end;
    Inc(i, Step);
  end;
  Result := n > 0;
  if not Result then
    Exit;
  Sort(0, n - 1);
  Lo := V[n div 100];
  Hi := V[n - 1 - n div 100];
  if Lo = Hi then
  begin
    Lo := V[0];
    Hi := V[n - 1];
  end;
end;

procedure TMapCalc.DoCell(Data: PByte);
var
  A, B, WA, WB, i: Int64;
  Kinds: array[TByteKind] of Int64;
  Big: array[Byte] of Int64;
  K: TByteKind;
  Sum: Double;
  P: PByte;
begin
  A := FLayout.CellStart(FNext);
  B := FLayout.CellStart(FNext + 1);
  FillChar(Kinds, SizeOf(Kinds), 0);
  if B - A >= ENTROPY_WINDOW then
  begin
    FillChar(Big, SizeOf(Big), 0);
    P := Data + A;
    i := B - A;
    while i > 0 do
    begin
      Inc(Big[P^]);
      Inc(P);
      Dec(i);
    end;
    Sum := 0;
    for i := 0 to 255 do
      if Big[i] > 0 then
      begin
        Inc(Kinds[ByteKindOf(i)], Big[i]);
        Sum := Sum + Big[i] * Log2(Big[i]);
      end;
    WA := A;
    WB := B;
  end
  else
  begin
    for i := A to B - 1 do
      Inc(Kinds[ByteKindOf(Data[i])]);
    // a window that slides over the data
    WA := EnsureRange((A + B) div 2 - ENTROPY_WINDOW div 2, 0, Max(FSize - ENTROPY_WINDOW, 0));
    WB := Min(WA + ENTROPY_WINDOW, FSize);
    if (WA >= FTo) or (WA < FFrom) then
    begin
      FillChar(FCounts, SizeOf(FCounts), 0);
      FSum := 0;
      FFrom := WA;
      FTo := WA;
    end;
    // out first: the table ends with the size of the window
    Count(Data + FFrom, WA - FFrom, -1);
    Count(Data + FTo, WB - FTo, 1);
    FFrom := WA;
    FTo := WB;
    Sum := FSum;
  end;
  FCells[FNext].Kind := bkText;
  for K := Low(K) to High(K) do
    if Kinds[K] > Kinds[FCells[FNext].Kind] then
      FCells[FNext].Kind := K;
  FCells[FNext].Entropy := EnsureRange(Log2(WB - WA) - Sum / (WB - WA), 0, 8);
  if FDataType <> nil then
    FCells[FNext].Value := MeanOf(Data, A, B);
  Inc(FNext);
end;

function TMapCalc.Step(Data: PByte; Bytes: Int64): Boolean;
var
  Start: Int64;
  Last: Integer;
begin
  if FNext < FLayout.Count then
  begin
    Start := FLayout.CellStart(FNext);
    Last := FNext + 50000;
    while (FNext < FLayout.Count) and (FNext < Last) and
      (FLayout.CellStart(FNext) - Start < Bytes) do
      DoCell(Data);
  end;
  Result := FNext < FLayout.Count;
end;

procedure InitTable;
var
  i: Integer;
begin
  for i := 1 to High(LogTable) do
    LogTable[i] := i * Log2(i);
end;

initialization
  InitTable;

end.
