(*
  Tiny Hexer - no input to the program while a script or an ai tool runs
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  as with a modal dialog, the windows that are there when a run starts take no
  input until it ends; windows the run opens itself do. they are not
  disabled, a hook drops the messages of mouse and keyboard: so no window
  loses the focus for each short script.

  a run that takes longer shows a small window with a cancel button. it gets
  its messages from RunStep, that is without those of any other window.
*)
unit uRunLock;

{$mode objfpc}{$H+}

interface

uses
  Windows, Messages;

type
  { which input reaches a window; keeps the keys and buttons whose press was
    dropped, so that their release is dropped as well (it opens menus) }
  TInputFilter = object
  private
    FWindows: array of HWND;
    FKeys: set of Byte;
    FButtons: set of Byte;
  public
    procedure Clear;
    procedure Lock(AWindow: HWND);
    function Locked(AWindow: HWND): Boolean;
    { AWindow: the top level window the message goes to }
    function Drops(AWindow: HWND; AMessage: UINT; AParam: WPARAM): Boolean;
  end;

// from now on runs lock the windows and show the notice
procedure InstallRunLock;

implementation

uses
  Classes, SysUtils, Math, LCLType, Controls, Forms, THPanels, THFileGate, uCmdEffect, uPermit, uRun,
  ShellAPI, THThemedForm, THButtons, THAccessible, THThemeEngine;

resourcestring
  STR_RUN_SCRIPT = 'A script is running: %s';
  STR_RUN_AI = 'An AI tool is working';
  STR_RUN_CANCEL = 'Cancel';
  STR_RUN_CANCELLING = 'Cancelling...';

const
  NOTICE_AFTER = 500;  // ms
  NOTICE_PUMP = 50;
  WH_GETMESSAGE = 3;
  MSG_DROPFILES = $0233;
  MSG_MOUSEHWHEEL = $020E;

type
  TNotice = class(TTHThemedForm)
  private
    FBar: TTHInfoBar;
    FCancel: TTHButton;
    procedure CancelClick(Sender: TObject);
  protected
    procedure CreateParams(var Params: LCLType.TCreateParams); override;
  public
    constructor CreateNew(AOwner: TComponent; Num: Integer = 0); override;
    procedure Present;
  end;

  TRunWatch = class(TComponent)
  public
    procedure Started;
    procedure Ended;
    procedure Step;
    procedure ModalBegin(Sender: TObject);
    procedure ModalEnd(Sender: TObject);
  end;

var
  Watch: TRunWatch = nil;
  Filter: TInputFilter;
  Hook: HHOOK = 0;
  Notice: TNotice = nil;
  NoticeHandle: HWND = 0;
  FocusBefore: HWND = 0;
  Since, Pumped: QWord;
  ToClose: array of HWND;

{ TInputFilter }

procedure TInputFilter.Clear;
begin
  FWindows := nil;
  FKeys := [];
  FButtons := [];
end;

procedure TInputFilter.Lock(AWindow: HWND);
begin
  SetLength(FWindows, Length(FWindows) + 1);
  FWindows[High(FWindows)] := AWindow;
end;

function TInputFilter.Locked(AWindow: HWND): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(FWindows) do
    if FWindows[i] = AWindow then
      Exit(True);
  Result := False;
end;

function TInputFilter.Drops(AWindow: HWND; AMessage: UINT; AParam: WPARAM): Boolean;

  function Button: Byte;
  begin
    case AMessage of
      WM_LBUTTONDOWN, WM_LBUTTONUP, WM_LBUTTONDBLCLK, WM_NCLBUTTONDOWN,
        WM_NCLBUTTONUP, WM_NCLBUTTONDBLCLK: Result := 1;
      WM_RBUTTONDOWN, WM_RBUTTONUP, WM_RBUTTONDBLCLK, WM_NCRBUTTONDOWN,
        WM_NCRBUTTONUP, WM_NCRBUTTONDBLCLK: Result := 2;
      WM_MBUTTONDOWN, WM_MBUTTONUP, WM_MBUTTONDBLCLK, WM_NCMBUTTONDOWN,
        WM_NCMBUTTONUP, WM_NCMBUTTONDBLCLK: Result := 3;
    else
      Result := 4;
    end;
  end;

