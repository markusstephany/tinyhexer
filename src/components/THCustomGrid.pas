(*
  Tiny Hexer - grid base class of the hex editor (TTHCustomGrid)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ grid base class of the hex editor. rows are 64 bit numbers, so that data far
  beyond 4 GB can be shown:
  - uniform scrollable rows (DefaultRowHeight); fixed rows and all columns ask
    the descendant for their size (GetRowHeights, GetColWidths). no list per
    row, every position is calculated
  - no grid lines, no sizing or moving of cells, no inplace editor
  - the descendant paints everything (Paint)
  - a left click selects the cell and starts selecting (gsSelecting); while
    dragging the cell below the mouse is taken, at most one behind the last
    fully visible one; further out TimedScroll moves on (driven by the timer
    of the descendant, WM_TIMER id 1)
  - vertical scroll bar with a proportional thumb in rows; beyond 2^30 rows
    the rows are divided for windows (scroll bar values are 32 bit),
    horizontal scroll bar in columns }
unit THCustomGrid;

{$mode delphi}

interface

uses
  Windows, Classes, Controls, Forms, StdCtrls, LMessages, Messages;

type
  // cell coordinate: column and row
  TGridCoord = record
    X: Longint;
    Y: Int64;
  end;

  TGridState = (gsNormal, gsSelecting);

  { the visible cells of one direction, in pixels from the edge of the window }
  TTHCellLayout = record
    FixedEnd: Integer;     // end of the fixed cells
    CellsEnd: Integer;     // end of the visible cells, not more than AreaEnd
    AreaEnd: Integer;      // size of the client area
    LastFull: Int64;       // last fully visible cell, at least the first visible one
    LastFullEnd: Integer;  // end of the fully visible cells
  end;

  TTHCustomGrid = class(TCustomControl)
  private
    FRowCount: Int64;
    FColCount: Integer;
    FFixedRows: Integer;
    FFixedCols: Integer;
    FTopRow: Int64;
    FLeftCol: Integer;
    FRow: Int64;
    FCol: Integer;
    FDefaultRowHeight: Integer;
    FDefaultColWidth: Integer;
    FScrollBars: TScrollStyle;
    FScrollDiv: Int64;          // rows per unit of the vertical scroll bar
    FUpdatingScrollBars: Boolean;
    function GetColW(Index: Longint): Integer;
    procedure SetColW(Index: Longint; Value: Integer);
    function GetRowH(Index: Int64): Integer;
    procedure SetRowH(Index: Int64; Value: Integer);
    procedure SetRowCount(const Value: Int64);
    procedure SetColCount(const Value: Integer);
    procedure SetFixedRows(const Value: Integer);
    procedure SetFixedCols(const Value: Integer);
    procedure SetTopRow(const Value: Int64);
    procedure SetLeftCol(const Value: Integer);
    procedure SetRow(const Value: Int64);
    procedure SetCol(const Value: Integer);
    procedure SetDefaultRowHeight(const Value: Integer);
    procedure SetDefaultColWidth(const Value: Integer);
    procedure SetScrollBars(const Value: TScrollStyle);
    function GetVisibleColCount: Integer;
    function FixedHeight: Integer;
    function FixedWidth: Integer;
    function MaxTopRow: Int64;
    function MaxLeftCol: Integer;
    function MeasureColumns: TTHCellLayout;
    function MeasureRows: TTHCellLayout;
    // the fixed cells, then those from LeftCol/TopRow on, also outside of the
    // window; -1 behind the last cell
    function ColumnAt(X: Integer): Integer;
    function RowAt(Y: Integer): Int64;
    procedure MoveTopLeft(ALeft: Integer; ATop: Int64);
    procedure ClampInView(ACol: Integer; ARow: Int64);
    procedure InvalidateCell(ACol: Integer; ARow: Int64);
    procedure WMEraseBkgnd(var Msg: TLMEraseBkgnd); message LM_ERASEBKGND;
  protected
    FGridState: TGridState;
    // the descendant decides about the sizes (fixed rows and all columns)
    procedure SetColWidths(Index: Longint; Value: Integer); virtual;
    function GetColWidths(Index: Longint): Integer; virtual;
    procedure SetRowHeights(Index: Int64; Value: Integer); virtual;
    function GetRowHeights(Index: Int64): Integer; virtual;
    procedure CalcLayout(out AColumns, ARows: TTHCellLayout);
    // move the current cell if SelectCell allows it; Show scrolls it into
    // view. MoveAnchor is ignored, the hex editor keeps its own selection
    procedure MoveColRow(ACol: Longint; ARow: Int64; MoveAnchor, Show: Boolean);
    function SelectCell(ACol: Longint; ARow: Int64): Boolean; virtual;
    // TopRow or LeftCol changed
    procedure TopLeftChanged; virtual;
    // while selecting with the mouse outside the fully visible cells: the
    // current cell moves one cell in that direction (call it on WM_TIMER)
    procedure TimedScroll;
    // the mouse on the control for TimedScroll. False: unknown, e.g. while the
    // lock screen is shown
    function GetMouse(out P: TPoint): Boolean; virtual;
    // False when not selecting. ends the selecting if the mouse button got
    // lost (a dialog, another window): then no MouseUp comes
    function StillSelecting: Boolean;
    // rows of a scroll page (fully visible scrollable rows)
    function ScrollPageRows: Integer;
    procedure UpdateScrollBars;
    procedure CreateWnd; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer); override;
    procedure WMVScroll(var Msg: TWMVScroll); message WM_VSCROLL;
    procedure WMHScroll(var Msg: TWMHScroll); message WM_HSCROLL;
    property ColWidths[Index: Longint]: Integer read GetColW write SetColW;
    property RowHeights[Index: Int64]: Integer read GetRowH write SetRowH;
    property DefaultRowHeight: Integer read FDefaultRowHeight
      write SetDefaultRowHeight;
    property DefaultColWidth: Integer read FDefaultColWidth
      write SetDefaultColWidth;
    property FixedRows: Integer read FFixedRows write SetFixedRows;
    property FixedCols: Integer read FFixedCols write SetFixedCols;
    property ScrollBars: TScrollStyle read FScrollBars write SetScrollBars
      default ssBoth;
  public
    constructor Create(AOwner: TComponent); override;
    // the client rectangle of a cell, empty if it is not visible; a partly
    // visible cell is cut at the client area
    function CellRect(ACol: Longint; ARow: Int64): TRect;
    // the cell at a client point; if one axis is outside, the whole point
    // counts as outside (-1, -1)
    function MouseCoord(X, Y: Integer): TGridCoord;
    property RowCount: Int64 read FRowCount write SetRowCount;
    property ColCount: Integer read FColCount write SetColCount;
    property TopRow: Int64 read FTopRow write SetTopRow;
    property LeftCol: Integer read FLeftCol write SetLeftCol;
    property Row: Int64 read FRow write SetRow;
    property Col: Integer read FCol write SetCol;
    // the fully visible scrollable columns from LeftCol
    property VisibleColCount: Integer read GetVisibleColCount;
  end;

