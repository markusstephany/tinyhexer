(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ docking of the tool windows (THDocking): docked windows are kept in the
  layout text and come back into their places from it }
unit tcDocking;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Controls, Graphics, Forms, ExtCtrls, fpcunit, testregistry, THDocking,
  THAccessible, THThemeCore;

type
  TTestDocking = class(TTestCase)
  published
    procedure LayoutRoundTrip;
    procedure MoveToOtherEdge;
    procedure FreedWhileDocked;
    procedure AutoHideRoundTrip;
    procedure AutoHideFloatAndDock;
    procedure AutoHideKeepsPlace;
    procedure AutoHidePlaceAlone;
    procedure AutoHideOneOrGroup;
    procedure FlyOverOnePane;
    procedure StripBesidePlaces;
    procedure BlocksInARow;
    procedure ReopenedHasRoom;
    procedure SavedTabStaysInFront;
    procedure ShowFormWhereSeen;
    procedure PlaceAndShown;
    procedure WindowsWhileRunning;
    procedure DraggedZoneKeepsOrder;
    procedure SmallHostKeepsAll;
    procedure LayoutCompat;
    procedure IgnoredSection;
    procedure LayoutPendingUntilRead;
    procedure DuplicateRegister;
    procedure SeveralOfAClass;
    procedure FlyRectAtEdges;
    procedure SideGeometry;
    procedure StoredFloatAtStart;
    procedure DamagedLayout;
    procedure DamagedLayoutSizes;
    procedure DeepLayout;
    procedure SpokenButtonsAndTabs;
    procedure CloseIsRed;
    procedure StripClickSlides;
    procedure StripHoverSlides;
    procedure SlidingIsNoHide;
  private
    FShows, FHides: Integer;
    procedure CountShow(Sender: TObject);
    procedure CountHide(Sender: TObject);
    function StoredFloat(f: TForm; out R: TRect): Boolean;
  end;

implementation

type
  TDockTestA = class(TForm)
  public
    class procedure Get(var f: TForm);
  end;
  TDockTestB = class(TForm)
  public
    class procedure Get(var f: TForm);
  end;
  TDockTestC = class(TForm)
  public
    class procedure Get(var f: TForm);
  end;

{ only the timers: the lcl looks where the real pointer is, and it is not over
  the window of a test }
procedure WaitTimers(Milliseconds: Integer);
var
  T: QWord;
  Msg: TMsg;
begin
  T := GetTickCount64 + QWord(Milliseconds);
  repeat
    while PeekMessage(Msg, 0, WM_TIMER, WM_TIMER, PM_REMOVE) do
      DispatchMessage(Msg);
    Sleep(5);
  until GetTickCount64 >= T;
end;

{ the strip at a side; painted, although it is off the screen (this places its
  tabs) }
function StripAt(H: TForm; Side: TDockSide): TTHDockStrip;
var
  i: Integer;
  B: TBitmap;
begin
  Result := nil;
  for i := 0 to H.ControlCount - 1 do
    if (H.Controls[i] is TTHDockStrip) and (TTHDockStrip(H.Controls[i]).Side = Side) then
      Result := TTHDockStrip(H.Controls[i]);
  B := TBitmap.Create;
  try
    B.SetSize(Result.Width, Result.Height);
    Result.PaintTo(B.Canvas.Handle, 0, 0);
  finally
    B.Free;
  end;
end;

// the mouse over the first tab of a strip
procedure MouseAt(S: TTHDockStrip; Msg: UINT);
var
  P: LPARAM;
begin
  if SideIsWidth(S.Side) then
    P := MAKELPARAM(S.Width div 2, 12)
  else
    P := MAKELPARAM(12, S.Height div 2);
  SendMessage(S.Handle, Msg, 0, P);
end;

const
  SideName: array[TDockSide] of string = ('left', 'top', 'right', 'bottom');

var
  FA, FB, FC: TForm;

{ a test window off the screen: shown floating, nothing flashes }
function NewTestForm(C: TFormClass): TForm;
begin
  Result := C.CreateNew(nil);
  Result.Left := -3000;
  Result.Top := -3000;
  Result.ShowInTaskBar := stNever;
end;

class procedure TDockTestA.Get(var f: TForm);
begin
  if FA = nil then
    FA := NewTestForm(TDockTestA);
  f := FA;
end;

class procedure TDockTestC.Get(var f: TForm);
begin
  if FC = nil then
    FC := NewTestForm(TDockTestC);
  f := FC;
end;

class procedure TDockTestB.Get(var f: TForm);
begin
  if FB = nil then
    FB := NewTestForm(TDockTestB);
  f := FB;
end;

{ a host off the screen, nothing to see }
function NewHost: TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.BorderStyle := bsNone;
  Result.SetBounds(-3000, -3000, 900, 700);
  Result.ShowInTaskBar := stNever;
end;

procedure TTestDocking.LayoutRoundTrip;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S, S2: string;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    FA.Visible := True;
    FB.Visible := True;
    M.DockForm(FA, ddEdgeLeft, nil);
    AssertTrue('A docked', M.IsDocked(FA));
    // B below A
    M.DockForm(FB, ddBottom, M.ItemOf(FA).Leaf);
    AssertTrue('B docked', M.IsDocked(FB));
    S := M.SaveLayout;
    AssertTrue('layout: ' + S, Pos('TDockTestA', S) > 0);
    AssertTrue('layout: ' + S, Pos('TDockTestB', S) > 0);
    AssertEquals('layout: ' + S, 'L', S[1]);
    AssertTrue('layout: ' + S, Pos('V(', S) > 0);
    // a new start: the same layout from the text
    M.ReleaseAll;
    M.Free;
    M := nil;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
    H := NewHost;
    M := TTHDockManager.Create;
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.LoadLayout(S);
    M.RestoreDone;
    AssertTrue('A created', Assigned(FA));
    AssertTrue('A docked again', M.IsDocked(FA));
    AssertTrue('B docked again', M.IsDocked(FB));
    S2 := M.SaveLayout;
    AssertEquals('same layout', S, S2);
    // floating again: out of the layout
    M.FloatForm(FA, Rect(10, 10, 200, 200));
    AssertFalse('A floats', M.IsDocked(FA));
    AssertTrue('B stays', M.IsDocked(FB));
    S2 := M.SaveLayout;
    AssertTrue('A gone: ' + S2, Pos('TDockTestA', S2) = 0);
  finally
    if Assigned(M) then
    begin
      M.ReleaseAll;
      M.Free;
    end;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

{ a docked window from a split on one edge to another edge (the calculator
  from below the value editor to the bottom ran into a bounds loop) }
procedure TTestDocking.MoveToOtherEdge;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    H.Visible := True;
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    // like the calculator: tool frame, fixed client size
    FB.BorderStyle := bsToolWindow;
    FB.ScreenSnap := True;
    FB.SetBounds(-2000, -2000, 335, 300);
    FA.Visible := True;
    FB.Visible := True;
    M.DockForm(FA, ddEdgeRight, nil);
    M.DockForm(FB, ddBottom, M.ItemOf(FA).Leaf);
    AssertTrue('B below A', M.IsDocked(FB));
    M.DockForm(FB, ddEdgeBottom, nil);
    AssertTrue('B at the bottom', M.IsDocked(FB));
    AssertTrue('layout: ' + M.SaveLayout, (Pos('B', M.SaveLayout) > 0) and (Pos(':[TDockTestB*]', M.SaveLayout) > 0) and (Pos('V(', M.SaveLayout) = 0));
    AssertTrue('B as wide as the host: ' + IntToStr(FB.Width), FB.Width > 600);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

{ at the end of the program the tool windows are freed before the main
  window; ReleaseAll in its OnDestroy must not touch them any more }
procedure TTestDocking.FreedWhileDocked;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    FA.Visible := True;
    FB.Visible := True;
    M.DockForm(FA, ddEdgeLeft, nil);
    M.DockForm(FB, ddTab, M.ItemOf(FA).Leaf);
    FreeAndNil(FA);
    AssertEquals('A gone from the layout', 'L', Copy(M.SaveLayout, 1, 1));
    AssertTrue('A gone: ' + M.SaveLayout, Pos('TDockTestA', M.SaveLayout) = 0);
    AssertTrue('B stays', M.IsDocked(FB));
    FreeAndNil(FB);
    M.ReleaseAll;
    AssertEquals('empty', '', M.SaveLayout);
  finally
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

{ auto hide: a pane with two tabs goes into the strip of its edge, comes
  back from the layout text, slides out, and is pinned back as one pane }
procedure TTestDocking.AutoHideRoundTrip;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S, S2: string;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    FA.Visible := True;
    FB.Visible := True;
    H.Show;
    M.DockForm(FA, ddEdgeRight, nil);
    M.DockForm(FB, ddTab, M.ItemOf(FA).Leaf);
    M.AutoHideGroup(FA);
    AssertTrue('A hidden', M.IsAutoHidden(FA));
    AssertTrue('B with it', M.IsAutoHidden(FB));
    AssertTrue('counts as docked', M.IsDocked(FA));
    AssertTrue('no pane left', M.ItemOf(FA).Leaf = nil);
    S := M.SaveLayout;
    // at its place, and in the strip
    AssertTrue('layout: ' + S, (Copy(S, 1, 1) = 'R') and (Pos('[TDockTestA,TDockTestB*]|AR', S) > 0) and
      (Pos(':[TDockTestA,TDockTestB]', S) > 0));
    // slides out and back
    M.ShowFly(FB, False);
    AssertTrue('B out', M.FlyForm = FB);
    AssertTrue('pane shown', M.ItemOf(FB).AutoPane.Visible);
    M.HideFly;
    AssertTrue('back', M.FlyForm = nil);
    // a new start
    M.ReleaseAll;
    FreeAndNil(M);
    FreeAndNil(FA);
    FreeAndNil(FB);
    M := TTHDockManager.Create;
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.LoadLayout(S);
    M.RestoreDone;
    AssertTrue('A hidden again', M.IsAutoHidden(FA));
    AssertTrue('B hidden again', M.IsAutoHidden(FB));
    AssertEquals('same layout', S, M.SaveLayout);
    // pinned back: one pane at the right edge, both as tabs
    M.PinGroup(FB);
    AssertFalse('A pinned', M.IsAutoHidden(FA));
    AssertTrue('A docked', M.IsDocked(FA));
    AssertTrue('one leaf', M.ItemOf(FA).Leaf = M.ItemOf(FB).Leaf);
    S2 := M.SaveLayout;
    AssertEquals('right edge: ' + S2, 'R', S2[1]);
    AssertTrue('B in front: ' + S2, Pos('TDockTestB*', S2) > 0);
  finally
    if Assigned(M) then
    begin
      M.ReleaseAll;
      M.Free;
    end;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

type
  TThree = array[0..2] of TRect;

// where A, B and C are docked, in the main window
function PlacesOf(M: TTHDockManager): TThree;
var
  F: TForm;
  i: Integer;
  P: TTHDockPane;
begin
  for i := 0 to 2 do
  begin
    case i of
      0: F := FA;
      1: F := FB;
    else
      F := FC;
    end;
    Result[i] := Rect(0, 0, 0, 0);
    if M.ItemOf(F).Leaf = nil then
      Continue;
    P := M.ItemOf(F).Leaf.Pane;
    Result[i] := P.BoundsRect;
    OffsetRect(Result[i], P.Parent.Left, P.Parent.Top);
  end;
end;

function AsText(const P: TThree): string;
var
  R: TRect;
begin
  Result := '';
  for R in P do
    Result := Result + Format('(%d,%d,%d,%d) ', [R.Left, R.Top, R.Right, R.Bottom]);