begin
  Result := False;
  if not Locked(AWindow) then
    Exit;
  case AMessage of
    WM_KEYDOWN, WM_SYSKEYDOWN:
      begin
        Include(FKeys, Byte(AParam));
        Result := True;
      end;
    WM_KEYUP, WM_SYSKEYUP:
      begin
        Result := Byte(AParam) in FKeys;
        Exclude(FKeys, Byte(AParam));
      end;
    WM_CHAR, WM_SYSCHAR, WM_MOUSEWHEEL, MSG_MOUSEHWHEEL,
    BM_CLICK, MSG_DROPFILES: // screen readers, files from the explorer
      Result := True;
    WM_LBUTTONDOWN, WM_LBUTTONDBLCLK, WM_NCLBUTTONDOWN, WM_NCLBUTTONDBLCLK,
    WM_RBUTTONDOWN, WM_RBUTTONDBLCLK, WM_NCRBUTTONDOWN, WM_NCRBUTTONDBLCLK,
    WM_MBUTTONDOWN, WM_MBUTTONDBLCLK, WM_NCMBUTTONDOWN, WM_NCMBUTTONDBLCLK,
    WM_XBUTTONDOWN, WM_XBUTTONDBLCLK, WM_NCXBUTTONDOWN, WM_NCXBUTTONDBLCLK:
      begin
        Include(FButtons, Button);
        Result := True;
      end;
    WM_LBUTTONUP, WM_NCLBUTTONUP, WM_RBUTTONUP, WM_NCRBUTTONUP,
    WM_MBUTTONUP, WM_NCMBUTTONUP, WM_XBUTTONUP, WM_NCXBUTTONUP:
      begin
        Result := Button in FButtons;
        Exclude(FButtons, Button);
      end;
    // it may still be minimized and restored
    WM_SYSCOMMAND:
      Result := ((AParam and $FFF0) <> SC_MINIMIZE) and
        ((AParam and $FFF0) <> SC_RESTORE);
  end;
end;

{ the hook }

procedure DoCloseLater(Wnd: HWND);
var
  i: Integer;
begin
  for i := 0 to High(ToClose) do
    if ToClose[i] = Wnd then
      Exit;
  SetLength(ToClose, Length(ToClose) + 1);
  ToClose[High(ToClose)] := Wnd;
end;

{ closed with the button of its frame or in the task bar: not lost like other
  clicks, as with WM_CLOSE it is closed after the run }
function ClosesWindow(const M: Windows.TMsg): Boolean;
begin
  case M.message of
    WM_NCLBUTTONDOWN: Result := M.wParam = HTCLOSE;
    WM_SYSCOMMAND: Result := (M.wParam and $FFF0) = SC_CLOSE;
  else
    Result := False;
  end;
end;

function GetMsgProc(Code: Integer; WPar: WPARAM; LPar: LPARAM): LRESULT; stdcall;
var
  M: Windows.PMsg;
begin
  if (Code = HC_ACTION) and (WPar = PM_REMOVE) then
  begin
    M := Windows.PMsg(LPar);
    if (M^.hwnd <> 0) and
      Filter.Drops(GetAncestor(M^.hwnd, GA_ROOT), M^.message, M^.wParam) then
    begin
      if M^.message = MSG_DROPFILES then
        DragFinish(HDROP(M^.wParam));
      if (GetAncestor(M^.hwnd, GA_ROOT) = M^.hwnd) and ClosesWindow(M^) then
        DoCloseLater(M^.hwnd);
      M^.message := WM_NULL;
    end;
  end;
  Result := CallNextHookEx(Hook, Code, WPar, LPar);