implementation

uses
  Math;

const
  // largest range given to a windows scroll bar
  SCROLL_LIMIT = 1 shl 30;
  // id of the selecting timer
  SELECT_TIMER = 1;

constructor TTHCustomGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // no click events of the control: the grid fires Click and DblClick itself
  // in its mouse handling
  ControlStyle := [csCaptureMouse, csOpaque, csDoubleClicks];
  TabStop := True;
  FScrollBars := ssBoth;
  FColCount := 5;
  FRowCount := 5;
  FFixedCols := 1;
  FFixedRows := 1;
  FTopRow := 1;
  FLeftCol := 1;
  FRow := 1;
  FCol := 1;
  FDefaultRowHeight := 24;
  FDefaultColWidth := 64;
  FScrollDiv := 1;
end;

function TTHCustomGrid.GetColW(Index: Longint): Integer;
begin
  Result := GetColWidths(Index);
end;

procedure TTHCustomGrid.SetColW(Index: Longint; Value: Integer);
begin
  SetColWidths(Index, Value);
  Invalidate;
end;

function TTHCustomGrid.GetRowH(Index: Int64): Integer;
begin
  Result := GetRowHeights(Index);
end;

procedure TTHCustomGrid.SetRowH(Index: Int64; Value: Integer);
begin
  SetRowHeights(Index, Value);
  Invalidate;
end;

procedure TTHCustomGrid.SetColWidths(Index: Longint; Value: Integer);
begin
end;

