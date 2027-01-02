(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the owner of dialogs: the choice of ChooseDialogOwner over fake
  windows, and that the message and input dialogs are not made anew in
  ShowModal (pmAuto). no window is shown, at most hidden window handles }
unit tcOwner;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, Dialogs, fpcunit, testregistry,
  THThemedForm, THButtons, THDrawUtils, uVclDialogs;

type
  TTestOwner = class(TTestCase)
  private
    function Choose(Hint, Active, Main, ScreenActive: HWND): HWND;
  protected
    procedure SetUp; override;
  published
    procedure HintWins;
    procedure ForeignHintFallsToActive;
    procedure InvisibleHintFallsToActive;
    procedure BackgroundMainEnabled;
    procedure BackgroundMainDisabled;
    procedure DisabledActiveGivesPopup;
    procedure UnusablePopupKeepsWindow;
    procedure DockedGivesRoot;
    procedure ScreenActiveLast;
    procedure NoCandidates;
    procedure DialogOwnerSkipsHiddenForm;
    procedure MessageDialogPopupMode;
    procedure SimpleDialogPopupMode;
    procedure MessageDialogUIState;
    procedure AltShowsAccelOnAllButtons;
    procedure TabShowsFocusOnly;
  end;

implementation

{ fake windows: 1 main, 2 tool window docked in the main window, 3 floating
  tool window, 4 dialog that blocks the main window, 5 a window of another
  program, 6 a hidden window, 7 an active form of a dll }
const
  W_MAIN = 1;
  W_DOCKED = 2;
  W_TOOL = 3;
  W_DIALOG = 4;
  W_FOREIGN = 5;
  W_HIDDEN = 6;
  W_DLLFORM = 7;

var
  MainEnabled: Boolean;
  ToolEnabled: Boolean;
  DialogUsable: Boolean;

function FakeRoot(W: HWND): HWND;
begin
  if W = W_DOCKED then
    Result := W_MAIN
  else
    Result := W;
end;

function FakeUsable(W: HWND): Boolean;
begin
  case W of
    W_MAIN, W_TOOL, W_DLLFORM: Result := True;
    W_DIALOG: Result := DialogUsable;
  else
    Result := False;
  end;
end;

function FakeEnabled(W: HWND): Boolean;
begin
  case W of
    W_MAIN: Result := MainEnabled;
    W_TOOL: Result := ToolEnabled;
  else
    Result := True;
  end;
end;

function FakeLastPopup(W: HWND): HWND;
begin
  // the main window: the dialog while it is disabled, else the tool window
  // that was active last
  if W = W_MAIN then
  begin
    if MainEnabled then
      Result := W_TOOL
    else
      Result := W_DIALOG;
  end
  else if W = W_TOOL then
    Result := W_DIALOG
  else
    Result := W;
end;

procedure TTestOwner.SetUp;
begin
  MainEnabled := True;
  ToolEnabled := True;
  DialogUsable := True;
end;

function TTestOwner.Choose(Hint, Active, Main, ScreenActive: HWND): HWND;
var
  C: TOwnerCandidates;
  P: TOwnerProbes;
begin
  C.Hint := Hint;
  C.Active := Active;
  C.Main := Main;
  C.ScreenActive := ScreenActive;
  P.Root := FakeRoot;
  P.Usable := FakeUsable;
  P.Enabled := FakeEnabled;
  P.LastPopup := FakeLastPopup;
  Result := ChooseDialogOwner(C, P);
end;

procedure TTestOwner.HintWins;
begin
  AssertEquals(W_TOOL, Choose(W_TOOL, W_MAIN, W_MAIN, W_MAIN));
end;

procedure TTestOwner.ForeignHintFallsToActive;
begin
  AssertEquals(W_TOOL, Choose(W_FOREIGN, W_TOOL, W_MAIN, 0));
end;

procedure TTestOwner.InvisibleHintFallsToActive;
begin
  AssertEquals(W_DLLFORM, Choose(W_HIDDEN, W_DLLFORM, W_MAIN, 0));
end;

// in the background (no active window): the main window, not the floating
// tool window that was active last
procedure TTestOwner.BackgroundMainEnabled;
begin
  AssertEquals(W_MAIN, Choose(0, 0, W_MAIN, W_TOOL));
end;

// in the background while a dialog blocks the main window: that dialog
procedure TTestOwner.BackgroundMainDisabled;
begin
  MainEnabled := False;
  AssertEquals(W_DIALOG, Choose(0, 0, W_MAIN, 0));
end;

procedure TTestOwner.DisabledActiveGivesPopup;
begin
  ToolEnabled := False;
  AssertEquals(W_DIALOG, Choose(0, W_TOOL, W_MAIN, 0));
end;

