(*
  Tiny Hexer - tells the user that a dialog waits
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a dialog that opens while another program is in front is easily missed: a
  notification of windows says so, a click on it brings the dialog to the
  front. the icon in the notification area is there only as long as that.
  the text of a dialog that waits also goes to OnWaiting (the mcp server).
*)
unit uDialogNotice;

{$mode delphi}

interface

uses
  Windows;

const
  // the dialog waits behind another program for this long (ms)
  NOTICE_DELAY = 1000;
  // characters of the text
  NOTICE_LENGTH = 200;

type
  TNoticeStep = (nsNone, nsShow, nsHide);

  { when to show and to hide the notification, without any window }
  TNoticeWatch = class
  private
    FDialog: HWND;
    FBehind, FTold, FShown: Boolean;
    FSince: QWord;
    function Hide: TNoticeStep;
  public
    { from time to time. Dialog: the one that waits, 0 if none; InFront: a window of this
      program is the active one; Working: a script or an ai tool runs. if it does not, only
      a dialog that opens behind counts, not one the user has left. once for each dialog }
    function Step(Now: QWord; Dialog: HWND; InFront, Working: Boolean): TNoticeStep;
  end;

var
  // the setting
  NotifyOfDialogs: Boolean = True;
  // the dialog that waits, as an ai is told of it; called again and again while it does
  OnWaiting: procedure(const Text: string) of object = nil;

// the dialog or message that waits for the user, also one of windows; 0 if none
function WaitingDialog: HWND;
// one line of at most Max characters
function NoticeText(const S: UnicodeString; Max: Integer = NOTICE_LENGTH): UnicodeString;

procedure StartDialogNotice;
procedure StopDialogNotice;

implementation

uses
  Messages, SysUtils, Classes, Forms, ExtCtrls, ShellApi, uVclDialogs, uRun, uLog;

const
  WM_NOTICE = WM_APP + 1;
  NIN_BALLOONUSERCLICK = WM_USER + 5;
  NIIF_USER = 4;
  NIIF_LARGE_ICON = $20;
  WINDOW_CLASS: PWideChar = 'TinyHexerNotice';
  STR_TIP: UnicodeString = 'Tiny Hexer';

resourcestring
  STR_NOTICE = 'Tiny Hexer is waiting';

type
  // shell32 6.0; the record of fpc 3.2.2 has no balloon icon
  TNoticeData = record
    cbSize: DWORD;
    Wnd: HWND;
    uID, uFlags, uCallbackMessage: UINT;
    hIcon: HICON;
    szTip: array[0..127] of WideChar;
    dwState, dwStateMask: DWORD;
    szInfo: array[0..255] of WideChar;
    uVersion: UINT;
    szInfoTitle: array[0..63] of WideChar;
    dwInfoFlags: DWORD;
    guidItem: TGUID;
    hBalloonIcon: HICON;
  end;

  TDialogNotice = class
  private
    FTimer: TTimer;
    FWatch: TNoticeWatch;
    FWindow: HWND;
    FShown: Boolean;
    procedure Tick(Sender: TObject);
    procedure Show(Dialog: HWND);
    procedure Hide;
  public
    constructor Create;
    destructor Destroy; override;
  end;

var
  Notice: TDialogNotice = nil;

function Shell_NotifyIconW(dwMessage: DWORD; var Data: TNoticeData): BOOL; stdcall;
  external 'shell32.dll' name 'Shell_NotifyIconW';

{ TNoticeWatch }

function TNoticeWatch.Hide: TNoticeStep;
begin
  Result := nsNone;
  if FShown then
    Result := nsHide;
  FShown := False;
end;