function TTHCustomGrid.GetColWidths(Index: Longint): Integer;
begin
  Result := FDefaultColWidth;
end;

procedure TTHCustomGrid.SetRowHeights(Index: Int64; Value: Integer);
begin
end;

function TTHCustomGrid.GetRowHeights(Index: Int64): Integer;
begin
  Result := FDefaultRowHeight;
end;

function TTHCustomGrid.FixedHeight: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FFixedRows - 1 do
    Inc(Result, GetRowHeights(I));
end;

function TTHCustomGrid.FixedWidth: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to FFixedCols - 1 do
    Inc(Result, GetColWidths(I));
end;

function TTHCustomGrid.ScrollPageRows: Integer;
var
  H: Integer;
begin
  H := ClientHeight - FixedHeight;
  if (H <= 0) or (FDefaultRowHeight <= 0) then
    Result := 0
  else
    Result := H div FDefaultRowHeight;
end;

function TTHCustomGrid.MaxTopRow: Int64;
var
  P: Integer;
begin
  P := ScrollPageRows;
  if P < 1 then
    P := 1;
  Result := FRowCount - P;
  if Result < FFixedRows then
    Result := FFixedRows;
end;

// the smallest LeftCol that still shows the last column
function TTHCustomGrid.MaxLeftCol: Integer;
var
  W, Room: Integer;
begin
  Result := FColCount - 1;
  if Result < FFixedCols then
  begin
    Result := FFixedCols;
    Exit;
  end;
  Room := ClientWidth - FixedWidth;
  W := GetColWidths(Result);
  while (Result > FFixedCols) and (W + GetColWidths(Result - 1) <= Room) do
  begin
    Dec(Result);
    Inc(W, GetColWidths(Result));
  end;
end;

procedure TTHCustomGrid.SetRowCount(const Value: Int64);
var
  V: Int64;
begin
  V := Value;
  if V < FFixedRows + 1 then
    V := FFixedRows + 1;
  if V = FRowCount then
    Exit;
  FRowCount := V;
  if FRow >= FRowCount then
    FRow := FRowCount - 1;
  if FTopRow > MaxTopRow then
    FTopRow := MaxTopRow;
  UpdateScrollBars;
  Invalidate;
end;

procedure TTHCustomGrid.SetColCount(const Value: Integer);
var
  V: Integer;
begin
  V := Value;
  if V < FFixedCols + 1 then
    V := FFixedCols + 1;
  if V = FColCount then
    Exit;
  FColCount := V;
  if FCol >= FColCount then
    FCol := FColCount - 1;
  if FLeftCol > MaxLeftCol then
    FLeftCol := MaxLeftCol;
  UpdateScrollBars;
  Invalidate;
end;

procedure TTHCustomGrid.SetFixedRows(const Value: Integer);
begin
  if Value = FFixedRows then
    Exit;
  FFixedRows := Value;
  if FRowCount <= FFixedRows then
    FRowCount := FFixedRows + 1;
  if FRow < FFixedRows then
    FRow := FFixedRows;
  if FTopRow < FFixedRows then
    FTopRow := FFixedRows;
  UpdateScrollBars;
  Invalidate;
end;

procedure TTHCustomGrid.SetFixedCols(const Value: Integer);
begin
  if Value = FFixedCols then
    Exit;
  FFixedCols := Value;
  if FColCount <= FFixedCols then
    FColCount := FFixedCols + 1;
  if FCol < FFixedCols then
    FCol := FFixedCols;
  if FLeftCol < FFixedCols then
    FLeftCol := FFixedCols;
  UpdateScrollBars;
  Invalidate;
end;

procedure TTHCustomGrid.SetTopRow(const Value: Int64);
begin
  MoveTopLeft(FLeftCol, Value);
end;

procedure TTHCustomGrid.SetLeftCol(const Value: Integer);
begin
  MoveTopLeft(Value, FTopRow);
end;

procedure TTHCustomGrid.SetRow(const Value: Int64);
begin
  MoveColRow(FCol, Value, True, True);
end;

procedure TTHCustomGrid.SetCol(const Value: Integer);
begin
  MoveColRow(Value, FRow, True, True);
end;

procedure TTHCustomGrid.SetDefaultRowHeight(const Value: Integer);
begin
  if Value = FDefaultRowHeight then
    Exit;
  FDefaultRowHeight := Value;
  UpdateScrollBars;
  Invalidate;
