(*
  Tiny Hexer - snapping of the windows with shift held
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uWindowSnap;

(* snapping of the windows with shift held, for the forms of the program
   (uMTHForm).

   a window moved with shift held is put next to another window when one of
   its edges comes near the opposite edge of the other one (SNAP_TOLERANCE),
   with the visible frames (see uVisibleFrame). only outside next to each
   other, there is no edge-to-edge alignment. the other windows come from an
   enumeration (the visible top level forms). uses only the windows unit and uVisibleFrame, no lcl. *)

{$mode delphi}

interface

uses
  Windows, Types; // Types last: the windows unit of fpc has a type RECT

const
  SNAP_TOLERANCE = 8;

type
  { the next form, Index starts with 0: False at the end; Wnd 0 is no window to snap to }
  TEnumFormWindowsFunc = function(var Index: Integer; var Wnd: HWND;
    var Bounds: TRect): Boolean;

{ one other window: moves the top-left (AX, AY) of the visible frame AStart
  (the requested position) so that it lies next to AOther. the edges of
  AStart are tested, not those at (AX, AY). Y first (my top to its bottom,
  else my bottom to its top), then X (my left to its right, else my right to
  its left). the number of axes snapped (0..2) }
function SnapToRect(const AStart, AOther: TRect; ATolerance: Integer;
  var AX, AY: Integer): Integer;

{ the same over a list: a later window overrides an earlier one, the search
  ends at a window that snapped both axes. the new top-left of AStart }
function SnapRect(const AStart: TRect; const AOthers: array of TRect;
  ATolerance: Integer = SNAP_TOLERANCE): TPoint;

{ a window that can be snapped to (and that the main window takes along):
  a visible top level window. not 0, hidden or WS_CHILD (docked forms, a
  form in the frame of the program) }
function IsSnapTarget(Wnd: HWND): Boolean;

{ in WM_WINDOWPOSCHANGING of AWnd: X, Y, CX, CY of its WINDOWPOS. snaps only
  a pure move (CX, CY the outer size of the window, X or Y not 0) of a top
  level window, to the windows AEnum lists (IsSnapTarget, not AWnd). True
  when an axis snapped }
function SnapWindowPos(AWnd: HWND; var X, Y: Integer; CX, CY: Integer;
  AEnum: TEnumFormWindowsFunc): Boolean;

{ shift is held: the windows snap }
function SnapKeyDown: Boolean;

implementation

uses
  uVisibleFrame;

function SnapToRect(const AStart, AOther: TRect; ATolerance: Integer;
  var AX, AY: Integer): Integer;
var
  vw, vh: Integer;
  Dummy: TRect;
  rt: array[0..7] of TRect;
begin
  Result := 0;
  vw := AStart.Right - AStart.Left;
  vh := AStart.Bottom - AStart.Top;
  // the 1-pixel edges of my window: left, right, top, bottom
  with AStart do
  begin
    rt[0] := Rect(Left, Top, Left + 1, Bottom);
    rt[1] := Rect(Right - 1, Top, Right, Bottom);
    rt[2] := Rect(Left, Top, Right, Top + 1);
    rt[3] := Rect(Left, Bottom - 1, Right, Bottom);
  end;
  // the edges of the other one, as wide as the tolerance (half open: one
  // pixel more on one side than on the other)
  with AOther do
  begin
    rt[4] := Rect(Left - ATolerance, Top - ATolerance, Left + ATolerance, Bottom + ATolerance);
    rt[5] := Rect(Right - ATolerance, Top - ATolerance, Right + ATolerance, Bottom + ATolerance);
    rt[6] := Rect(Left - ATolerance, Top - ATolerance, Right + ATolerance, Top + ATolerance);
    rt[7] := Rect(Left - ATolerance, Bottom - ATolerance, Right + ATolerance, Bottom + ATolerance);
  end;
  if IntersectRect(Dummy, rt[7], rt[2]) then
  begin
    AY := AOther.Bottom;
    Inc(Result);
  end
  else if IntersectRect(Dummy, rt[6], rt[3]) then
  begin
    AY := AOther.Top - vh;
    Inc(Result);
  end;
  if IntersectRect(Dummy, rt[5], rt[0]) then
  begin
    AX := AOther.Right;
    Inc(Result);
  end
  else if IntersectRect(Dummy, rt[4], rt[1]) then
  begin
    AX := AOther.Left - vw;
    Inc(Result);
  end;
end;

function SnapRect(const AStart: TRect; const AOthers: array of TRect;
  ATolerance: Integer): TPoint;
var
  i: Integer;
begin
  Result := AStart.TopLeft;
  for i := 0 to High(AOthers) do
    if SnapToRect(AStart, AOthers[i], ATolerance, Result.X, Result.Y) > 1 then
      Break;
end;

function IsSnapTarget(Wnd: HWND): Boolean;
begin
  Result := (Wnd <> 0) and IsWindowVisible(Wnd) and
    (GetWindowLong(Wnd, GWL_STYLE) and WS_CHILD = 0);
end;

function SnapWindowPos(AWnd: HWND; var X, Y: Integer; CX, CY: Integer;
  AEnum: TEnumFormWindowsFunc): Boolean;
var
  WR, B, V, R, Dummy: TRect;
  Index: Integer;
  Wnd: HWND;
  VX, VY: Integer;
begin
  Result := False;
  if (AWnd = 0) or not Assigned(AEnum) or ((X = 0) and (Y = 0)) or
    (GetWindowLong(AWnd, GWL_STYLE) and WS_CHILD <> 0) or not GetWindowRect(AWnd, WR) or
    (CX <> WR.Right - WR.Left) or (CY <> WR.Bottom - WR.Top) then
    Exit;
  // the visible frame of the new position
  GetInvisibleBorder(AWnd, B);
  V := Rect(X + B.Left, Y + B.Top, X + CX - B.Right, Y + CY - B.Bottom);
  VX := V.Left;
  VY := V.Top;
  Index := 0;
  while AEnum(Index, Wnd, Dummy) do
    if (Wnd <> AWnd) and IsSnapTarget(Wnd) and GetVisibleWindowRect(Wnd, R) then
    begin
      case SnapToRect(V, R, SNAP_TOLERANCE, VX, VY) of
        0: ;
        1: Result := True;
      else
        Result := True;
        Break;
      end;
    end;
  X := VX - B.Left;
  Y := VY - B.Top;
end;

function SnapKeyDown: Boolean;
begin
  Result := GetAsyncKeyState(VK_SHIFT) and not 1 <> 0;
end;

end.