end;

// one pixel: a stored share is rounded
function SamePlaces(const P, Q: TThree; Tolerance: Integer): Boolean;
var
  i: Integer;
begin
  Result := True;
  for i := 0 to 2 do
    Result := Result and (Abs(P[i].Left - Q[i].Left) <= Tolerance) and (Abs(P[i].Top - Q[i].Top) <= Tolerance) and
      (Abs(P[i].Right - Q[i].Right) <= Tolerance) and (Abs(P[i].Bottom - Q[i].Bottom) <= Tolerance);
end;

{ three windows at an edge, the one in the middle auto hidden: it slides out over
  its place and is pinned back there, also after a new start and by scripts }
procedure TTestDocking.AutoHideKeepsPlace;
const
  LAYOUTS: array[TDockSide] of string = (
    'L300:V(200:[TDockTestA*];300:[TDockTestB*];500:[TDockTestC*])',
    'T250:H(200:[TDockTestA*];300:[TDockTestB*];500:[TDockTestC*])',
    'R300:V(200:[TDockTestA*];300:[TDockTestB*];500:[TDockTestC*])',
    'B250:H(200:[TDockTestA*];300:[TDockTestB*];500:[TDockTestC*])');
  OPEN = '#TDockTestA;TDockTestB;TDockTestC';
var
  S: TDockSide;
  H: TForm;
  M: TTHDockManager;
  Docked, Hidden: string;
  Before, After: TThree;
  i: Integer;

  procedure Start;
  begin
    M := TTHDockManager.Create;
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.RegisterForm('TDockTestC', TDockTestC.Get);
  end;

  procedure Finish;
  begin
    M.ReleaseAll;
    FreeAndNil(M);
    FreeAndNil(FA);
    FreeAndNil(FB);
    FreeAndNil(FC);
  end;

  // the slid out pane with its grip goes over C, which has most of the place of B
  procedure CheckFly(const What: string);
  var
    R, Over: TRect;
  begin
    Over := PlacesOf(M)[2];
    M.ShowFly(FB, False);
    R := M.ItemOf(FB).AutoPane.BoundsRect;
    if SideIsWidth(S) then
    begin
      AssertTrue(What + ' along ' + AsText(Before) + Format('%d %d', [R.Top, R.Bottom]),
        (Abs(R.Top - Over.Top) <= 1) and (Abs(R.Bottom - Over.Bottom) <= 1));
      AssertEquals(What + ' size', Before[1].Width, R.Width);
    end
    else
    begin
      AssertTrue(What + ' along ' + AsText(Before) + Format('%d %d', [R.Left, R.Right]),
        (Abs(R.Left - Over.Left) <= 1) and (Abs(R.Right - Over.Right) <= 1));
      AssertEquals(What + ' size', Before[1].Height, R.Height);
    end;
    M.HideFly;
  end;

  procedure CheckPlaces(const What: string);
  begin
    After := PlacesOf(M);
    AssertTrue(What + ': ' + AsText(Before) + '/ ' + AsText(After) + M.SaveLayout, SamePlaces(Before, After, 1));
  end;

begin
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FA := nil;
    FB := nil;
    FC := nil;
    H := NewHost;
    M := nil;
    try
      H.Show;
      Start;
      Docked := LAYOUTS[S] + OPEN;
      AssertTrue(M.LoadWindows(Docked));
      Before := PlacesOf(M);
      AssertTrue(AsText(Before), not IsRectEmpty(Before[0]) and not IsRectEmpty(Before[1]) and not IsRectEmpty(Before[2]));
      M.AutoHide(FB);
      After := PlacesOf(M);
      AssertTrue('the others take the room: ' + AsText(After), IsRectEmpty(After[1]) and not SamePlaces(Before, After, 5));
      CheckFly(SideName[S]);
      Hidden := M.SaveWindows;
      M.PinBack(FB);
      CheckPlaces(SideName[S] + ' pinned');
      AssertEquals('same text', Docked, M.SaveWindows);
      // from one arrangement to the other and back, as a workspace does it
      for i := 1 to 2 do
      begin
        AssertTrue(M.LoadWindows(Hidden));
        AssertEquals('hidden again', Hidden, M.SaveWindows);
        CheckFly(SideName[S] + ' loaded');
        AssertTrue(M.LoadWindows(Docked));
        CheckPlaces(SideName[S] + ' loaded docked');
      end;
      AssertTrue(M.LoadWindows(Hidden));
      M.PinBack(FB);
      CheckPlaces(SideName[S] + ' loaded, pinned');
      // each one alone, back in another order
      M.AutoHide(FC);
      M.AutoHide(FA);
      M.AutoHide(FB);
      M.PinBack(FA);
      M.PinBack(FB);
      M.PinBack(FC);
      CheckPlaces(SideName[S] + ' all of them');
      // closed in the strip, opened, pinned
      M.AutoHide(FB);
      FB.Visible := False;
      FB.Visible := True;
      M.HideFly;
      M.PinBack(FB);
      CheckPlaces(SideName[S] + ' closed in between');
      // a new start
      Finish;
      Start;
      M.LoadLayout(Copy(Hidden, 1, Pos('#', Hidden) - 1));
      FA.Visible := True;
      FB.Visible := True;
      FC.Visible := True;
      M.RestoreDone;
      AssertTrue('hidden after the start', M.IsAutoHidden(FB));
      CheckFly(SideName[S] + ' started');
      M.PinBack(FB);
      CheckPlaces(SideName[S] + ' started, pinned');
    finally
      if M <> nil then
        Finish;
      H.Free;
    end;
  end;
end;

{ its place goes with the window, and stays when others come and go }
procedure TTestDocking.AutoHidePlaceAlone;
var
  H, F: TForm;
  M: TTHDockManager;
  S: TDockSide;
  W: Integer;
begin
  FA := nil;
  FB := nil;
  FC := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.RegisterForm('TDockTestC', TDockTestC.Get);
    H.Show;
    F := nil;
    TDockTestC.Get(F);
    // the neighbour goes while it is hidden
    AssertTrue(M.LoadWindows('R300:V(500:[TDockTestA*];500:[TDockTestB*])#TDockTestA;TDockTestB'));
    M.AutoHide(FB);
    M.FloatForm(FA, Rect(-2000, -2000, -1800, -1800));
    AssertEquals('zone empty', 0, Ord(M.PlaceOf(FB, S) <> dpAutoHide));
    M.PinBack(FB);
    AssertEquals('R300:[TDockTestB*]', M.SaveLayout);
    // docked elsewhere: no place left behind
    M.AutoHide(FB);
    M.DockForm(FB, ddEdgeLeft, nil);
    AssertEquals('no second place: ' + M.SaveLayout, 'L', M.SaveLayout[1]);
    AssertTrue(M.SaveLayout, Pos('|', M.SaveLayout) = 0);
    // another one at the edge while the place is free: both get room
    AssertTrue(M.LoadWindows('R300:[TDockTestB*]#TDockTestB'));
    M.AutoHide(FB);
    FC.Width := 250;
    FC.Visible := True;
    M.DockForm(FC, ddEdgeRight, nil);
    M.PinBack(FB);
    W := M.ItemOf(FB).Leaf.Pane.Width;
    AssertTrue(Format('%d %d', [W, M.ItemOf(FC).Leaf.Pane.Width]), (W >= 100) and (M.ItemOf(FC).Leaf.Pane.Width >= 80));
    // freed in the strip
    M.AutoHide(FB);
    FreeAndNil(FB);
    AssertTrue(M.SaveLayout, Pos('TDockTestB', M.SaveLayout) = 0);
    // an older arrangement names no place: at the edge as before
    AssertTrue(M.LoadWindows('AB200:[TDockTestA]#TDockTestA'));
    M.PinBack(FA);
    AssertEquals('B200:[TDockTestA*]', M.SaveLayout);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    FreeAndNil(FC);
    H.Free;
  end;
end;

{ three tabs at each edge: the one in front hidden alone and pinned back between
  the others, the whole group hidden, pinned back one by one and at once }
procedure TTestDocking.AutoHideOneOrGroup;
const
  OPEN = '#TDockTestA;TDockTestB;TDockTestC';
var
  S: TDockSide;
  H: TForm;
  M: TTHDockManager;
  Docked, One, Group: string;
  P: TTHDockPane;
begin
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FA := nil;
    FB := nil;
    FC := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      M.Install(H, nil, nil);
      M.RegisterForm('TDockTestA', TDockTestA.Get);
      M.RegisterForm('TDockTestB', TDockTestB.Get);
      M.RegisterForm('TDockTestC', TDockTestC.Get);
      H.Show;
      Docked := DOCK_SIDE_CHAR[S] + '250:[TDockTestA,TDockTestB*,TDockTestC]' + OPEN;
      AssertTrue(M.LoadWindows(Docked));
      P := M.ItemOf(FB).Leaf.Pane;
      // alone
      M.AutoHide(FB);
      AssertTrue(SideName[S] + ' only B', M.IsAutoHidden(FB) and not M.IsAutoHidden(FA) and not M.IsAutoHidden(FC));
      AssertTrue('the next one in front', P.ActiveItem = M.ItemOf(FC));
      M.ShowFly(FB, False);
      AssertEquals('no tabs', M.ItemOf(FB).AutoPane.Height, M.ItemOf(FB).AutoPane.ClientArea.Bottom);
      One := M.SaveWindows;
      M.PinBack(FB);
      AssertEquals(SideName[S] + ' back between the others', Docked, M.SaveWindows);
      // the last tab: the one before comes to the front
      M.AutoHide(FC);
      M.PinBack(FC);
      M.AutoHide(FC);
      AssertTrue('the one before in front', P.ActiveItem = M.ItemOf(FB));
      M.PinBack(FC);
      // hidden alone from a stored arrangement
      AssertTrue(M.LoadWindows(One));
      AssertEquals('loaded', One, M.SaveWindows);
      M.PinBack(FB);
      AssertEquals('loaded, pinned', Docked, M.SaveWindows);
      // the group
      M.AutoHideGroup(FB);
      AssertTrue(SideName[S] + ' all', M.IsAutoHidden(FA) and M.IsAutoHidden(FB) and M.IsAutoHidden(FC));
      Group := M.SaveWindows;
      M.ShowFly(FB, False);
      AssertTrue('tabs', M.ItemOf(FB).AutoPane.ClientArea.Bottom < M.ItemOf(FB).AutoPane.Height);
      M.PinGroup(FB);
      AssertEquals(SideName[S] + ' group back', Docked, M.SaveWindows);
      AssertTrue(M.LoadWindows(Group));
      AssertEquals('group loaded', Group, M.SaveWindows);
      // one of it, then the rest
      M.PinBack(FC);
      AssertTrue('C alone', not M.IsAutoHidden(FC) and M.IsAutoHidden(FA) and M.IsAutoHidden(FB));
      M.PinBack(FA);
      M.PinBack(FB);
      AssertEquals(SideName[S] + ' one by one', Docked, M.SaveWindows);
      // one hidden before keeps apart from the group
      M.AutoHide(FA);
      M.AutoHideGroup(FB);
      M.PinGroup(FB);
      AssertTrue('A stays hidden', M.IsAutoHidden(FA) and not M.IsAutoHidden(FB) and not M.IsAutoHidden(FC));
      // no place known: the first one pinned gives the others theirs
      AssertTrue(M.LoadWindows('A' + DOCK_SIDE_CHAR[S] + '250:[TDockTestA,TDockTestB,TDockTestC]' + OPEN));
      M.PinBack(FB);
      M.PinBack(FA);
      M.PinBack(FC);
      M.PinBack(FB);
      AssertTrue('one pane', (M.ItemOf(FA).Leaf = M.ItemOf(FB).Leaf) and (M.ItemOf(FC).Leaf = M.ItemOf(FB).Leaf));
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      FreeAndNil(FB);
      FreeAndNil(FC);
      H.Free;
    end;
  end;