end;

procedure TTHCustomGrid.SetDefaultColWidth(const Value: Integer);
begin
  if Value = FDefaultColWidth then
    Exit;
  FDefaultColWidth := Value;
  UpdateScrollBars;
  Invalidate;
end;

procedure TTHCustomGrid.SetScrollBars(const Value: TScrollStyle);
begin
  if Value = FScrollBars then
    Exit;
  FScrollBars := Value;
  UpdateScrollBars;
end;

procedure TTHCustomGrid.MoveTopLeft(ALeft: Integer; ATop: Int64);
var
  M: Int64;
  L: Integer;
begin
  M := MaxTopRow;
  if ATop > M then
    ATop := M;
  if ATop < FFixedRows then
    ATop := FFixedRows;
  L := MaxLeftCol;
  if ALeft > L then
    ALeft := L;
  if ALeft < FFixedCols then
    ALeft := FFixedCols;
  if (ALeft = FLeftCol) and (ATop = FTopRow) then
    Exit;
  FLeftCol := ALeft;
  FTopRow := ATop;
  UpdateScrollBars;
  Invalidate;
  TopLeftChanged;
end;

procedure TTHCustomGrid.TopLeftChanged;
begin
end;

function TTHCustomGrid.MeasureColumns: TTHCellLayout;
var
  i, LEnd: Integer;
begin
  LEnd := FixedWidth;
  Result.FixedEnd := LEnd;
  Result.AreaEnd := ClientWidth;
  Result.LastFull := FLeftCol;
  Result.LastFullEnd := LEnd;
  i := FLeftCol;
  while (i < FColCount) and (LEnd < Result.AreaEnd) do
  begin
    Inc(LEnd, GetColWidths(i));
    if LEnd <= Result.AreaEnd then
    begin
      Result.LastFull := i;
      Result.LastFullEnd := LEnd;
    end;
    Inc(i);
  end;
  Result.CellsEnd := Min(LEnd, Result.AreaEnd);
end;

// all rows have the same height: no loop over them
function TTHCustomGrid.MeasureRows: TTHCellLayout;
var
  LRoom: Integer;
  LRows, LFull: Int64;
begin
  Result.FixedEnd := FixedHeight;
  Result.AreaEnd := ClientHeight;
  LRows := 0;
  LFull := 0;
  LRoom := Result.AreaEnd - Result.FixedEnd;
  if (LRoom > 0) and (FDefaultRowHeight > 0) then
  begin
    LFull := Min(Int64(LRoom div FDefaultRowHeight), FRowCount - FTopRow);
    LRows := Min(Int64(Ceil(LRoom / FDefaultRowHeight)), FRowCount - FTopRow);
  end;
  Result.LastFull := FTopRow + Max(LFull - 1, 0);
  Result.LastFullEnd := Result.FixedEnd + LFull * FDefaultRowHeight;
  Result.CellsEnd := Min(Result.FixedEnd + LRows * FDefaultRowHeight, Result.AreaEnd);
end;

procedure TTHCustomGrid.CalcLayout(out AColumns, ARows: TTHCellLayout);
begin
  AColumns := MeasureColumns;
  ARows := MeasureRows;
end;

function TTHCustomGrid.GetVisibleColCount: Integer;
begin
  Result := MeasureColumns.LastFull - FLeftCol + 1;
end;

function TTHCustomGrid.CellRect(ACol: Longint; ARow: Int64): TRect;
var
  I, X, Y: Integer;
  Rows: Int64;
begin
  Result := Rect(0, 0, 0, 0);
  if (ACol < 0) or (ACol >= FColCount) or (ARow < 0) or (ARow >= FRowCount) then
    Exit;
  // horizontal
  if ACol < FFixedCols then
  begin
    X := 0;
    for I := 0 to ACol - 1 do
      Inc(X, GetColWidths(I));
  end
  else
  begin
    if ACol < FLeftCol then
      Exit;
    X := FixedWidth;
    for I := FLeftCol to ACol - 1 do
    begin
      Inc(X, GetColWidths(I));
      if X >= ClientWidth then
        Exit;
    end;
  end;
  // vertical
  if ARow < FFixedRows then
  begin
    Y := 0;
    for I := 0 to ARow - 1 do
      Inc(Y, GetRowHeights(I));
  end
  else
  begin
    if ARow < FTopRow then
      Exit;
    Rows := ARow - FTopRow;
    if Rows * FDefaultRowHeight >= ClientHeight then
      Exit;
    Y := FixedHeight + Integer(Rows) * FDefaultRowHeight;
    if Y >= ClientHeight then
      Exit;
  end;
  Result := Rect(X, Y, X + GetColWidths(ACol), Y + GetRowHeights(ARow));
  if Result.Right > ClientWidth then
    Result.Right := ClientWidth;
  if Result.Bottom > ClientHeight then
    Result.Bottom := ClientHeight;
