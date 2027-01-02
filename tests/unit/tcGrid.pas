(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the grid below the hex editor: scrolling, also with more rows than a windows
  scroll bar can count, cells and positions, selecting with the mouse. the
  grid lies on a form that is never shown }
unit tcGrid;

{$mode delphi}

interface

uses
  Windows, Messages, SysUtils, Classes, Forms, Controls, StdCtrls, fpcunit, testregistry,
  THCustomGrid;

type
  TTestGridControl = class(TTHCustomGrid)
  protected
    procedure WMTimer(var Msg: TMessage); message WM_TIMER;
    function GetMouse(out P: TPoint): Boolean; override;
  public
    Mouse: TPoint;
    // the form is not shown: a click must not set the focus
    function CanFocus: Boolean; override;
  end;

  TTestGrid = class(TTestCase)
  private
    FForm: TForm;
    FGrid: TTestGridControl;
    procedure Rows(Count: Int64);
    function ScrollInfo: TScrollInfo;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ScrollCodes;
    procedure ScrollHugeRows;
    procedure RowIntoView;
    procedure CellsAndPositions;
    procedure FewerRows;
    procedure MouseSelects;
    procedure LostMouseEndsSelecting;
    procedure Layout;
    procedure DraggingOutside;
  end;

implementation

const
  ROW_H = 20;
  PAGE = 10; // rows below the fixed one

procedure TTestGridControl.WMTimer(var Msg: TMessage);
begin
  TimedScroll;
end;

function TTestGridControl.GetMouse(out P: TPoint): Boolean;
begin
  P := Mouse;
  Result := True;
end;

function TTestGridControl.CanFocus: Boolean;
begin
  Result := False;
end;

procedure TTestGrid.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FGrid := TTestGridControl.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.ScrollBars := ssVertical;
  FGrid.DefaultRowHeight := ROW_H;
  FGrid.DefaultColWidth := 30;
  FGrid.HandleNeeded;
  FGrid.SetBounds(0, 0, 400, (PAGE + 1) * ROW_H);
end;

procedure TTestGrid.TearDown;
begin
  if GetCapture <> 0 then
    ReleaseCapture;
  FGrid := nil;
  FreeAndNil(FForm);
end;

procedure TTestGrid.Rows(Count: Int64);
begin
  FGrid.RowCount := Count + 1; // with the fixed one
  AssertEquals('page', PAGE, FGrid.ScrollPageRows);
end;

function TTestGrid.ScrollInfo: TScrollInfo;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.cbSize := SizeOf(Result);
  Result.fMask := SIF_ALL;
  AssertTrue('scroll bar', GetScrollInfo(FGrid.Handle, SB_VERT, Result));
end;

procedure TTestGrid.ScrollCodes;

  procedure Scroll(Code: Integer; Expected: Int64);
  begin
    SendMessage(FGrid.Handle, WM_VSCROLL, Code, 0);
    AssertEquals('code ' + IntToStr(Code), Expected, FGrid.TopRow);
  end;

begin
  Rows(100);
  Scroll(SB_LINEUP, 1);
  Scroll(SB_LINEDOWN, 2);
  Scroll(SB_PAGEDOWN, 11);
  Scroll(SB_PAGEUP, 2);
  Scroll(SB_BOTTOM, 91);
  Scroll(SB_LINEDOWN, 91);
  Scroll(SB_PAGEDOWN, 91);
  Scroll(SB_TOP, 1);
  Scroll(SB_PAGEUP, 1);
end;

procedure TTestGrid.ScrollHugeRows;
const
  HUGE_ROWS = Int64(1) shl 36;
var
  SI: TScrollInfo;
begin
  Rows(HUGE_ROWS);
  SI := ScrollInfo;
  AssertTrue('range fits', (SI.nMax > 0) and (SI.nMax < 1 shl 30));
  AssertEquals('at the start', 0, SI.nPos);
  FGrid.TopRow := High(Int64);
  AssertEquals('last page', HUGE_ROWS - PAGE + 1, FGrid.TopRow);
  SI := ScrollInfo;
  AssertEquals('thumb at the end', SI.nMax - Integer(SI.nPage) + 1, SI.nPos);
  SendMessage(FGrid.Handle, WM_VSCROLL, SB_LINEUP, 0);
  AssertEquals('one line', HUGE_ROWS - PAGE, FGrid.TopRow);
  FGrid.TopRow := HUGE_ROWS div 2;
  SI := ScrollInfo;
  AssertTrue('thumb in the middle', Abs(SI.nPos - SI.nMax div 2) <= 1);
  AssertEquals('cell', ROW_H * 3, FGrid.CellRect(1, FGrid.TopRow + 2).Top);
  AssertEquals('position', HUGE_ROWS div 2 + 2, FGrid.MouseCoord(35, ROW_H * 3 + 1).Y);
end;

procedure TTestGrid.RowIntoView;
begin
  Rows(100);
  FGrid.Row := 10;
  AssertEquals('visible', 1, FGrid.TopRow);
  FGrid.Row := 11;
  AssertEquals('one down', 2, FGrid.TopRow);
  FGrid.Row := 100;
  AssertEquals('last', 91, FGrid.TopRow);
  FGrid.Row := 50;
  AssertEquals('up', 50, FGrid.TopRow);
  FGrid.Row := 1000;
  AssertEquals('limited', 100, FGrid.Row);
end;

procedure TTestGrid.CellsAndPositions;
var
  c: Integer;
  r: Int64;