end;

// the notice does not take the focus when it is shown
function NoActivateProc(Code: Integer; WPar: WPARAM; LPar: LPARAM): LRESULT; stdcall;
begin
  if (Code = HCBT_ACTIVATE) and (HWND(WPar) = NoticeHandle) then
    Result := 1
  else
    Result := CallNextHookEx(0, Code, WPar, LPar);
end;

function AddWindow(W: HWND; Par: LPARAM): BOOL; stdcall;
begin
  if (W <> NoticeHandle) and IsWindowVisible(W) then
    Filter.Lock(W);
  Result := True;
end;

function IsInputLocked(Wnd: HWND): Boolean;
begin
  Result := Filter.Locked(GetAncestor(Wnd, GA_ROOT));
end;

{ what was typed and clicked while a long run did not look at its messages:
  not for the program that comes back }
procedure DropWaiting;
const
  RANGES: array[0..2, 0..1] of UINT = ((WM_KEYFIRST, WM_KEYLAST),
    (WM_MOUSEFIRST, WM_MOUSELAST), (WM_NCMOUSEMOVE, WM_NCXBUTTONDBLCLK));
var
  M: Windows.TMsg;
  i, j: Integer;
begin
  for i := 0 to High(Filter.FWindows) do
    for j := 0 to High(RANGES) do
      while PeekMessage(M, Filter.FWindows[i], RANGES[j, 0], RANGES[j, 1], PM_REMOVE) do
        // the release of what was pressed before the run
        case M.message of
          WM_KEYUP, WM_SYSKEYUP, WM_LBUTTONUP, WM_RBUTTONUP, WM_MBUTTONUP,
          WM_XBUTTONUP, WM_NCLBUTTONUP, WM_NCRBUTTONUP, WM_NCMBUTTONUP:
            DispatchMessage(M);
        end;
end;

{ TNotice }

constructor TNotice.CreateNew(AOwner: TComponent; Num: Integer);
begin
  inherited CreateNew(AOwner, Num);
  BorderStyle := bsNone;
  Position := poDesigned;
  ShowInTaskBar := stNever;
  FBar := TTHInfoBar.Create(Self);
  FBar.AutoSize := False;
  FBar.Align := alClient;
  FBar.Parent := Self;
  FCancel := TTHButton.Create(Self);
  FCancel.Parent := FBar;
  FCancel.TabStop := False;
  FCancel.OnClick := @CancelClick;
end;

procedure TNotice.CreateParams(var Params: LCLType.TCreateParams);
const
  WS_EX_NOACTIVATE = $08000000;
begin
  inherited CreateParams(Params);
  Params.ExStyle := Params.ExStyle or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW;
  if Application.MainForm <> nil then
    Params.WndParent := Application.MainForm.Handle;
end;

procedure TNotice.CancelClick(Sender: TObject);
begin
  RunCancelled := True;
  FCancel.Enabled := False;
  FBar.Caption := STR_RUN_CANCELLING;
end;

// at the top of the main window, in the middle
procedure TNotice.Present;
var
  Pad, W, H: Integer;
  R: TRect;
begin
  if ActorActs(akAi) then
    FBar.Caption := STR_RUN_AI
  else
    FBar.Caption := Format(STR_RUN_SCRIPT, [CurrentActor.Name]);
  FCancel.Caption := STR_RUN_CANCEL;
  FCancel.Enabled := True;
  HandleNeeded;
  NoticeHandle := Handle;
  Pad := Scale96ToForm(12);
  GetWindowRect(Application.MainForm.Handle, R);
  FCancel.SetBounds(0, Pad div 2, Scale96ToForm(88), Scale96ToForm(28));
  FBar.ActionWidth := FCancel.Width;
  Canvas.Font := FBar.Font;
  W := Min(Canvas.TextWidth(FBar.Caption) + FCancel.Width + Scale96ToForm(80),
    Max(R.Width - 2 * Pad, 200));
  H := Pad + FCancel.Height;
  FCancel.Left := W - Pad div 2 - FCancel.Width;
  SetBounds(R.Left + (R.Width - W) div 2, R.Top + Scale96ToForm(96), W, H);
