(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the own frame of the mdi child windows, with plain windows below a frame
  that is never shown: which one is drawn as active }
unit tcMdiFrame;

{$mode delphi}

interface

uses
  Windows, Messages, SysUtils, Forms, fpcunit, testregistry, THMdiFrame;

type
  TTestMdiFrame = class(TTestCase)
  private
    FFrame, FClient: HWND;
    FChild: array[0..1] of HWND;
    FActivated: Integer;
    procedure Activated;
    procedure CheckActive(const What: string; Index: Integer);
    procedure Tell(Msg: UINT; Index: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ActiveCaption;
    procedure ActiveAfterMaximized;
    procedure Buttons;
  end;

implementation

const
  CHILD_CLASS = 'THTestMdiChild';

function ChildProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM): LRESULT; stdcall;
begin
  Result := DefMDIChildProc(Wnd, Msg, WP, LP);
end;

procedure TTestMdiFrame.Activated;
begin
  Inc(FActivated);
end;

procedure TTestMdiFrame.SetUp;
var
  CC: TClientCreateStruct;
  WC: TWndClass;
  i: Integer;
begin
  FillChar(WC, SizeOf(WC), 0);
  WC.lpfnWndProc := @ChildProc;
  WC.hInstance := HInstance;
  WC.lpszClassName := CHILD_CLASS;
  Windows.RegisterClass(WC); // again: refused, the first one stays
  FFrame := CreateWindowEx(WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE, 'STATIC', '', WS_POPUP or WS_CLIPCHILDREN, 0, 0, 800, 400, 0, 0, HInstance, nil);
  FillChar(CC, SizeOf(CC), 0);
  CC.idFirstChild := 1000;
  FClient := CreateWindow('MDICLIENT', '', WS_CHILD or WS_VISIBLE or WS_CLIPCHILDREN,
    0, 0, 800, 400, FFrame, 0, HInstance, @CC);
  FActivated := 0;
  for i := 0 to 1 do
  begin
    FChild[i] := CreateMDIWindow(CHILD_CLASS, 'x', WS_OVERLAPPEDWINDOW or WS_VISIBLE,
      i * 400, 0, 390, 300, FClient, HInstance, 0);
    AssertTrue('child', FChild[i] <> 0);
    InstallMdiFrame(FChild[i], Activated);
  end;
  Application.ProcessMessages;
end;

procedure TTestMdiFrame.TearDown;
begin
  DestroyWindow(FFrame);
end;

procedure TTestMdiFrame.Tell(Msg: UINT; Index: Integer);
begin
  // windows sends the two WM_NCACTIVATE only while the frame is in front
  if Msg = WM_MDIACTIVATE then
    SendMessage(FChild[1 - Index], WM_NCACTIVATE, 0, 0);
  SendMessage(FClient, Msg, FChild[Index], 0);
  if Msg = WM_MDIACTIVATE then
    SendMessage(FChild[Index], WM_NCACTIVATE, 1, 0);
  Application.ProcessMessages;
end;

procedure TTestMdiFrame.CheckActive(const What: string; Index: Integer);
begin
  AssertTrue(What + ': active', IsActiveChild(FChild[Index]));
  AssertTrue(What + ': shown active', ShownActive(FChild[Index]));
  AssertFalse(What + ': the other one', ShownActive(FChild[1 - Index]));
end;

procedure TTestMdiFrame.ActiveCaption;
begin
  CheckActive('created', 1);
  Tell(WM_MDIACTIVATE, 0);
  CheckActive('changed', 0);
  AssertEquals('told', 1, FActivated);
end;

// the maximized window keeps the frame of windows, but has to know it
procedure TTestMdiFrame.ActiveAfterMaximized;
begin
  Tell(WM_MDIMAXIMIZE, 1);
  Tell(WM_MDIACTIVATE, 0);
  AssertTrue('maximized', MaximizedChild(FClient) = FChild[0]);
  Tell(WM_MDIRESTORE, 0);
  CheckActive('restored', 0);
end;

procedure TTestMdiFrame.Buttons;
var
  R: TRect;

  function Hit(X, Y: Integer): Integer;
  begin
    Result := SendMessage(FChild[0], WM_NCHITTEST, 0,
      LPARAM(DWORD(MakeLong(Word(X), Word(Y)))));
  end;

begin
  GetWindowRect(FChild[0], R);
  AssertEquals('close', HTCLOSE, Hit(R.Right - 20, R.Top + 15));
  AssertEquals('maximize', HTMAXBUTTON, Hit(R.Right - 60, R.Top + 15));
  AssertEquals('minimize', HTMINBUTTON, Hit(R.Right - 100, R.Top + 15));
  AssertEquals('caption', HTCAPTION, Hit(R.Left + 50, R.Top + 15));
  AssertEquals('corner', HTBOTTOMRIGHT, Hit(R.Right - 1, R.Bottom - 1));
  AssertEquals('border', HTLEFT, Hit(R.Left + 1, R.Top + 100));
  AssertEquals('client', HTCLIENT, Hit(R.Left + 50, R.Top + 100));
  // without the button the place belongs to the caption
  SetWindowLong(FChild[0], GWL_STYLE, GetWindowLong(FChild[0], GWL_STYLE) and not
    WS_MINIMIZEBOX);
  AssertEquals('no minimize', HTCAPTION, Hit(R.Right - 100, R.Top + 15));
end;

initialization
  RegisterTest(TTestMdiFrame);

end.
