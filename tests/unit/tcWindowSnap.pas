(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ snapping of the windows with shift held (uWindowSnap): the rectangle part
  gives the same as the former copy in uMTHForm, which is kept
  here as it was. no window is shown }
unit tcWindowSnap;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Forms, Controls, fpcunit, testregistry, uWindowSnap, uMTHForm;

type
  TTestWindowSnap = class(TTestCase)
  published
    procedure RightToLeft;
    procedure LeftToRight;
    procedure BottomToTop;
    procedure TopToBottom;
    procedure NeedsOverlap;
    procedure CornerStops;
    procedure LaterWins;
    procedure AxesFromTwo;
    procedure StripsFromStart;
    procedure NoTolerance;
    procedure SameAsOldCopy;
    procedure AxesCounted;
    procedure NoTargets;
    procedure HiddenFormNotListed;
    procedure VisibleFormListedWithBounds;
    procedure ParentedFormNotListed;
  end;

implementation

{ --- the old copy, as it was in TMTHForm.WMWindowPosChanging ------------- }

{ V: the visible frame of the requested position, Others: the visible frames
  of the other windows; the new top-left of the visible frame }
function OldSnap(const V: TRect; const Others: array of TRect; T: Integer): TPoint;
var
  j, k: Integer;
  r, r1: TRect;
  rt: array[0..7] of TRect;
  vx, vy, vw, vh: Integer;
begin
  vx := V.Left;
  vy := V.Top;
  vw := V.Right - V.Left;
  vh := V.Bottom - V.Top;
  rt[0] := Rect(vx,vy,vx+1,vy+vh);
  rt[1] := Rect(vx+vw-1,vy,vx+vw,vy+vh);
  rt[2] := Rect(vx,vy,vx+vw,vy+1);
  rt[3] := Rect(vx,vy+vh-1,vx+vw,vy+vh);
  for k := 0 to High(Others) do
  begin
    j := 0;
    r := Others[k];
    with r do
    begin
      rt[4] := Rect(Left-T, Top-T, Left+T, Bottom+T);
      rt[5] := Rect(Right-T, Top-T, Right+T, Bottom+T);
      rt[6] := Rect(Left-T, Top-T, Right+T, Top+T);
      rt[7] := Rect(Left-T, Bottom-T, Right+T, Bottom+T);
    end;
    if InterSectRect(r1, rt[7], rt[2]) then
      begin vy := r.Bottom; inc(j); end
    else
      if InterSectRect(r1, rt[6], rt[3]) then
        begin vy := r.Top - vh; inc(j); end;
    if InterSectRect(r1, rt[5], rt[0]) then
      begin vx := r.Right; inc(j); end
    else
      if InterSectRect(r1, rt[4], rt[1]) then
        begin vx := r.Left - vw; inc(j); end;
    if j > 1 then
      Break;
  end;
  Result := Point(vx, vy);
end;

const
  OTHER: TRect = (Left: 100; Top: 100; Right: 300; Bottom: 300);

{ a window of 100 x 100 at (X, Y) }
function Box(X, Y: Integer): TRect;
begin
  Result := Rect(X, Y, X + 100, Y + 100);
end;

procedure CheckSnap(const Msg: string; const V: TRect; const Others: array of TRect;
  T, EX, EY: Integer);
var
  P: TPoint;
begin
  P := OldSnap(V, Others, T);
  if (P.X <> EX) or (P.Y <> EY) then
    raise EAssertionFailedError.CreateFmt('%s (old): (%d, %d) instead of (%d, %d)',
      [Msg, P.X, P.Y, EX, EY]);
  P := SnapRect(V, Others, T);
  if (P.X <> EX) or (P.Y <> EY) then
    raise EAssertionFailedError.CreateFmt('%s: (%d, %d) instead of (%d, %d)',
      [Msg, P.X, P.Y, EX, EY]);
end;

{ my right edge E snaps to the left edge L of the other one for E in
  L-7 .. L+8 (the strips are half open) }
procedure TTestWindowSnap.RightToLeft;
var
  E: Integer;
begin
  for E := 93 to 108 do
    CheckSnap('right ' + IntToStr(E), Box(E - 100, 150), [OTHER], 8, 0, 150);
  CheckSnap('right 92', Box(-8, 150), [OTHER], 8, -8, 150);
  CheckSnap('right 109', Box(9, 150), [OTHER], 8, 9, 150);