end;

function TTHCustomGrid.ColumnAt(X: Integer): Integer;
var
  LEnd: Integer;
begin
  LEnd := 0;
  Result := 0;
  while Result < FColCount do
  begin
    // the columns in between are scrolled out
    if Result = FFixedCols then
      Result := FLeftCol;
    Inc(LEnd, GetColWidths(Result));
    if X < LEnd then
      Exit;
    Inc(Result);
  end;
  Result := -1;
end;

function TTHCustomGrid.RowAt(Y: Integer): Int64;
var
  LEnd: Integer;
begin
  LEnd := 0;
  Result := 0;
  while Result < FFixedRows do
  begin
    Inc(LEnd, GetRowHeights(Result));
    if Y < LEnd then
      Exit;
    Inc(Result);
  end;
  if (Y < 0) or (FDefaultRowHeight <= 0) then
    Exit(-1);
  Result := FTopRow + (Y - LEnd) div FDefaultRowHeight;
  if Result >= FRowCount then
    Result := -1;
end;

function TTHCustomGrid.MouseCoord(X, Y: Integer): TGridCoord;
begin
  Result.X := ColumnAt(X);
  Result.Y := RowAt(Y);
  if (Result.X < 0) or (Result.Y < 0) then
  begin
    Result.X := -1;
    Result.Y := -1;
  end;
end;

procedure TTHCustomGrid.InvalidateCell(ACol: Integer; ARow: Int64);
var
  R: TRect;
begin
  if not HandleAllocated then
    Exit;
  R := CellRect(ACol, ARow);
  if (R.Right > R.Left) and (R.Bottom > R.Top) then
    InvalidateRect(Handle, @R, False);
end;

function TTHCustomGrid.SelectCell(ACol: Longint; ARow: Int64): Boolean;
begin
  Result := True;
end;

procedure TTHCustomGrid.ClampInView(ACol: Integer; ARow: Int64);
var
  NewTop: Int64;
  NewLeft, W, Room: Integer;
begin
  if not HandleAllocated then
    Exit;
  NewTop := FTopRow;
  NewLeft := FLeftCol;
  if ARow >= FFixedRows then
  begin
    if ARow < FTopRow then
      NewTop := ARow
    else if ARow > MeasureRows.LastFull then
      NewTop := ARow - ScrollPageRows + 1;
  end;
  if ACol >= FFixedCols then
  begin
    if ACol < FLeftCol then
      NewLeft := ACol
    else if ACol > MeasureColumns.LastFull then
    begin
      // the leftmost column that still shows ACol fully
      Room := ClientWidth - FixedWidth;
      NewLeft := ACol;
      W := GetColWidths(ACol);
      while (NewLeft > FFixedCols) and (W + GetColWidths(NewLeft - 1) <= Room) do
      begin
        Dec(NewLeft);
        Inc(W, GetColWidths(NewLeft));
      end;
    end;
  end;
  MoveTopLeft(NewLeft, NewTop);
end;

procedure TTHCustomGrid.MoveColRow(ACol: Longint; ARow: Int64; MoveAnchor,
  Show: Boolean);
var
  OldCol: Integer;
  OldRow: Int64;
begin
  if ACol >= FColCount then
    ACol := FColCount - 1;
  if ACol < 0 then
    ACol := 0;
  if ARow >= FRowCount then
    ARow := FRowCount - 1;
  if ARow < 0 then
    ARow := 0;
  if SelectCell(ACol, ARow) then
  begin
    OldCol := FCol;
    OldRow := FRow;
    FCol := ACol;
    FRow := ARow;
    if Show then
      ClampInView(ACol, ARow);
    InvalidateCell(OldCol, OldRow);
    InvalidateCell(ACol, ARow);
  end;