end;

{ a part of a group hidden, then the rest, a neighbour docked: a window slides out
  over its pane, then over the neighbour, never over a part of something else }
procedure TTestDocking.FlyOverOnePane;
var
  S: TDockSide;
  H: TForm;
  M: TTHDockManager;

  procedure CheckOver(const What: string; F, Over: TForm);
  var
    R, O: TRect;
    P: TTHDockPane;
  begin
    P := M.ItemOf(Over).Leaf.Pane;
    O := P.BoundsRect;
    OffsetRect(O, P.Parent.Left, P.Parent.Top);
    M.ShowFly(F, False);
    R := M.ItemOf(F).AutoPane.BoundsRect;
    if SideIsWidth(S) then
      AssertTrue(Format('%s %s: %d..%d over %d..%d', [SideName[S], What, R.Top, R.Bottom, O.Top, O.Bottom]),
        (R.Top = O.Top) and (R.Bottom = O.Bottom))
    else
      AssertTrue(Format('%s %s: %d..%d over %d..%d', [SideName[S], What, R.Left, R.Right, O.Left, O.Right]),
        (R.Left = O.Left) and (R.Right = O.Right));
    M.HideFly;
  end;

const
  SPLITS: array[Boolean] of Char = ('H', 'V');
begin
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FA := nil;
    FB := nil;
    FC := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      M.Install(H, nil, nil);
      M.RegisterForm('TDockTestA', TDockTestA.Get);
      M.RegisterForm('TDockTestB', TDockTestB.Get);
      M.RegisterForm('TDockTestC', TDockTestC.Get);
      H.Show;
      AssertTrue(M.LoadWindows(DOCK_SIDE_CHAR[S] + '300:' + SPLITS[SideIsWidth(S)] +
        '(400:[TDockTestA*,TDockTestB];600:[TDockTestC*])#TDockTestA;TDockTestB;TDockTestC'));
      M.AutoHide(FB);
      CheckOver('B, its group docked', FB, FA);
      // the neighbour gets larger and smaller
      M.AutoHide(FA);
      CheckOver('A, only C docked', FA, FC);
      CheckOver('B, only C docked', FB, FC);
      M.PinBack(FA);
      CheckOver('B, A back', FB, FA);
      M.AutoHide(FC);
      CheckOver('C, only A docked', FC, FA);
      CheckOver('B, only A docked', FB, FA);
      // side by side at the edge: over the same length
      AssertTrue(M.LoadWindows(DOCK_SIDE_CHAR[S] + '300:' + SPLITS[not SideIsWidth(S)] +
        '(400:[TDockTestA*];600:' + SPLITS[SideIsWidth(S)] +
        '(500:[TDockTestB*];500:[TDockTestC*]))#TDockTestA;TDockTestB;TDockTestC'));
      M.AutoHide(FC);
      CheckOver('C beside B', FC, FB);
      M.AutoHide(FB);
      CheckOver('both hidden', FC, FA);
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      FreeAndNil(FB);
      FreeAndNil(FC);
      H.Free;
    end;
  end;
end;

{ the tabs in the strip lie beside the places of their windows }
procedure TTestDocking.StripBesidePlaces;
const
  LAYOUTS: array[TDockSide] of string = (
    'L300:V(300:[TDockTestA*];350:[TDockTestB*];350:[TDockTestC*])',
    'T250:H(300:[TDockTestA*];350:[TDockTestB*];350:[TDockTestC*])',
    'R300:V(300:[TDockTestA*];350:[TDockTestB*];350:[TDockTestC*])',
    'B250:H(300:[TDockTestA*];350:[TDockTestB*];350:[TDockTestC*])');
  OPEN = '#TDockTestA;TDockTestB;TDockTestC';
var
  S: TDockSide;
  H: TForm;
  M: TTHDockManager;
  Places: TThree;
  T, U: TRect;

  function Start(const R: TRect): Integer;
  begin
    if SideIsWidth(S) then
      Result := R.Top
    else
      Result := R.Left;
  end;

  function Stop(const R: TRect): Integer;
  begin
    if SideIsWidth(S) then
      Result := R.Bottom
    else
      Result := R.Right;
  end;

  procedure CheckBeside(const What: string; F: TForm; const Place: TRect; Tolerance: Integer);
  var
    R: TRect;
  begin
    R := M.StripRect(F);
    AssertTrue(Format('%s %s: tab %d..%d, place %d..%d', [SideName[S], What, Start(R), Stop(R), Start(Place), Stop(Place)]),
      (Abs(Start(R) - Start(Place) - 4) <= Tolerance) and (Stop(R) <= Stop(Place)));
  end;

begin
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FA := nil;
    FB := nil;
    FC := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      M.Install(H, nil, nil);
      M.RegisterForm('TDockTestA', TDockTestA.Get);
      M.RegisterForm('TDockTestB', TDockTestB.Get);
      M.RegisterForm('TDockTestC', TDockTestC.Get);
      H.Show;
      AssertTrue(M.LoadWindows(LAYOUTS[S] + OPEN));
      Places := PlacesOf(M);
      M.AutoHide(FC);
      CheckBeside('C', FC, Places[2], 1);
      M.AutoHide(FB);
      // all three: each where it was docked
      M.AutoHide(FA);
      CheckBeside('all, A', FA, Places[0], 4);
      CheckBeside('all, B', FB, Places[1], 4);
      CheckBeside('all, C', FC, Places[2], 4);
      // the pane goes over all of it, the tab stays beside it
      M.ShowFly(FB, False);
      T := M.StripRect(FB);
      U := M.ItemOf(FB).AutoPane.BoundsRect;
      AssertTrue('beside its pane', (Start(T) >= Start(U)) and (Stop(T) <= Stop(U)));
      M.HideFly;
      // tabs of one pane are one block
      AssertTrue(M.LoadWindows(DOCK_SIDE_CHAR[S] + '250:[TDockTestA,TDockTestB*,TDockTestC]' + OPEN));
      M.AutoHideGroup(FA);
      T := M.StripRect(FA);
      U := M.StripRect(FB);
      AssertEquals('A, B', Stop(T) + 2, Start(U));
      AssertEquals('B, C', Stop(U) + 2, Start(M.StripRect(FC)));
      M.PinBack(FA);
      AssertTrue('no tab', IsRectEmpty(M.StripRect(FA)));
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      FreeAndNil(FB);
      FreeAndNil(FC);
      H.Free;
    end;
  end;
end;

procedure TTestDocking.BlocksInARow;

  procedure Check(const Want, Len, Expected: array of Integer);
  var
    W, L, R: TIntArray;
    i: Integer;
    S: string;
  begin
    W := nil;
    L := nil;
    SetLength(W, Length(Want));
    SetLength(L, Length(Want));
    for i := 0 to High(Want) do
    begin
      W[i] := Want[i];
      L[i] := Len[i];
    end;
    R := PlaceBlocks(W, L, 4, 200, 8);
    S := '';
    for i := 0 to High(R) do
      S := S + IntToStr(R[i]) + ' ';
    AssertEquals(Length(Expected), Length(R));
    for i := 0 to High(R) do
      AssertEquals(S, Expected[i], R[i]);
  end;

begin
  Check([], [], []);
  // room for all
  Check([10, 100], [50, 50], [10, 100]);
  // the first reaches into the second one, both at the same place
  Check([10, 40, 40], [50, 20, 20], [10, 68, 96]);
  // back from the end
  Check([10, 150, 180], [50, 40, 40], [10, 112, 160]);
  Check([100, 150, 180], [60, 40, 40], [44, 112, 160]);
  // no room: one after the other from the start
  Check([100, 150], [150, 100], [4, 162]);
end;

{ an auto hidden window floats or docks elsewhere directly, and a freed one
  leaves its strip }
procedure TTestDocking.AutoHideFloatAndDock;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    FA.Visible := True;
    FB.Visible := True;
    H.Show;
    M.DockForm(FA, ddEdgeLeft, nil);
    M.AutoHide(FA);
    M.FloatForm(FA, Rect(10, 10, 200, 200));
    AssertFalse('A floats', M.IsDocked(FA));
    AssertFalse('not hidden', M.IsAutoHidden(FA));
    AssertTrue('no parent', FA.Parent = nil);
    M.DockForm(FA, ddEdgeBottom, nil);
    M.AutoHide(FA);
    M.DockForm(FA, ddEdgeTop, nil);
    AssertFalse('docked from the strip', M.IsAutoHidden(FA));
    AssertEquals('top: ' + M.SaveLayout, 'T', M.SaveLayout[1]);
    M.DockForm(FB, ddEdgeRight, nil);
    M.AutoHide(FB);
    FreeAndNil(FB);
    AssertTrue('B gone: ' + M.SaveLayout, Pos('TDockTestB', M.SaveLayout) = 0);
  finally
    if Assigned(M) then
    begin
      M.ReleaseAll;
      M.Free;
    end;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

{ A docked at the bottom and closed, then B docked at the bottom: A's place
  keeps (almost) no share; shown again A must get room, not a line }
{ windows shown before the layout is read wait for it (windows of modules at the
  start); also without a host the layout counts as read }
procedure TTestDocking.LayoutPendingUntilRead;
var
  M: TTHDockManager;
begin
  M := TTHDockManager.Create;
  try
    AssertTrue('before', M.LayoutPending);
    M.LoadLayout('');
    AssertFalse('after', M.LayoutPending);
  finally
    M.Free;
  end;
end;

procedure TTestDocking.ReopenedHasRoom;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    FA.Visible := True;
    FB.Visible := True;
    H.Show;
    M.DockForm(FA, ddEdgeBottom, nil);
    // the tool windows report it themselves (TMTHForm), these test forms not
    FA.Visible := False;
    M.FormVisibleChanged(FA);
    M.DockForm(FB, ddEdgeBottom, nil);
    FA.Visible := True;
    M.FormVisibleChanged(FA);
    AssertTrue('A docked', M.IsDocked(FA));
    AssertTrue('A has room: ' + IntToStr(FA.Height) + ' ' + M.SaveLayout, FA.Height >= 40);
    AssertTrue('B has room: ' + IntToStr(FB.Height), FB.Height >= 40);
    AssertTrue('no zero share: ' + M.SaveLayout, Pos('(0:', M.SaveLayout) + Pos(';0:', M.SaveLayout) = 0);
    // a saved zero share (older layouts) gets room too; the zone has to be
    // empty, or the layout text is not read: a new start
    M.ReleaseAll;
    FreeAndNil(M);
    M := TTHDockManager.Create;
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.LoadLayout('B274:V(0:[TDockTestA*];1000:[TDockTestB*])');
    M.RestoreDone;
    FA.Visible := True;
    M.FormVisibleChanged(FA);
    FB.Visible := True;
    M.FormVisibleChanged(FB);
    AssertTrue('loaded A docked', M.IsDocked(FA));
    AssertTrue('loaded A has a share: ' + IntToStr(FA.Height) + ' ' + M.SaveLayout, FA.Height > 0);
    AssertTrue('loaded B has room: ' + IntToStr(FB.Height), FB.Height >= 40);
    AssertTrue('loaded without zero share: ' + M.SaveLayout,
      Pos('(0:', M.SaveLayout) + Pos(';0:', M.SaveLayout) = 0);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