end;

{ my left edge to the right edge R: R-8 .. R+7 }
procedure TTestWindowSnap.LeftToRight;
var
  E: Integer;
begin
  for E := 292 to 307 do
    CheckSnap('left ' + IntToStr(E), Box(E, 150), [OTHER], 8, 300, 150);
  CheckSnap('left 291', Box(291, 150), [OTHER], 8, 291, 150);
  CheckSnap('left 308', Box(308, 150), [OTHER], 8, 308, 150);
end;

procedure TTestWindowSnap.BottomToTop;
var
  E: Integer;
begin
  for E := 93 to 108 do
    CheckSnap('bottom ' + IntToStr(E), Box(150, E - 100), [OTHER], 8, 150, 0);
  CheckSnap('bottom 92', Box(150, -8), [OTHER], 8, 150, -8);
  CheckSnap('bottom 109', Box(150, 9), [OTHER], 8, 150, 9);
end;

procedure TTestWindowSnap.TopToBottom;
var
  E: Integer;
begin
  for E := 292 to 307 do
    CheckSnap('top ' + IntToStr(E), Box(150, E), [OTHER], 8, 150, 300);
  CheckSnap('top 291', Box(150, 291), [OTHER], 8, 150, 291);
  CheckSnap('top 308', Box(150, 308), [OTHER], 8, 150, 308);
end;

{ beside each other only where they overlap on the other axis (with the
  tolerance): bottom at 92 (Top - 8) is too far up, at 93 it is a corner }
procedure TTestWindowSnap.NeedsOverlap;
begin
  CheckSnap('above', Box(0, -8), [OTHER], 8, 0, -8);
  CheckSnap('corner', Box(0, -7), [OTHER], 8, 0, 0);
  CheckSnap('right of, below', Box(300, 308), [OTHER], 8, 300, 308);
end;

{ a window that snaps both axes ends the search: a closer one later is not
  asked any more }
procedure TTestWindowSnap.CornerStops;
begin
  CheckSnap('corner first', Box(3, 3), [Rect(100, 100, 300, 300), Rect(0, 104, 50, 200)],
    8, 0, 0);
end;

{ else a later window overrides the earlier one }
procedure TTestWindowSnap.LaterWins;
begin
  CheckSnap('corner last', Box(3, 3), [Rect(0, 104, 50, 200), Rect(100, 100, 300, 300)],
    8, 0, 0);
  CheckSnap('y only', Box(3, 3), [Rect(0, 104, 50, 200)], 8, 3, 4);
  // x from the first, then x again from the second
  CheckSnap('x twice', Box(195, 500), [Rect(300, 400, 400, 700), Rect(302, 400, 400, 700)],
    8, 202, 500);
end;

{ one window gives x, another one y }
procedure TTestWindowSnap.AxesFromTwo;
begin
  CheckSnap('x and y', Box(195, 150), [Rect(300, 0, 400, 400), Rect(250, 255, 500, 400)],
    8, 200, 155);
end;

{ the strips of the moving window come from the requested position, not
  from the one after a snap: at x 100 (after the first window) the second
  one would neither overlap nor be near, from x 95 it gives both axes }
procedure TTestWindowSnap.StripsFromStart;
begin
  CheckSnap('start strips', Box(95, 150), [Rect(200, 0, 300, 400), Rect(0, 255, 90, 400)],
    8, 90, 155);
end;

{ tolerance 0: the strips of the other window are empty, nothing snaps,
  also not right beside it }
procedure TTestWindowSnap.NoTolerance;
begin
  CheckSnap('beside', Box(0, 150), [OTHER], 0, 0, 150);
  CheckSnap('one off', Box(1, 150), [OTHER], 0, 1, 150);
  CheckSnap('over', Box(150, 150), [OTHER], 0, 150, 150);
end;

{ every place of a window of 100 x 60 around two others gives the same as
  the old copy }
procedure TTestWindowSnap.SameAsOldCopy;
const
  OTHERS: array[0..1] of TRect = (
    (Left: 100; Top: 100; Right: 300; Bottom: 300),
    (Left: 300; Top: 40; Right: 420; Bottom: 110));
var
  X, Y, T: Integer;
  V: TRect;
  A, B: TPoint;