end;

function TTHCustomGrid.StillSelecting: Boolean;
begin
  Result := (FGridState = gsSelecting) and HandleAllocated;
  if Result and (GetCapture <> Handle) then
  begin
    KillTimer(Handle, SELECT_TIMER);
    FGridState := gsNormal;
    Result := False;
  end;
end;

function TTHCustomGrid.GetMouse(out P: TPoint): Boolean;
begin
  P := Default(TPoint);
  Result := Windows.GetCursorPos(P);
  if Result then
    P := ScreenToClient(P);
end;

procedure TTHCustomGrid.TimedScroll;

  // one cell towards the mouse
  function NextCell(APosition: Integer; const ALayout: TTHCellLayout;
    ACurrent, AFirst, ACount: Int64): Int64;
  begin
    Result := ACurrent;
    if APosition < ALayout.FixedEnd then
      Result := Max(ACurrent - 1, AFirst)
    else if APosition >= ALayout.LastFullEnd then
      Result := Min(ACurrent + 1, ACount - 1);
  end;

var
  LMouse: TPoint;
  LColumns, LRows: TTHCellLayout;
  LCol, LRow: Int64;
begin
  if not StillSelecting or not GetMouse(LMouse) then
    Exit;
  CalcLayout(LColumns, LRows);
  LCol := NextCell(LMouse.X, LColumns, FCol, FFixedCols, FColCount);
  LRow := NextCell(LMouse.Y, LRows, FRow, FFixedRows, FRowCount);
  if (LCol <> FCol) or (LRow <> FRow) then
    MoveColRow(LCol, LRow, False, True);
end;