type
  TZoneAccess = class(TTHDockZone);

{ the bars of a side of H, from the outer edge inwards }
procedure CheckBars(const Msg: string; H: TForm; Side: TDockSide; Status: TControl);
var
  i: Integer;
  C: TControl;
  Z, St: TControl;
  R: TRect;
begin
  Z := nil;
  St := nil;
  for i := 0 to H.ControlCount - 1 do
  begin
    C := H.Controls[i];
    if not C.Visible or (C.Align = alNone) then
      Continue;
    R := C.BoundsRect;
    TAssert.AssertTrue(Msg + Format(': %s %d,%d,%d,%d in %dx%d', [C.ClassName, R.Left, R.Top,
      R.Right, R.Bottom, H.ClientWidth, H.ClientHeight]), (R.Left >= 0) and (R.Top >= 0) and
      (R.Right <= H.ClientWidth) and (R.Bottom <= H.ClientHeight));
    if (C is TTHDockZone) and (TTHDockZone(C).Side = Side) then
      Z := C;
    if (C is TTHDockStrip) and (TTHDockStrip(C).Side = Side) then
      St := C;
  end;
  TAssert.AssertTrue(Msg + ' both', Assigned(Z) and Assigned(St));
  case Side of
    dsLeft: TAssert.AssertTrue(Msg, (St.Left = 0) and (Z.Left = St.Width));
    dsTop: TAssert.AssertTrue(Msg, (St.Top = 0) and (Z.Top = St.Height));
    dsRight: TAssert.AssertTrue(Msg, (St.Left + St.Width = H.ClientWidth) and
      (Z.Left + Z.Width = St.Left));
    dsBottom: TAssert.AssertTrue(Msg, (Status.Top + Status.Height = H.ClientHeight) and
      (St.Top + St.Height = Status.Top) and (Z.Top + Z.Height = St.Top));
  end;
end;

{ the window docked at Side and the auto hidden one there, a status bar }
function DockBoth(M: TTHDockManager; H: TForm; Side: TDockSide): TPanel;
const
  EDGE: array[TDockSide] of TDockDrop = (ddEdgeLeft, ddEdgeTop, ddEdgeRight, ddEdgeBottom);
var
  F: TForm;
begin
  Result := TPanel.Create(H);
  Result.Align := alBottom;
  Result.Height := 26;
  Result.Parent := H;
  M.Install(H, nil, Result);
  M.RegisterForm('TDockTestA', TDockTestA.Get);
  M.RegisterForm('TDockTestB', TDockTestB.Get);
  F := nil;
  TDockTestA.Get(F);
  TDockTestB.Get(F);
  H.Show;
  M.ShowForm(FA);
  M.ShowForm(FB);
  M.DockForm(FB, EDGE[Side], nil);
  M.AutoHide(FB);
  M.DockForm(FA, EDGE[Side], nil);
end;

function ZoneOfSide(H: TForm; Side: TDockSide): TTHDockZone;
var
  i: Integer;
begin
  for i := 0 to H.ControlCount - 1 do
    if (H.Controls[i] is TTHDockZone) and (TTHDockZone(H.Controls[i]).Side = Side) then
      Exit(TTHDockZone(H.Controls[i]));
  Result := nil;
end;

{ the edge of a zone dragged until it is small and back again: growing it went
  over the strip, and both changed their places }
procedure TTestDocking.DraggedZoneKeepsOrder;
var
  H: TForm;
  M: TTHDockManager;
  S: TDockSide;
  Z: TZoneAccess;
  St: TPanel;
  X, Y, n: Integer;

  // Inwards: the zone grows by it
  procedure Drag(Inwards: Integer);
  begin
    case S of
      dsLeft: Z.MouseMove([ssLeft], X + Inwards, Y);
      dsTop: Z.MouseMove([ssLeft], X, Y + Inwards);
      dsRight: Z.MouseMove([ssLeft], X - Inwards, Y);
      dsBottom: Z.MouseMove([ssLeft], X, Y - Inwards);
    end;
    CheckBars(SideName[S] + ' ' + IntToStr(Inwards), H, S, St);
  end;

begin
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FA := nil;
    FB := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      St := DockBoth(M, H, S);
      CheckBars(SideName[S], H, S, St);
      Z := TZoneAccess(ZoneOfSide(H, S));
      X := 20;
      Y := 20;
      case S of
        dsLeft: X := Z.Width - 2;
        dsTop: Y := Z.Height - 2;
        dsRight: X := 2;
        dsBottom: Y := 2;
      end;
      n := Z.Extent;
      Z.MouseDown(mbLeft, [ssLeft], X, Y);
      Drag(-n);
      AssertTrue(SideName[S] + ' small', Z.Extent < n);
      if S in [dsLeft, dsTop] then
        // the grip has moved with the inner edge
        if S = dsLeft then X := Z.Width - 2 else Y := Z.Height - 2;
      Drag(150);
      AssertTrue(SideName[S] + ' large: ' + IntToStr(Z.Extent), Z.Extent > 200);
      Z.MouseUp(mbLeft, [], X, Y);
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      FreeAndNil(FB);
      H.Free;
    end;
  end;
end;

{ the main window very small: the workspace goes first, then the zones; large
  again they have their size back }
procedure TTestDocking.SmallHostKeepsAll;
var
  H: TForm;
  M: TTHDockManager;
  S: TDockSide;
  Z: TTHDockZone;
  St: TPanel;
  i, n: Integer;
  Text: string;
begin
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    FA := nil;
    FB := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      St := DockBoth(M, H, S);
      Z := ZoneOfSide(H, S);
      Z.Size := 300;
      Text := M.SaveLayout;
      n := Z.Extent;
      AssertEquals(SideName[S], 300, n);
      for i := 0 to 17 do
      begin
        if S in [dsLeft, dsRight] then
          H.Width := 900 - i * 50
        else
          H.Height := 700 - i * 37;
        CheckBars(SideName[S] + ' step ' + IntToStr(i), H, S, St);
        // the workspace first
        if M.FreeRoom(S) > 0 then
          AssertEquals(SideName[S] + ' not yet smaller', 300, Z.Extent);
      end;
      AssertTrue(SideName[S] + ' smaller', Z.Extent < 100);
      H.SetBounds(H.Left, H.Top, 900, 700);
      CheckBars(SideName[S] + ' large again', H, S, St);
      AssertEquals(SideName[S] + ' as before', n, Z.Extent);
      AssertEquals(Text, M.SaveLayout);
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      FreeAndNil(FB);
      H.Free;
    end;
  end;
end;

{ a command shows a window that is Visible already, but not to be seen }
procedure TTestDocking.ShowFormWhereSeen;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    H.Show;
    M.ShowForm(FA);
    M.ShowForm(FB);
    AssertTrue('hidden before', FA.Visible and FB.Visible);
    // behind another tab
    M.DockForm(FA, ddEdgeRight, nil);
    M.DockForm(FB, ddTab, M.ItemOf(FA).Leaf);
    AssertTrue(M.SaveLayout, Pos('[TDockTestA,TDockTestB*]', M.SaveLayout) > 0);
    M.ShowForm(FA);
    AssertTrue(M.SaveLayout, Pos('[TDockTestA*,TDockTestB]', M.SaveLayout) > 0);
    // both in the strip
    M.AutoHideGroup(FA);
    AssertNull('none slid out', M.FlyForm);
    M.ShowForm(FB);
    AssertTrue('B slid out', M.FlyForm = FB);
    M.ShowForm(FA);
    AssertTrue('A slid out', M.FlyForm = FA);
    M.ShowForm(FA);
    AssertTrue('A stays', M.FlyForm = FA);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

procedure TTestDocking.PlaceAndShown;
var
  H, F: TForm;
  M: TTHDockManager;
  S: TDockSide;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    H.Show;
    AssertFalse('hidden', M.IsShown(FA));
    M.ShowForm(FA);
    M.ShowForm(FB);
    AssertTrue('floats', M.PlaceOf(FA, S) = dpFloating);
    AssertTrue('floating is shown', M.IsShown(FA));
    M.DockForm(FA, ddEdgeBottom, nil);
    M.DockForm(FB, ddTab, M.ItemOf(FA).Leaf);
    AssertTrue('docked', (M.PlaceOf(FA, S) = dpDocked) and (S = dsBottom));
    AssertFalse('behind B', M.IsShown(FA));
    AssertTrue('B', M.IsShown(FB));
    // B gone: A is the only tab
    FB.Hide;
    AssertTrue('A alone', M.IsShown(FA));
    FB.Show;
    M.AutoHideGroup(FA);
    AssertTrue('strip', (M.PlaceOf(FA, S) = dpAutoHide) and (S = dsBottom));
    AssertFalse('in the strip', M.IsShown(FA));
    M.ShowForm(FA);
    AssertTrue('slid out', M.IsShown(FA));
    AssertFalse('B not', M.IsShown(FB));
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

procedure TTestDocking.WindowsWhileRunning;
const
  // typed: an array constructor cuts strings off at the length of the first one
  NONE: array[0..18] of string = (
    'Labc:[TDockTestA]#TDockTestA', 'L-50:[TDockTestA]#TDockTestA',
    'X200:[TDockTestA]#TDockTestA', 'L200:[]#', 'L200:[TDockTestA#TDockTestA',
    'L200:H(1:[TDockTestA];x:[TDockTestB])#', 'AL200:H(1:[TDockTestA])#',
    'L200:[TDockTestA]|#', 'L200[TDockTestA]#', 'L99999999999:[TDockTestA]#',
    '#TDockTestA:1,2,x', '#TDockTestA:1,2,3', '#TDockTestA:9,9,1,1', '#TDockTestA;', '#;',
    '#TDockTestA:1,2,3,99999999999', 'R200:[TDockTestA]#TDockTestA#', 'L1:HHH#',
    'L200:H(1:[TDockTestA]#');
  OUTSIDE: array[0..1] of string = ('50000,50000,50300,50300',
    '-2000000000,-2000000000,2000000000,2000000000');