function TNoticeWatch.Step(Now: QWord; Dialog: HWND; InFront, Working: Boolean): TNoticeStep;
begin
  Result := nsNone;
  if Dialog <> FDialog then
  begin
    Result := Hide;
    FDialog := Dialog;
    FBehind := (Dialog <> 0) and not InFront;
    FTold := False;
    FSince := Now;
    Exit;
  end;
  if Dialog = 0 then
    Exit;
  if InFront then
  begin
    FBehind := False;
    Exit(Hide);
  end;
  if not FBehind and Working then
  begin
    FBehind := True;
    FSince := Now;
  end;
  if FBehind and not FTold and (Now - FSince >= NOTICE_DELAY) then
  begin
    FTold := True;
    FShown := True;
    Result := nsShow;
  end;
end;

function NoticeText(const S: UnicodeString; Max: Integer): UnicodeString;
var
  i: Integer;
begin
  // a line break or several spaces are one space
  Result := '';
  for i := 1 to Length(S) do
    if S[i] > ' ' then
      Result := Result + S[i]
    else if (Result <> '') and (Result[Length(Result)] <> ' ') then
      Result := Result + ' ';
  if (Result <> '') and (Result[Length(Result)] = ' ') then
    SetLength(Result, Length(Result) - 1);
  if Length(Result) <= Max then
    Exit;
  i := Max - 1;
  // not between the halves of a surrogate pair
  if (Result[i] >= #$D800) and (Result[i] <= #$DBFF) then
    Dec(i);
  Result := Copy(Result, 1, i) + #$2026;
end;

function WindowText(Wnd: HWND): UnicodeString;
var
  Buf: array[0..511] of WideChar;
begin
  SetString(Result, PWideChar(@Buf[0]), GetWindowTextW(Wnd, @Buf[0], Length(Buf)));
end;

// a file, folder or printer dialog
function FindSystemDialog(Wnd: HWND; Found: LPARAM): BOOL; stdcall;
var
  Name: array[0..15] of WideChar;
begin
  Result := True;
  if IsWindowVisible(Wnd) and IsWindowEnabled(Wnd) and (GetWindow(Wnd, GW_OWNER) <> 0) and
    (GetClassNameW(Wnd, @Name[0], Length(Name)) > 0) and
    (UnicodeString(PWideChar(@Name[0])) = '#32770') then
  begin
    PHandle(Found)^ := Wnd;
    Result := False;
  end;
end;

function WaitingForm: TCustomForm;
var
  i: Integer;
begin
  for i := 0 to Screen.CustomFormZOrderCount - 1 do
  begin
    Result := Screen.CustomFormsZOrdered[i];
    if (fsModal in Result.FormState) and Result.HandleAllocated and
      IsWindowVisible(Result.Handle) and IsWindowEnabled(Result.Handle) then
      Exit;
  end;
  Result := nil;
end;

function WaitingDialog: HWND;
var
  F: TCustomForm;
begin
  F := WaitingForm;
  if F <> nil then
    Exit(F.Handle);
  Result := 0;
  EnumThreadWindows(GetCurrentThreadId, @FindSystemDialog, LPARAM(@Result));
end;

function InFront: Boolean;
var
  Pid: DWORD;
  Wnd: HWND;
begin
  Wnd := GetForegroundWindow;
  // none for a moment while windows changes it
  if Wnd = 0 then
    Exit(True);
  Pid := 0;
  GetWindowThreadProcessId(Wnd, @Pid);
  Result := Pid = GetCurrentProcessId;
end;

procedure BringToFront;
var
  Wnd: HWND;
begin
  if (Application.MainForm <> nil) and (Application.MainForm.WindowState = wsMinimized) or
    (Application.MainFormHandle <> 0) and IsIconic(Application.MainFormHandle) then
    ShowWindow(Application.MainFormHandle, SW_RESTORE);
  Wnd := WaitingDialog;
  if Wnd = 0 then
    Wnd := Application.MainFormHandle;
  SetForegroundWindow(Wnd);
end;

function NoticeProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM): LRESULT; stdcall;
begin
  if (Msg = WM_NOTICE) and ((L = NIN_BALLOONUSERCLICK) or (L = WM_LBUTTONUP)) then
  begin
    BringToFront;
    Exit(0);
  end;
  Result := DefWindowProcW(Wnd, Msg, W, L);
end;