procedure TTHCustomGrid.MouseDown(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  Hit: TGridCoord;
begin
  if not (csDesigning in ComponentState) and
    (CanFocus or (GetParentForm(Self) = nil)) then
    SetFocus;
  if (Button = mbLeft) and (ssDouble in Shift) then
    DblClick
  else if Button = mbLeft then
  begin
    Hit := MouseCoord(X, Y);
    if (Hit.X >= FFixedCols) and (Hit.Y >= FFixedRows) then
    begin
      FGridState := gsSelecting;
      if HandleAllocated then
        SetTimer(Handle, SELECT_TIMER, 60, nil);
      MoveColRow(Hit.X, Hit.Y, True, True);
    end;
  end;
  inherited MouseDown(Button, Shift, X, Y);
end;

procedure TTHCustomGrid.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Hit: TGridCoord;
  Columns, Rows: TTHCellLayout;
begin
  if FGridState = gsSelecting then
  begin
    Hit := MouseCoord(X, Y);
    CalcLayout(Columns, Rows);
    if (Hit.X >= FFixedCols) and (Hit.Y >= FFixedRows) and
      (Hit.X <= Columns.LastFull + 1) and (Hit.Y <= Rows.LastFull + 1) and
      ((Hit.X <> FCol) or (Hit.Y <> FRow)) then
      MoveColRow(Hit.X, Hit.Y, True, True);
  end;
  inherited MouseMove(Shift, X, Y);
end;

procedure TTHCustomGrid.MouseUp(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  try
    if FGridState = gsSelecting then
    begin
      MouseMove(Shift, X, Y);
      if HandleAllocated then
        KillTimer(Handle, SELECT_TIMER);
      Click;
    end;
  finally
    FGridState := gsNormal;
  end;
  inherited MouseUp(Button, Shift, X, Y);
end;

procedure TTHCustomGrid.UpdateScrollBars;
var
  SI: TScrollInfo;
  Rows, Page, Range: Int64;
  Last: Int64;
  ShowV, ShowH: Boolean;
begin
  if not HandleAllocated or FUpdatingScrollBars then
    Exit;
  FUpdatingScrollBars := True;
  try
    // vertical, in rows (divided beyond SCROLL_LIMIT)
    Rows := FRowCount - FFixedRows;
    Page := ScrollPageRows;
    ShowV := (FScrollBars in [ssVertical, ssBoth]) and (Rows > Page);
    FScrollDiv := 1;
    if Rows > SCROLL_LIMIT then
      FScrollDiv := (Rows + SCROLL_LIMIT - 1) div SCROLL_LIMIT;
    ShowScrollBar(Handle, SB_VERT, ShowV);
    if ShowV then
    begin
      FillChar(SI, SizeOf(SI), 0);
      SI.cbSize := SizeOf(SI);
      SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
      SI.nMin := 0;
      SI.nMax := Integer((Rows - 1) div FScrollDiv);
      Range := Page div FScrollDiv;
      if Range < 1 then
        Range := 1;
      SI.nPage := Cardinal(Range);
      if FTopRow >= MaxTopRow then
        SI.nPos := SI.nMax
      else
        SI.nPos := Integer((FTopRow - FFixedRows) div FScrollDiv);
      SetScrollInfo(Handle, SB_VERT, SI, True);
    end;
    // horizontal, in columns
    Last := MeasureColumns.LastFull;
    ShowH := (FScrollBars in [ssHorizontal, ssBoth]) and
      ((FLeftCol > FFixedCols) or (Last < FColCount - 1));
    ShowScrollBar(Handle, SB_HORZ, ShowH);
    if ShowH then
    begin
      FillChar(SI, SizeOf(SI), 0);
      SI.cbSize := SizeOf(SI);
      SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
      SI.nMin := FFixedCols;
      SI.nMax := FColCount - 1;
      SI.nPage := Cardinal(Last - FLeftCol + 1);
      SI.nPos := FLeftCol;
      SetScrollInfo(Handle, SB_HORZ, SI, True);
    end;
  finally
    FUpdatingScrollBars := False;
  end;
end;

procedure TTHCustomGrid.WMVScroll(var Msg: TWMVScroll);
var
  SI: TScrollInfo;
  NewTop: Int64;
  Page: Integer;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_ALL;
  GetScrollInfo(Handle, SB_VERT, SI);
  Page := ScrollPageRows - 1;
  if Page < 1 then
    Page := 1;
  NewTop := FTopRow;
  case Msg.ScrollCode of
    SB_LINEUP: Dec(NewTop);
    SB_LINEDOWN: Inc(NewTop);
    SB_PAGEUP: Dec(NewTop, Page);
    SB_PAGEDOWN: Inc(NewTop, Page);
    SB_THUMBTRACK, SB_THUMBPOSITION:
      if SI.nTrackPos >= SI.nMax - Integer(SI.nPage) + 1 then
        NewTop := MaxTopRow
      else
        NewTop := FFixedRows + Int64(SI.nTrackPos) * FScrollDiv;
    SB_TOP: NewTop := FFixedRows;
    SB_BOTTOM: NewTop := MaxTopRow;
  end;
  MoveTopLeft(FLeftCol, NewTop);
  Msg.Result := 0;
end;

procedure TTHCustomGrid.WMHScroll(var Msg: TWMHScroll);
var
  SI: TScrollInfo;
  NewLeft, Page: Integer;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_ALL;
  GetScrollInfo(Handle, SB_HORZ, SI);
  Page := VisibleColCount - 1;
  if Page < 1 then
    Page := 1;
  NewLeft := FLeftCol;
  case Msg.ScrollCode of
    SB_LINELEFT: Dec(NewLeft);
    SB_LINERIGHT: Inc(NewLeft);
    SB_PAGELEFT: Dec(NewLeft, Page);
    SB_PAGERIGHT: Inc(NewLeft, Page);
    SB_THUMBTRACK, SB_THUMBPOSITION: NewLeft := SI.nTrackPos;
    SB_LEFT: NewLeft := FFixedCols;
    SB_RIGHT: NewLeft := MaxLeftCol;
  end;
  MoveTopLeft(NewLeft, FTopRow);
  Msg.Result := 0;
end;

procedure TTHCustomGrid.WMEraseBkgnd(var Msg: TLMEraseBkgnd);
begin
  // the descendant paints the whole client area
  Msg.Result := 1;
end;

procedure TTHCustomGrid.CreateWnd;
begin
  inherited CreateWnd;
  UpdateScrollBars;
end;

procedure TTHCustomGrid.Resize;
begin
  inherited Resize;
  // a larger area may show rows or columns before TopRow/LeftCol
  if (FTopRow > MaxTopRow) or (FLeftCol > MaxLeftCol) then
    MoveTopLeft(FLeftCol, FTopRow)
  else
    UpdateScrollBars;
end;

end.