var
  H, F: TForm;
  M: TTHDockManager;
  S: TDockSide;
  Mixed, Tabs, Bad: string;
  i: Integer;
  Area: TRect;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    // it is moved onto the screen, but not to be seen
    FB.AlphaBlend := True;
    FB.AlphaBlendValue := 0;
    H.Show;
    AssertEquals('none open', '#', M.SaveWindows);
    M.ShowForm(FA);
    M.DockForm(FA, ddEdgeRight, nil);
    M.ShowForm(FB);
    FB.SetBounds(120, 130, 210, 160);
    Mixed := M.SaveWindows;
    AssertTrue(Mixed, Pos('#TDockTestA;TDockTestB:120,130,330,290', Mixed) > 0);
    // A closed behind B, hidden at the bottom
    M.DockForm(FA, ddEdgeBottom, nil);
    M.DockForm(FB, ddTab, M.ItemOf(FA).Leaf);
    M.AutoHide(FB);
    FA.Hide;
    Tabs := M.SaveWindows;
    AssertTrue(Tabs, (Pos('|AB', Tabs) > 0) and (Copy(Tabs, Pos('#', Tabs), MaxInt) = '#TDockTestB'));
    // there and back, twice: nothing may stay behind
    for i := 1 to 2 do
    begin
      AssertTrue(M.LoadWindows(Mixed));
      AssertEquals('mixed', Mixed, M.SaveWindows);
      AssertTrue('A docked', FA.Visible and (M.PlaceOf(FA, S) = dpDocked) and (S = dsRight));
      AssertTrue('B floats', FB.Visible and (FB.Parent = nil));
      Application.ProcessMessages;
      AssertTrue(M.LoadWindows(Tabs));
      AssertEquals('tabs', Tabs, M.SaveWindows);
      AssertTrue('B in the strip', M.PlaceOf(FB, S) = dpAutoHide);
      AssertFalse('A closed', FA.Visible);
      AssertNull('none slid out', M.FlyForm);
      Application.ProcessMessages;
    end;
    // no arrangement: nothing changes
    AssertFalse(M.LoadWindows(''));
    AssertFalse(M.LoadWindows('R200:[TDockTestA]'));
    for Bad in NONE do
    begin
      AssertFalse(Bad, M.LoadWindows(Bad));
      AssertEquals(Bad, Tabs, M.SaveWindows);
    end;
    // too deep
    Bad := 'L1:' + StringReplace(StringOfChar('x', 40), 'x', 'H(1:', [rfReplaceAll]) +
      '[TDockTestA]' + StringOfChar(')', 40) + '#';
    AssertFalse('depth', M.LoadWindows(Bad));
    // unknown windows, one named twice
    AssertTrue(M.LoadWindows('R200:[TGone,TDockTestA,TDockTestA]#TGone;TDockTestA;' +
      'TDockTestB:120,130,330,290;TDockTestB:1,2,30,40'));
    AssertTrue('once', Pos('#TDockTestA;TDockTestB:120,130,330,290', M.SaveWindows) > 0);
    // outside of the screens
    for Bad in OUTSIDE do
    begin
      AssertTrue(Bad, M.LoadWindows('L2000000000:[TDockTestA]#TDockTestA;TDockTestB:' + Bad));
      Area := Screen.MonitorFromRect(FB.BoundsRect).WorkareaRect;
      AssertTrue(Bad + ' on the screen', (FB.Left >= Area.Left - 20) and (FB.Top >= Area.Top) and
        (FB.Left < Area.Right - 40) and (FB.Top < Area.Bottom - 20) and
        (FB.Width <= Area.Right - Area.Left) and (FB.Height <= Area.Bottom - Area.Top));
      AssertTrue('A too', FA.Visible and M.IsDocked(FA));
    end;
    AssertTrue(M.LoadWindows('R200:[TDockTestA]#TDockTestA;TDockTestB'));
    AssertTrue('A', FA.Visible and M.IsDocked(FA));
    AssertTrue('B open', FB.Visible and not M.IsDocked(FB));
    AssertTrue(M.LoadWindows('#'));
    AssertFalse('all closed', FA.Visible or FB.Visible);
    AssertEquals('#', M.SaveWindows);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

procedure TTestDocking.SavedTabStaysInFront;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    H.Show;
    M.LoadLayout('R240:[TDockTestA,TDockTestB*]');
    // the one behind is shown first
    FA.Visible := True;
    M.FormVisibleChanged(FA);
    FB.Visible := True;
    M.FormVisibleChanged(FB);
    M.RestoreDone;
    AssertTrue(M.SaveLayout, Pos('[TDockTestA,TDockTestB*]', M.SaveLayout) > 0);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

{ layout texts of existing settings are read and written back unchanged }
procedure TTestDocking.LayoutCompat;
const
  TEXTS: array[0..2] of string = (
    'B200:[TDockTestA*]|AR499:[TDockTestB]',
    'B274:V(250:[TDockTestA*];750:[TDockTestB*])',
    'L240:[TDockTestA,TDockTestB*]');
var
  H: TForm;
  M: TTHDockManager;
  i: Integer;
begin
  for i := 0 to High(TEXTS) do
  begin
    FA := nil;
    FB := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      M.Install(H, nil, nil);
      M.RegisterForm('TDockTestA', TDockTestA.Get);
      M.RegisterForm('TDockTestB', TDockTestB.Get);
      M.LoadLayout(TEXTS[i]);
      M.RestoreDone;
      AssertEquals(TEXTS[i], TEXTS[i], M.SaveLayout);
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      FreeAndNil(FB);
      H.Free;
    end;
  end;
end;

{ a section for an edge that has windows already is read and dropped: the
  window stays floating and nothing of the read tree is kept }
procedure TTestDocking.IgnoredSection;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S: string;
  Used: PtrUInt;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.LoadLayout('L240:[TDockTestA*]');
    M.RestoreDone;
    F := nil;
    TDockTestB.Get(F);
    S := M.SaveLayout;
    // the first time may allocate for good (free notification of B)
    M.LoadLayout('L240:H(500:[TDockTestB*];500:[TDockTestB])');
    M.RestoreDone;
    Used := GetFPCHeapStatus.CurrHeapUsed;
    M.LoadLayout('L240:H(500:[TDockTestB*];500:[TDockTestB])');
    M.RestoreDone;
    AssertEquals('nothing left over', Int64(Used), Int64(GetFPCHeapStatus.CurrHeapUsed));
    AssertFalse('B floats', M.IsDocked(FB));
    AssertTrue('A stays', M.IsDocked(FA));
    AssertEquals('same layout', S, M.SaveLayout);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

function Occurs(const Sub, S: string): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 1 to Length(S) - Length(Sub) + 1 do
    if Copy(S, i, Length(Sub)) = Sub then
      Inc(Result);
end;

{ a key registered twice docks one window and is saved once }
// they are told apart by their names, and one can go
procedure TTestDocking.SeveralOfAClass;
var
  H, F: TForm;
  M: TTHDockManager;
  S: string;
begin
  FA := nil;
  F := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    TDockTestA.Get(F);
    FA.Name := 'One';
    M.RegisterForm('One', TDockTestA.Get);
    FA.Visible := True;
    M.DockForm(FA, ddEdgeLeft, nil);
    S := M.SaveLayout;
    AssertEquals(S, 1, Occurs('One', S));
    M.UnregisterForm('One');
    AssertFalse(M.IsDocked(FA));
    AssertEquals('', M.SaveLayout);
    M.UnregisterForm('One');
    M.RegisterForm('One', TDockTestA.Get);
    M.DockForm(FA, ddEdgeRight, nil);
    AssertTrue('again', M.IsDocked(FA));
    AssertEquals(1, Occurs('One', M.SaveLayout));
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    H.Free;
  end;
end;

procedure TTestDocking.DuplicateRegister;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S: string;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    F := nil;
    TDockTestA.Get(F);
    FA.Visible := True;
    M.DockForm(FA, ddEdgeLeft, nil);
    AssertTrue('A docked', M.IsDocked(FA));
    S := M.SaveLayout;
    AssertEquals('once: ' + S, 1, Occurs('TDockTestA', S));
    // a new start, registered twice again
    M.ReleaseAll;
    FreeAndNil(M);
    FreeAndNil(FA);
    M := TTHDockManager.Create;
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.LoadLayout(S);
    M.RestoreDone;
    AssertTrue('A docked again', M.IsDocked(FA));
    AssertEquals('same layout', S, M.SaveLayout);
    // docked at another edge: still once
    M.DockForm(FA, ddEdgeRight, nil);
    AssertEquals('once at the right: ' + M.SaveLayout, 1, Occurs('TDockTestA', M.SaveLayout));
    AssertEquals('right edge: ' + M.SaveLayout, 'R', Copy(M.SaveLayout, 1, 1));
  finally
    if Assigned(M) then
    begin
      M.ReleaseAll;
      M.Free;
    end;
    FreeAndNil(FA);
    H.Free;
  end;
end;

function RectText(const R: TRect): string;
begin
  Result := Format('(%d,%d,%d,%d)', [R.Left, R.Top, R.Right, R.Bottom]);
end;

procedure CheckRect(const Msg: string; const Want, Got: TRect);
begin
  if not EqualRect(Want, Got) then
    raise EAssertionFailedError.Create(Msg + ': expected ' + RectText(Want) + ', got ' +
      RectText(Got));
end;

{ auto hidden at each edge and slid out: the pane lies at that edge of the
  host, beside the strip, AutoSize long; its grip on the inner side }
procedure TTestDocking.FlyRectAtEdges;
const
  EDGE: array[TDockSide] of TDockDrop = (ddEdgeLeft, ddEdgeTop, ddEdgeRight, ddEdgeBottom);
  GRIP = 5;
  MIN_FLY = 120;
var
  S: TDockSide;
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  It: TDockItem;
  St, Gr: TControl;
  A, Want, WantP, WantG: TRect;
  i, Len, Max: Integer;
  Name: string;
begin
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    Name := 'side ' + IntToStr(Ord(S));
    FA := nil;
    FB := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      M.Install(H, nil, nil);
      M.RegisterForm('TDockTestA', TDockTestA.Get);
      F := nil;
      TDockTestA.Get(F);
      FA.Visible := True;
      H.Show;
      M.DockForm(FA, EDGE[S], nil);
      M.AutoHide(FA);
      AssertTrue(Name + ' hidden', M.IsAutoHidden(FA));
      M.ShowFly(FA, False);
      AssertTrue(Name + ' out', M.FlyForm = FA);
      It := M.ItemOf(FA);
      St := nil;
      Gr := nil;
      for i := 0 to H.ControlCount - 1 do
        if (H.Controls[i] is TTHDockStrip) and H.Controls[i].Visible then
        begin
          AssertTrue(Name + ' strip side', TTHDockStrip(H.Controls[i]).Side = S);
          St := H.Controls[i];
        end
        else if H.Controls[i] is TTHDockFlyGrip then
          Gr := H.Controls[i];
      AssertTrue(Name + ' strip', Assigned(St));
      AssertTrue(Name + ' grip', Assigned(Gr));
      // the area: the client of the host without the strip (no zone shown)
      A := H.ClientRect;
      case S of
        dsLeft: A.Left := St.Left + St.Width;
        dsTop: A.Top := St.Top + St.Height;
        dsRight: A.Right := St.Left;
        dsBottom: A.Bottom := St.Top;
      end;
      CheckRect(Name + ' area', A, M.FlyRect(nil));
      Len := It.AutoSize;
      if S in [dsLeft, dsRight] then
        Max := A.Right - A.Left - 80
      else
        Max := A.Bottom - A.Top - 80;
      if Len > Max then
        Len := Max;
      if Len < MIN_FLY then
        Len := MIN_FLY;
      Want := A;
      WantP := A;
      WantG := A;
      case S of
        dsLeft:
          begin
            Want.Right := A.Left + Len;
            WantP.Right := Want.Right - GRIP;
            WantG.Left := WantP.Right;
            WantG.Right := Want.Right;
          end;
        dsTop:
          begin
            Want.Bottom := A.Top + Len;
            WantP.Bottom := Want.Bottom - GRIP;
            WantG.Top := WantP.Bottom;
            WantG.Bottom := Want.Bottom;
          end;
        dsRight:
          begin
            Want.Left := A.Right - Len;
            WantP.Left := Want.Left + GRIP;
            WantG.Right := WantP.Left;
            WantG.Left := Want.Left;
          end;
        dsBottom:
          begin
            Want.Top := A.Bottom - Len;
            WantP.Top := Want.Top + GRIP;
            WantG.Bottom := WantP.Top;
            WantG.Top := Want.Top;
          end;
      end;
      CheckRect(Name + ' fly', Want, M.FlyRect(It));
      CheckRect(Name + ' pane', WantP, It.AutoPane.BoundsRect);
      CheckRect(Name + ' grip', WantG, Gr.BoundsRect);
      M.HideFly;
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      H.Free;
    end;
  end;
end;

{ the geometry of a side as THDocking had it written out at every place
  (before the helpers); the helpers must give the same }