{ TDialogNotice }

constructor TDialogNotice.Create;
var
  C: TWndClassW;
begin
  C := Default(TWndClassW);
  C.lpfnWndProc := @NoticeProc;
  C.hInstance := HInstance;
  C.lpszClassName := WINDOW_CLASS;
  Windows.RegisterClassW(C);
  FWindow := CreateWindowExW(0, WINDOW_CLASS, nil, 0, 0, 0, 0, 0, HWND(-3) { HWND_MESSAGE }, 0,
    HInstance, nil);
  FWatch := TNoticeWatch.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := 250;
  FTimer.OnTimer := Tick;
end;

destructor TDialogNotice.Destroy;
begin
  FTimer.Free;
  Hide;
  FWatch.Free;
  DestroyWindow(FWindow);
  inherited;
end;

procedure TDialogNotice.Tick(Sender: TObject);
var
  Wnd: HWND;
  F: TCustomForm;
begin
  Wnd := WaitingDialog;
  // nobody is there to answer in batch mode
  case FWatch.Step(GetTickCount64, Wnd, InFront or RunNoUser, RunActive) of
    nsShow:
      if NotifyOfDialogs then
        Show(Wnd);
    nsHide:
      Hide;
  end;
  if (Wnd = 0) or not Assigned(OnWaiting) then
    Exit;
  F := WaitingForm;
  if F <> nil then
    OnWaiting(DialogText(F))
  else
    OnWaiting('the dialog "' + UTF8Encode(WindowText(Wnd)) + '" is open');
end;

// shared: windows keeps it, nothing to free
function ProgramIcon(Metric: Integer): HICON;
var
  Size: Integer;
begin
  Size := GetSystemMetrics(Metric);
  Result := LoadImageW(HInstance, 'MAINICON', IMAGE_ICON, Size, Size, LR_SHARED);
end;

procedure TDialogNotice.Show(Dialog: HWND);
var
  D: TNoticeData;
  F: TCustomForm;
  S: UnicodeString;
begin
  Hide;
  F := WaitingForm;
  if F <> nil then
    S := UTF8Decode(DialogMessage(F))
  else
    S := WindowText(Dialog);
  D := Default(TNoticeData);
  D.cbSize := SizeOf(D);
  D.Wnd := FWindow;
  D.uID := 1;
  D.uFlags := NIF_MESSAGE or NIF_ICON or NIF_TIP or NIF_INFO;
  D.uCallbackMessage := WM_NOTICE;
  D.hIcon := ProgramIcon(SM_CXSMICON);
  // windows refuses all of it if this one has not exactly the large size
  D.hBalloonIcon := ProgramIcon(SM_CXICON);
  D.dwInfoFlags := NIIF_USER or NIIF_LARGE_ICON;
  StrPLCopy(PWideChar(@D.szTip[0]), STR_TIP, High(D.szTip));
  StrPLCopy(PWideChar(@D.szInfoTitle[0]), UTF8Decode(STR_NOTICE), High(D.szInfoTitle));
  StrPLCopy(PWideChar(@D.szInfo[0]), NoticeText(S), High(D.szInfo));
  // without a text windows shows none
  if D.szInfo[0] = #0 then
    D.szInfo[0] := ' ';
  FShown := Shell_NotifyIconW(NIM_ADD, D);
  if not FShown then
    LogFmt(llWarn, 'App', 'no notification of a dialog: %s', [SysErrorMessage(GetLastError)]);
end;

procedure TDialogNotice.Hide;
var
  D: TNoticeData;
begin
  if not FShown then
    Exit;
  FShown := False;
  D := Default(TNoticeData);
  D.cbSize := SizeOf(D);
  D.Wnd := FWindow;
  D.uID := 1;
  Shell_NotifyIconW(NIM_DELETE, D);
end;

procedure StartDialogNotice;
begin
  if Notice = nil then
    Notice := TDialogNotice.Create;
end;

procedure StopDialogNotice;
begin
  FreeAndNil(Notice);
end;

end.