begin
  Rows(100);
  FGrid.TopRow := 40;
  for c := 0 to FGrid.ColCount - 1 do
    for r := 40 to 49 do
      with FGrid.CellRect(c, r) do
      begin
        AssertEquals('column', c, FGrid.MouseCoord(Left, Top).X);
        AssertEquals('row', r, FGrid.MouseCoord(Right - 1, Bottom - 1).Y);
      end;
  AssertEquals('scrolled out', 0, FGrid.CellRect(1, 39).Bottom);
  AssertEquals('behind the columns', -1, FGrid.MouseCoord(399, 30).X);
end;

procedure TTestGrid.FewerRows;
begin
  Rows(100);
  FGrid.Row := 100;
  Rows(30);
  AssertEquals('row', 30, FGrid.Row);
  AssertEquals('top', 21, FGrid.TopRow);
  Rows(3);
  AssertEquals('all visible', 1, FGrid.TopRow);
  AssertEquals('last row', 3, FGrid.Row);
end;

procedure TTestGrid.MouseSelects;
begin
  Rows(100);
  SendMessage(FGrid.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(35, ROW_H * 2 + 1));
  AssertTrue('selecting', FGrid.StillSelecting);
  AssertEquals('row', 2, FGrid.Row);
  SendMessage(FGrid.Handle, WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(65, ROW_H * 5 + 1));
  AssertEquals('dragged row', 5, FGrid.Row);
  AssertEquals('dragged column', 2, FGrid.Col);
  SendMessage(FGrid.Handle, WM_LBUTTONUP, 0, MakeLParam(65, ROW_H * 5 + 1));
  AssertFalse('ended', FGrid.StillSelecting);
  SendMessage(FGrid.Handle, WM_MOUSEMOVE, 0, MakeLParam(35, ROW_H + 1));
  AssertEquals('stays', 5, FGrid.Row);
end;

procedure TTestGrid.LostMouseEndsSelecting;
begin
  Rows(100);
  FGrid.Mouse := Point(35, ROW_H * 2 + 1);
  SendMessage(FGrid.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(35, ROW_H * 2 + 1));
  SendMessage(FGrid.Handle, WM_TIMER, 1, 0);
  AssertTrue('selecting', FGrid.StillSelecting);
  // a dialog or another window takes the mouse: no button up arrives
  ReleaseCapture;
  SendMessage(FGrid.Handle, WM_TIMER, 1, 0);
  SendMessage(FGrid.Handle, WM_MOUSEMOVE, 0, MakeLParam(65, ROW_H * 5 + 1));
  AssertEquals('row stays', 2, FGrid.Row);
end;

procedure TTestGrid.Layout;
var
  C, R: TTHCellLayout;
begin
  Rows(100);
  FGrid.ColCount := 20;
  FGrid.TopRow := 40;
  FGrid.LeftCol := 3;
  // half a row and a third of a column more
  FGrid.SetBounds(0, 0, 220, (PAGE + 1) * ROW_H + ROW_H div 2);
  FGrid.CalcLayout(C, R);
  AssertEquals('area', FGrid.ClientWidth, C.AreaEnd);
  AssertEquals('fixed column', 30, C.FixedEnd);
  AssertEquals('last full column', 3 + (C.AreaEnd - 30) div 30 - 1, C.LastFull);
  AssertEquals('its end', 30 + (C.AreaEnd - 30) div 30 * 30, C.LastFullEnd);
  AssertEquals('columns to the edge', C.AreaEnd, C.CellsEnd);
  AssertEquals('fixed row', ROW_H, R.FixedEnd);
  AssertEquals('last full row', 49, R.LastFull);
  AssertEquals('its end', (PAGE + 1) * ROW_H, R.LastFullEnd);
  AssertEquals('rows to the edge', R.AreaEnd, R.CellsEnd);
  // fewer rows than fit
  Rows(3);
  FGrid.CalcLayout(C, R);
  AssertEquals('last row', 3, R.LastFull);
  AssertEquals('end of the rows', 4 * ROW_H, R.LastFullEnd);
  AssertEquals('nothing behind', 4 * ROW_H, R.CellsEnd);
  // not even one row
  FGrid.Height := ROW_H div 2;
  FGrid.CalcLayout(C, R);
  AssertEquals('no row', ROW_H, R.LastFullEnd);
  AssertEquals('at least the first', FGrid.TopRow, R.LastFull);
end;

// the mouse outside of the cells: the timer moves on, one cell each time
procedure TTestGrid.DraggingOutside;

  procedure Tick(X, Y, ACol: Integer; ARow: Int64);
  begin
    FGrid.Mouse := Point(X, Y);
    SendMessage(FGrid.Handle, WM_TIMER, 1, 0);
    AssertEquals('column', ACol, FGrid.Col);
    AssertEquals('row', ARow, FGrid.Row);
  end;

begin
  Rows(12);
  SendMessage(FGrid.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(65, ROW_H * 10 + 1));
  Tick(65, ROW_H * 10 + 1, 2, 10);
  Tick(65, 5000, 2, 11);
  AssertEquals('scrolled', 2, FGrid.TopRow);
  Tick(5000, 5000, 3, 12);
  Tick(5000, 5000, 4, 12);
  Tick(5000, 5000, 4, 12);
  Tick(-9, -9, 3, 11);
  Tick(-9, 100, 2, 11);
  Tick(-9, 100, 1, 11);
  Tick(-9, 100, 1, 11);
end;

initialization
  RegisterTest(TTestGrid);

end.