function OldGrip(S: TDockSide; Width, Height, GRIP: Integer): TRect;
begin
  // TTHDockZone.GripRect
  case S of
    dsLeft: Result := Rect(Width - GRIP, 0, Width, Height);
    dsRight: Result := Rect(0, 0, GRIP, Height);
    dsTop: Result := Rect(0, Height - GRIP, Width, Height);
  else
    Result := Rect(0, 0, Width, GRIP);
  end;
end;

function OldZoneLine(S: TDockSide; Width, Height: Integer): TRect;
begin
  // TTHDockZone.Paint
  case S of
    dsLeft: Result := Rect(Width - 1, 0, Width, Height);
    dsRight: Result := Rect(0, 0, 1, Height);
    dsTop: Result := Rect(0, Height - 1, Width, Height);
  else
    Result := Rect(0, 0, Width, 1);
  end;
end;

function OldStripBar(S: TDockSide; const R: TRect): TRect;
begin
  // TTHDockStrip.Paint
  case S of
    dsLeft: Result := Rect(R.Right - 3, R.Top, R.Right, R.Bottom);
    dsRight: Result := Rect(R.Left, R.Top, R.Left + 3, R.Bottom);
    dsTop: Result := Rect(R.Left, R.Bottom - 3, R.Right, R.Bottom);
  else
    Result := Rect(R.Left, R.Top, R.Right, R.Top + 3);
  end;
end;

function OldLayout(S: TDockSide; const CR: TRect; GRIP: Integer): TRect;
begin
  // TTHDockZone.Layout
  Result := CR;
  case S of
    dsLeft: Dec(Result.Right, GRIP);
    dsRight: Inc(Result.Left, GRIP);
    dsTop: Dec(Result.Bottom, GRIP);
    dsBottom: Inc(Result.Top, GRIP);
  end;
end;

procedure OldPlaceFly(S: TDockSide; const R: TRect; GRIP: Integer; out PR, GR: TRect);
begin
  // TTHDockManager.PlaceFly
  PR := R;
  GR := R;
  case S of
    dsLeft:
      begin
        PR.Right := R.Right - GRIP;
        GR.Left := PR.Right;
      end;
    dsRight:
      begin
        PR.Left := R.Left + GRIP;
        GR.Right := PR.Left;
      end;
    dsTop:
      begin
        PR.Bottom := R.Bottom - GRIP;
        GR.Top := PR.Bottom;
      end;
    dsBottom:
      begin
        PR.Top := R.Top + GRIP;
        GR.Bottom := PR.Top;
      end;
  end;
end;

function OldFlyRect(S: TDockSide; const A: TRect; Sz: Integer): TRect;
begin
  // TTHDockManager.FlyRect
  Result := A;
  case S of
    dsLeft: Result.Right := A.Left + Sz;
    dsRight: Result.Left := A.Right - Sz;
    dsTop: Result.Bottom := A.Top + Sz;
    dsBottom: Result.Top := A.Bottom - Sz;
  end;
end;

function OldFlyMax(S: TDockSide; const A: TRect): Integer;
begin
  if S in [dsLeft, dsRight] then
    Result := A.Right - A.Left - 80
  else
    Result := A.Bottom - A.Top - 80;
end;

function OldClip(S: TDockSide; const A0: TRect; St: TRect): TRect;
var
  A: TRect;
begin
  // TTHDockManager.FlyRect, St the bounds of the strip of side S
  A := A0;
  case S of
    dsLeft:
      if A.Left < St.Left + (St.Right - St.Left) then
        A.Left := St.Left + (St.Right - St.Left);
    dsRight:
      if A.Right > St.Left then
        A.Right := St.Left;
    dsTop:
      if A.Top < St.Top + (St.Bottom - St.Top) then
        A.Top := St.Top + (St.Bottom - St.Top);
    dsBottom:
      if A.Bottom > St.Top then
        A.Bottom := St.Top;
  end;
  Result := A;
end;

function OldFlyGrip(S: TDockSide; const A: TRect; const P: TPoint): Integer;
begin
  // TTHDockFlyGrip.MouseMove (without the + GRIP div 2)
  case S of
    dsLeft: Result := P.X - A.Left;
    dsRight: Result := A.Right - P.X;
    dsTop: Result := P.Y - A.Top;
  else
    Result := A.Bottom - P.Y;
  end;
end;

function OldDropRect(D: TDockDrop; const A, P: TRect): TRect;
var
  W, H: Integer;
begin
  // TTHDockManager.DropRect, A the dock area, P the pane
  W := (A.Right - A.Left) div 4;
  H := (A.Bottom - A.Top) div 3;
  case D of
    ddEdgeLeft: Result := Rect(A.Left, A.Top, A.Left + W, A.Bottom);
    ddEdgeRight: Result := Rect(A.Right - W, A.Top, A.Right, A.Bottom);
    ddEdgeTop: Result := Rect(A.Left, A.Top, A.Right, A.Top + H);
    ddEdgeBottom: Result := Rect(A.Left, A.Bottom - H, A.Right, A.Bottom);
  else
    W := (P.Right - P.Left) div 2;
    H := (P.Bottom - P.Top) div 2;
    case D of
      ddLeft: Result := Rect(P.Left, P.Top, P.Left + W, P.Bottom);
      ddRight: Result := Rect(P.Right - W, P.Top, P.Right, P.Bottom);
      ddTop: Result := Rect(P.Left, P.Top, P.Right, P.Top + H);
      ddBottom: Result := Rect(P.Left, P.Bottom - H, P.Right, P.Bottom);
    else
      Result := P;
    end;
  end;
end;

function OldMark(D: TDockDrop; const B: TRect): TRect;
begin
  // PaintMark
  case D of
    ddEdgeLeft, ddLeft: Result := Rect(B.Left, B.Top, B.Left + 8, B.Bottom);
    ddEdgeRight, ddRight: Result := Rect(B.Right - 8, B.Top, B.Right, B.Bottom);
    ddEdgeTop, ddTop: Result := Rect(B.Left, B.Top, B.Right, B.Top + 8);
    ddEdgeBottom, ddBottom: Result := Rect(B.Left, B.Bottom - 8, B.Right, B.Bottom);
  else
    Result := Rect(B.Left + 3, B.Top + 3, B.Right - 3, B.Bottom - 3);
  end;
end;

function OldEdgeSide(D: TDockDrop): TDockSide;
begin
  // TTHDockManager.DockForm
  case D of
    ddEdgeLeft: Result := dsLeft;
    ddEdgeTop: Result := dsTop;
    ddEdgeRight: Result := dsRight;
  else
    Result := dsBottom;
  end;
end;

function OldAlign(S: TDockSide): TAlign;
begin
  // TTHDockStrip.Create, TTHDockZone.Create
  case S of
    dsLeft: Result := alLeft;
    dsTop: Result := alTop;
    dsRight: Result := alRight;
  else
    Result := alBottom;
  end;
end;

function OldSideOfChar(C: Char; out S: TDockSide): Boolean;
begin
  // TTHDockManager.LoadLayout
  Result := True;
  case C of
    'L': S := dsLeft;
    'T': S := dsTop;
    'R': S := dsRight;
    'B': S := dsBottom;
  else
    Result := False;
  end;
end;

procedure TTestDocking.SideGeometry;
const
  OLD_SIDES: array[TDockSide] of Char = ('L', 'T', 'R', 'B');
  // worked out by hand for R = (10, 20, 110, 220), T = 5
  INNER: array[TDockSide] of TRect = (
    (Left: 105; Top: 20; Right: 110; Bottom: 220),
    (Left: 10; Top: 215; Right: 110; Bottom: 220),
    (Left: 10; Top: 20; Right: 15; Bottom: 220),
    (Left: 10; Top: 20; Right: 110; Bottom: 25));
  WITHOUT: array[TDockSide] of TRect = (
    (Left: 10; Top: 20; Right: 105; Bottom: 220),
    (Left: 10; Top: 20; Right: 110; Bottom: 215),
    (Left: 15; Top: 20; Right: 110; Bottom: 220),
    (Left: 10; Top: 25; Right: 110; Bottom: 220));
  OUTER: array[TDockSide] of TRect = (
    (Left: 10; Top: 20; Right: 15; Bottom: 220),
    (Left: 10; Top: 20; Right: 110; Bottom: 25),
    (Left: 105; Top: 20; Right: 110; Bottom: 220),
    (Left: 10; Top: 215; Right: 110; Bottom: 220));
  // the distance of (30, 50) from the outer edge
  DIST: array[TDockSide] of Integer = (20, 30, 80, 170);
  // a strip at each edge of R, a little over it
  BARS: array[TDockSide] of TRect = (
    (Left: 0; Top: 0; Right: 24; Bottom: 300),
    (Left: 0; Top: 0; Right: 200; Bottom: 30),
    (Left: 100; Top: 0; Right: 124; Bottom: 300),
    (Left: 0; Top: 200; Right: 200; Bottom: 224));
  CLIPPED: array[TDockSide] of TRect = (
    (Left: 24; Top: 20; Right: 110; Bottom: 220),
    (Left: 10; Top: 30; Right: 110; Bottom: 220),
    (Left: 10; Top: 20; Right: 100; Bottom: 220),
    (Left: 10; Top: 20; Right: 110; Bottom: 200));
  LENS: array[TDockSide] of Integer = (100, 200, 100, 200);
  RECTS: array[0..3] of TRect = (
    (Left: 10; Top: 20; Right: 110; Bottom: 220),
    (Left: 0; Top: 0; Right: 280; Bottom: 600),
    (Left: -3000; Top: -3000; Right: -2101; Bottom: -2301),
    (Left: 8; Top: 8; Right: 28; Bottom: 28));
  // strips that lie away from R: nothing clipped
  FAR_BARS: array[TDockSide] of TRect = (
    (Left: 0; Top: 0; Right: 5; Bottom: 300),
    (Left: 0; Top: 0; Right: 200; Bottom: 5),
    (Left: 150; Top: 0; Right: 174; Bottom: 300),
    (Left: 0; Top: 250; Right: 200; Bottom: 274));
var
  S, S2: TDockSide;
  D: TDockDrop;
  R, PR, GR: TRect;
  P: TPoint;
  i, T: Integer;
  N: string;