begin
  for T in [0, 1, 8] do
    for Y := -80 to 340 do
      for X := -20 to 440 do
      begin
        V := Rect(X, Y, X + 100, Y + 60);
        A := OldSnap(V, OTHERS, T);
        B := SnapRect(V, OTHERS, T);
        if (A.X <> B.X) or (A.Y <> B.Y) then
          raise EAssertionFailedError.CreateFmt('(%d, %d) T %d: (%d, %d) instead of (%d, %d)',
            [X, Y, T, B.X, B.Y, A.X, A.Y]);
      end;
end;

procedure TTestWindowSnap.AxesCounted;
var
  X, Y: Integer;
begin
  X := 1; Y := 2;
  AssertEquals('none', 0, SnapToRect(Box(500, 500), OTHER, 8, X, Y));
  AssertEquals('none x', 1, X);
  AssertEquals('none y', 2, Y);
  AssertEquals('x', 1, SnapToRect(Box(3, 150), OTHER, 8, X, Y));
  AssertEquals('x x', 0, X);
  AssertEquals('x y', 2, Y);
  X := 3; Y := 3;
  AssertEquals('both', 2, SnapToRect(Box(3, 3), OTHER, 8, X, Y));
  AssertEquals('both x', 0, X);
  AssertEquals('both y', 0, Y);
end;

{ no window to snap to: 0, a hidden form with a handle, a child window (of
  a hidden parent: nothing is shown) }
procedure TTestWindowSnap.NoTargets;
var
  F: TForm;
  Child: HWND;
begin
  AssertFalse('0', IsSnapTarget(0));
  F := TForm.CreateNew(nil);
  try
    F.HandleNeeded;
    AssertFalse('hidden form', IsSnapTarget(F.Handle));
    Child := CreateWindowEx(0, 'STATIC', nil, WS_CHILD or WS_VISIBLE, 0, 0, 10, 10,
      F.Handle, 0, HInstance, nil);
    try
      AssertTrue('child made', Child <> 0);
      AssertFalse('child', IsSnapTarget(Child));
    finally
      DestroyWindow(Child);
    end;
  finally
    F.Free;
  end;
end;

{ the forms of the program the others snap to: a hidden one is not listed }
procedure TTestWindowSnap.HiddenFormNotListed;
var
  F: TForm;
  Data: Integer;
  Wnd: HWND;
  R: TRect;
begin
  F := TForm.CreateNew(nil);
  try
    F.HandleNeeded;
    Data := 0;
    Wnd := 0;
    while EnumFormWindows(Data, Wnd, R) do
      AssertTrue('hidden form listed', Wnd <> F.Handle);
  finally
    F.Free;
  end;
end;

{ an off-screen form not shown in the task bar, nothing to see }
function NewOffscreenForm: TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.Position := poDesigned;
  Result.BorderStyle := bsNone;
  Result.SetBounds(-3000, -3000, 300, 200);
  Result.ShowInTaskBar := stNever;
end;

{ true if EnumFormWindows lists W; R: its bounds then }
function Listed(W: HWND; out R: TRect): Boolean;
var
  Data: Integer;
  Wnd: HWND;
  B: TRect;
begin
  Result := False;
  Data := 0;
  Wnd := 0;
  while EnumFormWindows(Data, Wnd, B) do
    if Wnd = W then
    begin
      R := B;
      Result := True;
    end;
end;

{ a shown form is listed, with its window rectangle }
procedure TTestWindowSnap.VisibleFormListedWithBounds;
var
  F: TForm;
  R, WR: TRect;
begin
  F := NewOffscreenForm;
  try
    F.Visible := True;
    AssertTrue('listed', Listed(F.Handle, R));
    GetWindowRect(F.Handle, WR);
    AssertTrue('bounds', EqualRect(R, WR));
  finally
    F.Free;
  end;
end;

{ a form inside another one (docked) is not listed, the outer one is }
procedure TTestWindowSnap.ParentedFormNotListed;
var
  A, B: TForm;
  R: TRect;
begin
  A := NewOffscreenForm;
  try
    B := TForm.CreateNew(A);
    B.BorderStyle := bsNone;
    B.Parent := A;
    B.SetBounds(0, 0, 100, 50);
    A.Visible := True;
    B.Visible := True;
    AssertTrue('inner shown', IsWindowVisible(B.Handle));
    AssertTrue('outer listed', Listed(A.Handle, R));
    AssertFalse('inner listed', Listed(B.Handle, R));
  finally
    A.Free;
  end;
end;

initialization
  RegisterTest(TTestWindowSnap);
end.