procedure TTestOwner.UnusablePopupKeepsWindow;
begin
  MainEnabled := False;
  DialogUsable := False;
  AssertEquals(W_MAIN, Choose(0, 0, W_MAIN, 0));
end;

procedure TTestOwner.DockedGivesRoot;
begin
  AssertEquals('active', W_MAIN, Choose(0, W_DOCKED, 0, 0));
  AssertEquals('hint', W_MAIN, Choose(W_DOCKED, W_TOOL, 0, 0));
end;

// in a dll there is no main form: the active form of its Screen
procedure TTestOwner.ScreenActiveLast;
begin
  AssertEquals(W_DLLFORM, Choose(0, 0, 0, W_DLLFORM));
  AssertEquals('main first', W_MAIN, Choose(0, 0, W_MAIN, W_DLLFORM));
end;

procedure TTestOwner.NoCandidates;
begin
  AssertEquals('none', 0, Choose(0, 0, 0, 0));
  AssertEquals('none usable', 0, Choose(W_FOREIGN, W_HIDDEN, W_FOREIGN, W_HIDDEN));
end;

// a hidden window is never the owner (the real api)
procedure TTestOwner.DialogOwnerSkipsHiddenForm;
var
  F: TForm;
begin
  F := TForm.CreateNew(nil);
  try
    F.HandleNeeded;
    AssertTrue(DialogOwner(F.Handle) <> F.Handle);
  finally
    F.Free;
  end;
end;

// pmAuto before the window exists: else ShowModal makes it anew, and the
// owner and the hidden ui state are lost
procedure TTestOwner.MessageDialogPopupMode;
var
  F: TForm;
begin
  F := CreateMessageDialog('x', mtInformation, [mbOK]);
  try
    AssertTrue(F.PopupMode = pmAuto);
  finally
    F.Free;
  end;
end;

procedure TTestOwner.SimpleDialogPopupMode;
var
  F: TTHSimpleDialog;
begin
  F := TTHSimpleDialog.CreateNew(nil);
  try
    AssertFalse('no window yet', F.HandleAllocated);
    AssertTrue(F.PopupMode = pmAuto);
  finally
    F.Free;
  end;
end;

// focus rectangles and accelerators hidden (only where windows shows the
// keyboard cues on demand)
procedure TTestOwner.MessageDialogUIState;
var
  F: TForm;
  Cues: BOOL;
  State: LRESULT;
begin
  Cues := False;
  if not SystemParametersInfo(SPI_GETKEYBOARDCUES, 0, @Cues, 0) or Cues then
    Exit;
  F := CreateMessageDialog('x', mtInformation, [mbOK]);
  try
    State := SendMessage(F.Handle, WM_QUERYUISTATE, 0, 0);
    AssertTrue('focus', State and UISF_HIDEFOCUS <> 0);
    AssertTrue('accelerators', State and UISF_HIDEACCEL <> 0);
  finally
    F.Free;
  end;
end;

{ the cues of a button that is neither the default nor focused, after the
  message the lcl sends for a key: alt clears HIDEACCEL, tab
  HIDEFOCUS; the two cues are separate. false when windows always shows them }
function ButtonCuesAfter(Flag: Word; out Accel, Focus: Boolean): Boolean;
var
  F: TForm;
  B: TTHButton;
  Cues: BOOL;
begin
  Accel := False;
  Focus := False;
  Cues := False;
  Result := SystemParametersInfo(SPI_GETKEYBOARDCUES, 0, @Cues, 0) and not Cues;
  if not Result then
    Exit;
  F := CreateMessageDialog('x', mtConfirmation, [mbYes, mbNo]);
  try
    B := F.FindComponent('No') as TTHButton;
    B.HandleNeeded;
    if AccelCuesOf(B) or KeyboardCuesOf(B) then
      raise Exception.Create('cues shown before the key');
    SendMessage(F.Handle, WM_CHANGEUISTATE, MakeWParam(UIS_CLEAR, Flag), 0);
    Accel := AccelCuesOf(B);
    Focus := KeyboardCuesOf(B);
  finally
    F.Free;
  end;
end;

procedure TTestOwner.AltShowsAccelOnAllButtons;
var
  Accel, Focus: Boolean;
begin
  if not ButtonCuesAfter(UISF_HIDEACCEL, Accel, Focus) then
    Exit;
  AssertTrue('underlines', Accel);
  AssertFalse('no focus ring', Focus);
end;

procedure TTestOwner.TabShowsFocusOnly;
var
  Accel, Focus: Boolean;
begin
  if not ButtonCuesAfter(UISF_HIDEFOCUS, Accel, Focus) then
    Exit;
  AssertTrue('focus ring', Focus);
  AssertFalse('no underlines', Accel);
end;

initialization
  RegisterTest(TTestOwner);
end.