begin
  R := Rect(10, 20, 110, 220);
  P := Point(30, 50);
  for S := Low(TDockSide) to High(TDockSide) do
  begin
    N := 'side ' + OLD_SIDES[S];
    // by hand
    CheckRect(N + ' inner', INNER[S], InnerEdge(S, R, 5));
    CheckRect(N + ' without', WITHOUT[S], WithoutInnerEdge(S, R, 5));
    CheckRect(N + ' outer', OUTER[S], OuterPart(S, R, 5));
    AssertEquals(N + ' dist', DIST[S], DistFromOuter(S, R, P));
    CheckRect(N + ' clip', CLIPPED[S], ClipOuter(S, R, BARS[S]));
    CheckRect(N + ' clip far', R, ClipOuter(S, R, FAR_BARS[S]));
    AssertEquals(N + ' len', LENS[S], SideLen(S, R));
    AssertEquals(N + ' width', S in [dsLeft, dsRight], SideIsWidth(S));
    AssertEquals(N + ' first', S in [dsLeft, dsTop], SideIsFirst(S));
    AssertTrue(N + ' align', DOCK_ALIGN[S] = OldAlign(S));
    AssertEquals(N + ' char', OLD_SIDES[S], DOCK_SIDE_CHAR[S]);
    AssertTrue(N + ' char back', OldSideOfChar(DOCK_SIDE_CHAR[S], S2) and (S2 = S));
    // against the old cases, on more rectangles and thicknesses
    for i := 0 to High(RECTS) do
      for T := 1 to 5 do
      begin
        N := Format('side %s rect %d t %d', [OLD_SIDES[S], i, T]);
        CheckRect(N + ' grip', OldGrip(S, RECTS[i].Right, RECTS[i].Bottom, T),
          InnerEdge(S, Rect(0, 0, RECTS[i].Right, RECTS[i].Bottom), T));
        CheckRect(N + ' layout', OldLayout(S, RECTS[i], T), WithoutInnerEdge(S, RECTS[i], T));
        OldPlaceFly(S, RECTS[i], T, PR, GR);
        CheckRect(N + ' fly pane', PR, WithoutInnerEdge(S, RECTS[i], T));
        CheckRect(N + ' fly grip', GR, InnerEdge(S, RECTS[i], T));
        CheckRect(N + ' fly rect', OldFlyRect(S, RECTS[i], T * 30), OuterPart(S, RECTS[i], T * 30));
        AssertEquals(N + ' fly max', OldFlyMax(S, RECTS[i]), SideLen(S, RECTS[i]) - 80);
        CheckRect(N + ' clip', OldClip(S, RECTS[i], BARS[S]), ClipOuter(S, RECTS[i], BARS[S]));
        CheckRect(N + ' clip far', OldClip(S, RECTS[i], FAR_BARS[S]), ClipOuter(S, RECTS[i], FAR_BARS[S]));
        AssertEquals(N + ' fly grip dist', OldFlyGrip(S, RECTS[i], P), DistFromOuter(S, RECTS[i], P));
      end;
    for i := 0 to High(RECTS) do
    begin
      N := Format('side %s rect %d', [OLD_SIDES[S], i]);
      CheckRect(N + ' line', OldZoneLine(S, RECTS[i].Right, RECTS[i].Bottom),
        InnerEdge(S, Rect(0, 0, RECTS[i].Right, RECTS[i].Bottom), 1));
      CheckRect(N + ' bar', OldStripBar(S, RECTS[i]), InnerEdge(S, RECTS[i], 3));
    end;
  end;
  // the drops
  for D := ddEdgeLeft to ddBottom do
  begin
    N := 'drop ' + IntToStr(Ord(D));
    if D <= ddEdgeBottom then
      AssertTrue(N + ' edge side', DropSide(D) = OldEdgeSide(D))
    else
    begin
      AssertEquals(N + ' split horz', D in [ddLeft, ddRight], SideIsWidth(DropSide(D)));
      AssertEquals(N + ' split first', D in [ddLeft, ddTop], SideIsFirst(DropSide(D)));
    end;
    CheckRect(N + ' mark', OldMark(D, Rect(8, 8, 28, 28)), OuterPart(DropSide(D), Rect(8, 8, 28, 28), 8));
    for i := 0 to High(RECTS) do
      if D <= ddEdgeBottom then
      begin
        if SideIsWidth(DropSide(D)) then
          T := SideLen(DropSide(D), RECTS[i]) div 4
        else
          T := SideLen(DropSide(D), RECTS[i]) div 3;
        CheckRect(N + ' edge rect ' + IntToStr(i), OldDropRect(D, RECTS[i], R),
          OuterPart(DropSide(D), RECTS[i], T));
      end
      else
        CheckRect(N + ' pane rect ' + IntToStr(i), OldDropRect(D, R, RECTS[i]),
          OuterPart(DropSide(D), RECTS[i], SideLen(DropSide(D), RECTS[i]) div 2));
  end;
end;

{ the stored floating place of a window that the layout docks at the start }
function TTestDocking.StoredFloat(f: TForm; out R: TRect): Boolean;
begin
  R := Rect(-2600, -2500, -2300, -2200);
  Result := f = FA;
end;

{ docked by the layout at the start (never shown): it floats later where its
  stored placement says, not at its designed place; a window docked while it
  floats keeps its own place }
procedure TTestDocking.StoredFloatAtStart;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S: string;
  R: TRect;
begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    FA.Visible := True;
    FB.Visible := True;
    M.DockForm(FA, ddEdgeLeft, nil);
    M.DockForm(FB, ddBottom, M.ItemOf(FA).Leaf);
    S := M.SaveLayout;
    M.ReleaseAll;
    M.Free;
    M := nil;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
    // a new start with the stored places
    H := NewHost;
    M := TTHDockManager.Create;
    M.Install(H, nil, nil);
    M.OnStoredFloat := StoredFloat;
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.LoadLayout(S);
    M.RestoreDone;
    AssertTrue('A docked', M.IsDocked(FA));
    R := M.ItemOf(FA).FloatRect;
    AssertEquals('A left', -2600, R.Left);
    AssertEquals('A top', -2500, R.Top);
    AssertEquals('A right', -2300, R.Right);
    AssertEquals('A bottom', -2200, R.Bottom);
    // B has no stored place: its own one stays
    R := M.ItemOf(FB).FloatRect;
    AssertEquals('B left', -3000, R.Left);
    // floating again: in the stored place
    M.FloatForm(FA, M.ItemOf(FA).FloatRect);
    AssertEquals('floats at the stored place', -2600, FA.Left);
  finally
    if Assigned(M) then
    begin
      M.ReleaseAll;
      M.Free;
    end;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

{ shown like a tool window (TMTHForm reports it); an auto hidden one would
  slide out and take the focus, it only becomes visible }
procedure ShowTestForm(M: TTHDockManager; F: TForm);
begin
  F.Visible := True;
  if not M.IsAutoHidden(F) then
    M.FormVisibleChanged(F);
end;

{ a damaged layout text (edited by hand, cut off): it is read as far as it
  makes sense, no window is docked twice, and docking works on as usual }
procedure CheckDamagedLayout(T: TTestCase; const Text: string; BothDocked: Boolean = False);

var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S, Msg: string;
  DockA, DockB: Boolean;
begin
  FA := nil;
  FB := nil;
  Msg := 'layout "' + Text + '"';
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    H.Show;
    M.LoadLayout(Text);
    M.RestoreDone;
    T.AssertFalse(Msg + ': read', M.LayoutPending);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    ShowTestForm(M, FA);
    ShowTestForm(M, FB);
    S := M.SaveLayout;
    T.AssertTrue(Msg + ': A at most once in ' + S, Occurs('TDockTestA', S) <= 1 + Ord(M.IsAutoHidden(FA)));
    T.AssertTrue(Msg + ': B at most once in ' + S, Occurs('TDockTestB', S) <= 1 + Ord(M.IsAutoHidden(FB)));
    T.AssertTrue(Msg + ': nothing unknown in ' + S, Pos('Unknown', S) = 0);
    DockA := M.IsDocked(FA);
    DockB := M.IsDocked(FB);
    // a sound layout must not pass by being read as an empty one
    if BothDocked then
    begin
      T.AssertTrue(Msg + ': A loaded docked in ' + S, DockA);
      T.AssertTrue(Msg + ': B loaded docked in ' + S, DockB);
    end;
    // what was saved reads again into the same state
    M.ReleaseAll;
    FreeAndNil(M);
    FreeAndNil(FA);
    FreeAndNil(FB);
    M := TTHDockManager.Create;
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    M.LoadLayout(S);
    M.RestoreDone;
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    ShowTestForm(M, FA);
    ShowTestForm(M, FB);
    T.AssertEquals(Msg + ': A again (' + S + ')', DockA, M.IsDocked(FA));
    T.AssertEquals(Msg + ': B again (' + S + ')', DockB, M.IsDocked(FB));
    // and the manager is usable: both float and dock at the right edge
    if M.IsDocked(FA) then
      M.FloatForm(FA, Rect(-2900, -2900, -2700, -2700));
    if M.IsDocked(FB) then
      M.FloatForm(FB, Rect(-2900, -2900, -2700, -2700));
    T.AssertFalse(Msg + ': A floats', M.IsDocked(FA));
    T.AssertFalse(Msg + ': B floats', M.IsDocked(FB));
    M.DockForm(FA, ddEdgeRight, nil);
    T.AssertTrue(Msg + ': A docked', M.IsDocked(FA));
    M.DockForm(FB, ddBottom, M.ItemOf(FA).Leaf);
    T.AssertTrue(Msg + ': B docked', M.IsDocked(FB));
    S := M.SaveLayout;
    T.AssertEquals(Msg + ': A once in ' + S, 1, Occurs('TDockTestA', S));
    T.AssertEquals(Msg + ': B once in ' + S, 1, Occurs('TDockTestB', S));
    T.AssertTrue(Msg + ': at the right in ' + S, Pos('R', S) > 0);
  finally
    if Assigned(M) then
    begin
      M.ReleaseAll;
      M.Free;
    end;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

procedure TTestDocking.DamagedLayout;
const
  TEXTS: array[0..44] of string = (
    // cut off
    'L', 'L240', 'L240:', 'L240:[', 'L240:[TDockTestA', 'L240:[TDockTestA*',
    'L240:V', 'L240:V(', 'L240:V(500', 'L240:V(500:', 'L240:V(500:[TDockTestA*];',
    'L240:V(500:[TDockTestA*];500:[TDockTestB*]', 'A', 'AL', 'AL200:[TDockTestA',
    // unknown sides, keys and characters
    'X240:[TDockTestA*]', 'Z', '||||', 'L240:[TDockTestA*]|', 'L240:[TDockTestA*]|Q9:[TDockTestB]',
    'L240:[Unknown*,TDockTestA]', 'L240:[Unknown]', 'L240:Q(500:[TDockTestA])',
    'L240:[,,,*,*]', 'L240:[**TDockTestA]', 'L240:[TDockTestA**,TDockTestB]', #0#1#255,
    'L240:]]]', 'L240:[[[]]]', 'L240:V(((((', 'L240:V()', 'L240:V(;;;)', 'L240:V(:::)',
    // windows named twice
    'L240:[TDockTestA*,TDockTestA*]', 'L240:V(500:[TDockTestA*];500:[TDockTestA*])',
    'L240:H(500:[TDockTestA];500:V(500:[TDockTestB*];500:[TDockTestA*]))',
    'AL200:[TDockTestA,TDockTestA]', 'AL200:V(500:[TDockTestA];500:[TDockTestB])',
    'L240:[TDockTestA*]|R240:[TDockTestA*]', 'L240:[TDockTestA*]|AL200:[TDockTestA]',
    'AL200:[TDockTestA]|L240:[TDockTestA*,TDockTestB]',
    // nonsense numbers
    'L-5:[TDockTestA*]', 'L240:V(-1:[TDockTestA*];99999999999:[TDockTestB*])',
    'L240:V(0:[TDockTestA*];0:[TDockTestB*])',
    'L240:H(2147483647:[TDockTestA*];2147483647:[TDockTestB*])');
var
  i: Integer;
begin
  for i := 0 to High(TEXTS) do
    CheckDamagedLayout(Self, TEXTS[i]);
end;

{ sizes far too big or out of the range of a number give a zone that fits
  into the window }
procedure TTestDocking.DamagedLayoutSizes;
const
  TEXTS: array[0..3] of string = (
    'L2000000000:[TDockTestA*]', 'B99999999999999999999:[TDockTestA*]',
    'AL2000000000:[TDockTestA]', 'T0:[TDockTestA*]');
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S: string;
  i, p, Sz: Integer;