end;

{ TRunWatch }

procedure HideNotice;
var
  InNotice: Boolean;
begin
  if (Notice = nil) or not Notice.Visible then
    Exit;
  InNotice := (GetFocus = NoticeHandle) or IsChild(NoticeHandle, GetFocus);
  Notice.Hide;
  if InNotice and IsWindow(FocusBefore) then
    Windows.SetFocus(FocusBefore);
end;

procedure TRunWatch.Started;
begin
  Since := GetTickCount64;
  Pumped := Since;
  Filter.Clear;
  if RunNoUser then
    Exit;
  EnumThreadWindows(GetCurrentThreadId, @AddWindow, 0);
  Hook := SetWindowsHookEx(WH_GETMESSAGE, @GetMsgProc, 0, GetCurrentThreadId);
end;

procedure TRunWatch.Ended;
var
  i: Integer;
begin
  if Hook <> 0 then
  begin
    if GetTickCount64 - Since >= NOTICE_AFTER then
      DropWaiting;
    UnhookWindowsHookEx(Hook);
  end;
  Hook := 0;
  Filter.Clear;
  HideNotice;
  for i := 0 to High(ToClose) do
    PostMessage(ToClose[i], WM_CLOSE, 0, 0);
  ToClose := nil;
end;

// a question of the run: it waits for the user, not the other way round
procedure TRunWatch.ModalBegin(Sender: TObject);
begin
  // the user may look at what the script has written
  FlushGateFiles;
  HideNotice;
end;

procedure TRunWatch.ModalEnd(Sender: TObject);
begin
  Since := GetTickCount64;
end;

procedure TRunWatch.Step;
var
  T: QWord;
  M: Windows.TMsg;
  i: Integer;
  CbtHook: HHOOK;
begin
  T := GetTickCount64;
  if (T - Pumped < NOTICE_PUMP) or (T - Since < NOTICE_AFTER) then
    Exit;
  Pumped := T;
  if RunNoUser or (Application.ModalLevel > 0) or (Application.MainForm = nil) or
    not IsWindowVisible(Application.MainForm.Handle) or
    IsIconic(Application.MainForm.Handle) then
    Exit;
  if Notice = nil then
    Notice := TNotice.CreateNew(Self);
  if not Notice.Visible then
  begin
    FocusBefore := GetFocus;
    Notice.Present;
    CbtHook := SetWindowsHookEx(WH_CBT, @NoActivateProc, 0, GetCurrentThreadId);
    try
      Notice.Show;
    finally
      UnhookWindowsHookEx(CbtHook);
    end;
    Notice.Update;
    // e.g. a script from the command line: the main window is not seen yet
    for i := 0 to High(Filter.FWindows) do
      RevealWindow(Filter.FWindows[i]);
    RevealWindow(NoticeHandle);
  end;
  DropWaiting;
  // only looks: windows takes a program that does not ask for any message
  // for hung, and puts a window of its own over it
  PeekMessage(M, 0, 0, 0, PM_NOREMOVE);
  while PeekMessage(M, NoticeHandle, 0, 0, PM_REMOVE) do
  begin
    TranslateMessage(M);
    DispatchMessage(M);
  end;
end;

procedure InstallRunLock;
begin
  if Watch <> nil then
    Exit;
  Watch := TRunWatch.Create(Application);
  Application.AddOnModalBeginHandler(@Watch.ModalBegin);
  Application.AddOnModalEndHandler(@Watch.ModalEnd);
  InputLocked := @IsInputLocked;
  CloseLater := @DoCloseLater;
  OnRunStarted := @Watch.Started;
  OnRunEnded := @Watch.Ended;
  OnRunStep := @Watch.Step;
end;

end.