begin
  for i := 0 to High(TEXTS) do
  begin
    CheckDamagedLayout(Self, TEXTS[i]);
    FA := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      M.Install(H, nil, nil);
      M.RegisterForm('TDockTestA', TDockTestA.Get);
      H.Show;
      M.LoadLayout(TEXTS[i]);
      M.RestoreDone;
      F := nil;
      TDockTestA.Get(F);
      ShowTestForm(M, FA);
      S := M.SaveLayout;
      AssertTrue(TEXTS[i] + ': A kept in ' + S, Pos('TDockTestA', S) > 0);
      // the number after the side (and the A of auto hide)
      p := 1;
      if Copy(S, 1, 1) = 'A' then
        Inc(p);
      Inc(p);
      Sz := StrToIntDef(Copy(S, p, Pos(':', S) - p), -1);
      AssertTrue(TEXTS[i] + ': size in ' + S, Sz > 0);
      if Copy(S, 1, 1) <> 'A' then
        AssertTrue(TEXTS[i] + ': fits into the window: ' + S, Sz <= 900);
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      H.Free;
    end;
  end;
end;

{ nesting: a deep but sensible tree is read, an endless one (a damaged text)
  must not run out of stack }
procedure TTestDocking.DeepLayout;
var
  S: string;
  i: Integer;
begin
  S := 'L240:';
  for i := 1 to 8 do
    S := S + 'V(500:[TDockTestB];500:';
  S := S + '[TDockTestA*]';
  for i := 1 to 8 do
    S := S + ')';
  CheckDamagedLayout(Self, S, True);
  S := 'L240:';
  for i := 1 to 1000 do
    S := S + 'H(1:';
  S := S + '[TDockTestA*]';
  for i := 1 to 1000 do
    S := S + ')';
  CheckDamagedLayout(Self, S);
  S := 'L240:';
  for i := 1 to 200000 do
    S := S + 'V(';
  CheckDamagedLayout(Self, S);
end;

function AccessibleObjectFromWindow(Wnd: HWND; dwId: DWORD; const riid: TGUID;
  out ppvObject): HRESULT; stdcall; external 'oleacc.dll';
procedure SysFreeString(S: Pointer); stdcall; external 'oleaut32.dll';

// what a screen reader finds in a docked pane, and what it can press there
// under the mouse, as at the tabs and the child windows; the others are not
procedure TTestDocking.CloseIsRed;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  P: TWinControl;

  // the colour in the corner of the button number i from the right
  function Back(i: Integer): TColor;
  var
    B: TBitmap;
    X: Integer;
  begin
    X := P.Width - 2 - i * 28;
    P.Perform(WM_MOUSEMOVE, 0, MAKELPARAM(X, 3));
    B := TBitmap.Create;
    try
      B.SetSize(P.Width, P.Height);
      P.PaintTo(B.Canvas, 0, 0);
      Result := B.Canvas.Pixels[X, 3];
    finally
      B.Free;
    end;
  end;

begin
  FA := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    F := nil;
    TDockTestA.Get(F);
    FA.Visible := True;
    H.Show;
    M.DockForm(FA, ddEdgeRight, nil);
    P := M.ItemOf(FA).Leaf.Pane;
    AssertEquals('close', ColorToRGB(THTheme.CloseHot), Back(0));
    AssertEquals('pin', ColorToRGB(THTheme.SubHot), Back(1));
    P.Perform(CM_MOUSELEAVE, 0, 0);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    H.Free;
  end;
end;

procedure TTestDocking.SpokenButtonsAndTabs;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  A: IAccessible;
  N: LongInt;

  function Id(Part: Integer): TVarData;
  begin
    FillChar(Result, SizeOf(Result), 0);
    Result.vtype := varInteger;
    Result.vinteger := Part;
  end;

  function NameOf(Part: Integer): string;
  var
    P: Pointer;
  begin
    P := nil;
    AssertEquals('name', S_OK, A.get_accName(Id(Part), @P));
    Result := UTF8Encode(UnicodeString(PWideChar(P)));
    SysFreeString(P);
  end;

  function Selected(Part: Integer): Boolean;
  var
    V: TVarData;
  begin
    AssertEquals('state', S_OK, A.get_accState(Id(Part), @V));
    Result := V.vinteger and STATE_SYSTEM_SELECTED <> 0;
  end;

begin
  FA := nil;
  FB := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    M.RegisterForm('TDockTestB', TDockTestB.Get);
    F := nil;
    TDockTestA.Get(F);
    TDockTestB.Get(F);
    FA.Caption := 'Marks';
    FB.Caption := 'Values';
    FA.Visible := True;
    FB.Visible := True;
    H.Show;
    M.DockForm(FA, ddEdgeRight, nil);
    M.DockForm(FB, ddTab, M.ItemOf(FA).Leaf);
    AssertEquals('object', S_OK, AccessibleObjectFromWindow(M.ItemOf(FA).Leaf.Pane.Handle,
      $FFFFFFFC, IAccessible, A)); // OBJID_CLIENT
    AssertEquals('the window in front', 'Values', NameOf(0));
    AssertEquals('Window menu', NameOf(1));
    AssertEquals('Auto hide', NameOf(2));
    AssertEquals('Close', NameOf(3));
    AssertEquals('Auto hide group', NameOf(4));
    AssertEquals('Marks', NameOf(5));
    AssertEquals('Values', NameOf(6));
    AssertTrue('second in front', Selected(6) and not Selected(5));
    AssertEquals('press the first tab', S_OK, A.accDoDefaultAction(Id(5)));
    Application.ProcessMessages;
    AssertTrue('first in front', Selected(5) and not Selected(6));
    // hides both, slid out: pins both back
    AssertEquals(S_OK, A.accDoDefaultAction(Id(4)));
    Application.ProcessMessages;
    AssertTrue('group hidden', M.IsAutoHidden(FA) and M.IsAutoHidden(FB));
    M.ShowFly(FA, False);
    AssertEquals('object', S_OK, AccessibleObjectFromWindow(M.ItemOf(FA).AutoPane.Handle,
      $FFFFFFFC, IAccessible, A));
    AssertEquals('Dock', NameOf(2));
    AssertEquals('Dock group', NameOf(4));
    AssertEquals('Values', NameOf(6));
    AssertEquals('the other tab', S_OK, A.accDoDefaultAction(Id(6)));
    Application.ProcessMessages;
    AssertTrue('the other pane', M.FlyForm = FB);
    M.ShowFly(FA, False);
    AssertEquals(S_OK, A.accDoDefaultAction(Id(4)));
    Application.ProcessMessages;
    AssertFalse('group back', M.IsAutoHidden(FA) or M.IsAutoHidden(FB));
    A := nil;
    AssertEquals('object', S_OK, AccessibleObjectFromWindow(M.ItemOf(FA).Leaf.Pane.Handle,
      $FFFFFFFC, IAccessible, A));
    AssertEquals('Marks', NameOf(0));
    AssertEquals(S_OK, A.accDoDefaultAction(Id(3)));
    Application.ProcessMessages;
    AssertFalse('closed', FA.Visible);
    // without tabs: three buttons and the window itself
    AssertEquals(S_OK, A.get_accChildCount(@N));
    AssertTrue('no tabs left', N < 6);
    A := nil;
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    FreeAndNil(FB);
    H.Free;
  end;
end;

procedure TTestDocking.CountShow(Sender: TObject);
begin
  Inc(FShows);
end;

procedure TTestDocking.CountHide(Sender: TObject);
begin
  Inc(FHides);
end;

// a click on the tab: out with the focus inside, the next one: back
procedure TTestDocking.StripClickSlides;
const
  EDGES: array[TDockSide] of TDockDrop = (ddEdgeLeft, ddEdgeTop, ddEdgeRight, ddEdgeBottom);
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  Side: TDockSide;
  S: TTHDockStrip;
begin
  for Side := Low(TDockSide) to High(TDockSide) do
  begin
    FA := nil;
    H := NewHost;
    M := TTHDockManager.Create;
    try
      M.Install(H, nil, nil);
      M.RegisterForm('TDockTestA', TDockTestA.Get);
      F := nil;
      TDockTestA.Get(F);
      FA.Caption := 'Values';
      FA.Visible := True;
      H.Show;
      M.DockForm(FA, EDGES[Side], nil);
      M.AutoHide(FA);
      S := StripAt(H, Side);
      AssertTrue(SideName[Side] + ': the strip is shown', S.Visible);
      MouseAt(S, WM_LBUTTONDOWN);
      MouseAt(S, WM_LBUTTONUP);
      AssertTrue(SideName[Side] + ': out', M.FlyForm = FA);
      AssertTrue(SideName[Side] + ': shown', IsWindowVisible(FA.Handle));
      AssertTrue(SideName[Side] + ': inside the main window',
        (M.FlyRect(M.ItemOf(FA)).Left >= 0) and (M.FlyRect(M.ItemOf(FA)).Top >= 0) and
        (M.FlyRect(M.ItemOf(FA)).Right <= H.ClientWidth) and
        (M.FlyRect(M.ItemOf(FA)).Bottom <= H.ClientHeight));
      MouseAt(S, WM_LBUTTONDOWN);
      MouseAt(S, WM_LBUTTONUP);
      AssertNull(SideName[Side] + ': back', M.FlyForm);
      AssertFalse(SideName[Side] + ': gone', IsWindowVisible(FA.Handle));
    finally
      M.ReleaseAll;
      M.Free;
      FreeAndNil(FA);
      H.Free;
    end;
  end;
end;

// the mouse rests on a tab: out; it is away (it is on the screen, the window is
// not): back after a moment
procedure TTestDocking.StripHoverSlides;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  S: TTHDockStrip;
begin
  FA := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    F := nil;
    TDockTestA.Get(F);
    FA.Caption := 'Values';
    FA.Visible := True;
    H.Show;
    M.DockForm(FA, ddEdgeRight, nil);
    M.AutoHide(FA);
    S := StripAt(H, dsRight);
    MouseAt(S, WM_MOUSEMOVE);
    AssertNull('not at once', M.FlyForm);
    WaitTimers(200);
    AssertNull('not after a short moment', M.FlyForm);
    WaitTimers(600);
    AssertTrue('out', M.FlyForm = FA);
    S.Perform(CM_MOUSELEAVE, 0, 0);
    WaitTimers(200);
    AssertTrue('still out', M.FlyForm = FA);
    WaitTimers(900);
    AssertNull('back', M.FlyForm);
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    H.Free;
  end;
end;

// the structure viewer would run its script again on each slide
procedure TTestDocking.SlidingIsNoHide;
var
  H: TForm;
  M: TTHDockManager;
  F: TForm;
  i: Integer;
begin
  FA := nil;
  H := NewHost;
  M := TTHDockManager.Create;
  try
    M.Install(H, nil, nil);
    M.RegisterForm('TDockTestA', TDockTestA.Get);
    F := nil;
    TDockTestA.Get(F);
    FA.Visible := True;
    H.Show;
    M.DockForm(FA, ddEdgeLeft, nil);
    M.AutoHide(FA);
    M.ShowFly(FA, False);
    M.HideFly;
    FShows := 0;
    FHides := 0;
    FA.OnShow := CountShow;
    FA.OnHide := CountHide;
    for i := 1 to 3 do
    begin
      M.ShowFly(FA, False);
      Application.ProcessMessages;
      AssertTrue('shown', IsWindowVisible(FA.Handle));
      M.HideFly;
      Application.ProcessMessages;
      AssertFalse('hidden', IsWindowVisible(FA.Handle));
    end;
    AssertEquals('OnShow', 0, FShows);
    AssertEquals('OnHide', 0, FHides);
    AssertTrue('counts as open', FA.Visible);
    FA.OnShow := nil;
    FA.OnHide := nil;
  finally
    M.ReleaseAll;
    M.Free;
    FreeAndNil(FA);
    H.Free;
  end;
end;

initialization
  RegisterTest(TTestDocking);

end.
