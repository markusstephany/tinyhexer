(*
  Tiny Hexer - base class of the forms (TMTHForm)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uMTHForm;

{$MODE DELPHI}


interface
uses // lcl has TFormStyle and TFormBorderStyle in Controls
  Windows, Classes, Forms, Messages, LMessages, Controls, uUtils, uPersistence, uWindowSnap, THThemedForm;

type
  { the forms of the program: the common part is in TTHThemedForm, here only
    what needs the program (settings, help, snapping of the windows) }
  TMTHForm = class(TTHThemedForm)
  private
    FWasShown: Boolean; // OnShow ran since the last real closing
    FHideDone: Boolean; // DoHide ran during the current visibility change
    function KeepsState: Boolean;
  protected
    // the section of the settings with its place
    function StateName: string; virtual;
    procedure LoadState; virtual;
    procedure SaveState; virtual;
    procedure UMSaveState(var Msg: TMessage); message UM_SAVESTATE;
    procedure UMLoadState(var Msg: TMessage); message UM_LOADSTATE;
    procedure ShowFormHelp; override;
    procedure DoShow; override;
    procedure DoHide; override;
    procedure DoClose(var Action: TCloseAction); override;
    procedure WMWindowPosChanging(var Message: TWMWindowPosChanging); message WM_WINDOWPOSCHANGING;
    // docking of the tool windows (THDocking)
    procedure DockVisibleChanged(var Message: TLMessage); message CM_VISIBLECHANGED;
    procedure DockSysCommand(var Message: TWMSysCommand); message WM_SYSCOMMAND;
    procedure TextChanged; override;
    // False for a form that closes by itself without the user (print preview
    // with AutoPrint): it is shown in AI scripts and /BATCH too
    function WaitsForUser: Boolean; virtual;
  public
    { a tool window: what is set in it (TToolWindow.Values), without its place. LoadValues
      also while it is shown }
    procedure LoadValues; virtual;
    procedure SaveValues; virtual;
    // AI scripts (run_script) and /BATCH: a form waiting for the user is not
    // shown, it is answered with Cancel and a DIALOG line goes to the log
    function ShowModal: Integer; override;
    function StoredRect(out R: TRect): Boolean;
  end;

function EnumFormWindows(var Index: Integer; var wnd: HWND; var Bounds: TRect): boolean;

implementation
uses
  SysUtils, THDocking;

{ TMTHForm }

procedure TMTHForm.ShowFormHelp;
begin
  Help_Jump(ClassName);
end;

function TMTHForm.WaitsForUser: Boolean;
begin
  Result := True;
end;

function TMTHForm.ShowModal: Integer;
var
  What: string;
begin
  if WaitsForUser then
  begin
    What := Trim(Caption);
    if What = '' then
      What := ClassName;
    if ScriptNoDialog(What) then
    begin
      ModalResult := mrCancel;
      Exit(mrCancel);
    end;
  end;
  Result := inherited ShowModal;
end;

function EnumFormWindows(var Index: Integer; var wnd: HWND; var Bounds: TRect): boolean;
begin
  Result := False;
  while Index < Screen.FormCount do
  begin
    with Screen.Forms[Index] do
      // only the windows to be seen (the lcl keeps hidden forms, a handle
      // is not made for them here); docked ones and mdi children are child
      // windows
      if HandleAllocated and IsSnapTarget(Handle) then
      begin
        wnd := Handle;
        GetWindowRect(wnd, Bounds);
        Result := True;
      end;
    Inc(Index);
    if Result then
      Exit;
  end;
end;

var
  OverwriteWinPosChange: boolean = False;

procedure NotifyFormPosChange(var X,Y: integer; const DeltaX, DeltaY: integer);
var
  i: Integer;
  MaxdX, MaxdY: integer;
  r: TRect;
  w: HWND;
begin
  if (DeltaX <> 0) or (DeltaY <> 0) then
  begin
    OverwriteWinPosChange := True;
    try
      MaxdX := DeltaX;
      MaxdY := DeltaY;
      i := 0;
      while EnumFormWindows(i,w,r) do
        if w <> Application.MainForm.Handle then
          with r do
          begin
            // check maxdx and maxdy
            if Right - MaxdX < (Screen.WorkAreaLeft+16) then
              MaxDX := Right - (Screen.WorkAreaLeft+16);
            if Top - MaxdY < (Screen.WorkAreaTop-8) then
              MaxDY := Top -(Screen.WorkAreaTop-8);
            if Left - MaxdX > (Screen.WorkAreaRect.Right -12) then
              MaxDX := Left -(Screen.WorkAreaRect.Right -12);
            if Top - MaxdY > (Screen.WorkAreaRect.Bottom -8) then
              MaxDY := Top -(Screen.WorkAreaRect.Bottom -8);
          end;
      if (DeltaX <0) <> (MaxDX <0) then
        MaxDX := 0;
      if (DeltaY <0) <> (MaxDY <0) then
        MaxDY := 0;
      if (MaxDX <> 0) or (MaxDY <> 0) then
      begin
        i := 0;
        while EnumFormWindows(i,w,r) do
          if w <> Application.MainForm.Handle then
            SetWindowPos(w, 0, r.Left-MaxdX, r.Top-MaxdY,0,0, SWP_NOACTIVATE or SWP_NOOWNERZORDER or SWP_NOSENDCHANGING or SWP_NOSIZE or SWP_NOZORDER);
      end;
      if MaxdX <> DeltaX then
         X := X-MaxDX + DeltaX;
      if MaxdY <> DeltaY then
         Y := Y-MaxDY + DeltaY;
    finally
      OverwriteWinPosChange := False;
    end;
  end;
end;

procedure TMTHForm.WMWindowPosChanging(var Message: TWMWindowPosChanging);
var
  WR: TRect; // the outer size of the window, like the vcl
begin
  if OverwriteWinPosChange then
    Exit;
  // docked tool windows (Parent <> nil) do not snap
  if (FormStyle <> fsMDIChild) and (Parent = nil) and KeyPressed(VK_SHIFT) then
  begin
    // the lcl gives the client size as Width and Height of a form
    GetWindowRect(Handle, WR);
    // the main window does not snap, it takes the others along
    if Self <> Application.MainForm then
      with Message.WindowPos^ do
        SnapWindowPos(Handle, x, y, cx, cy, EnumFormWindows);
    inherited;
    if (self = Application.Mainform) and (GetForegroundWindow = self.Handle) then
      with Message.WindowPos^ do
        // notify all child windows so that they change their position
        if (cx = WR.Right - WR.Left) and (cy = WR.Bottom - WR.Top) then
          NotifyFormPosChange(x, y, WR.Left-x, WR.Top-y)
  end
  else
    inherited;
end;

function TMTHForm.KeepsState: Boolean;
begin
  // only the floating tool windows remember where they were; dialogs open
  // centred in their designed size each time, as in windows 11
  Result := (BorderStyle <> bsDialog) and (FormStyle <> fsMDIChild)
    and not (fsModal in FormState) and (Parent = nil);
end;

function TMTHForm.StateName: string;
begin
  Result := Name;
end;

function TMTHForm.StoredRect(out R: TRect): Boolean;
begin
  Result := StoredWindowRect(StateName, R);
end;

procedure TMTHForm.LoadState;
begin
  if KeepsState then
  begin
    LoadWindowState(Handle, StateName);
    Process_Messages;
  end;
end;

procedure TMTHForm.SaveState;
begin
  if KeepsState then
    SaveWindowState(Handle, StateName, WindowState, Visible);
end;

procedure TMTHForm.LoadValues;
begin
end;

procedure TMTHForm.SaveValues;
begin
end;

procedure TMTHForm.UMLoadState(var Msg: TMessage);
begin
  LoadState;
end;

procedure TMTHForm.UMSaveState(var Msg: TMessage);
begin
  SaveState;
end;


procedure TMTHForm.DoShow;
begin
  if FWasShown then
  begin
    { still open, only shown again because the docking moved it into
      another pane (pinning, auto hide, as tab, ...): no OnShow, the
      structure viewer would run its script again and the calculator would
      lose its input. the lcl reports such a move only as showing, not as
      hiding, so it is decided here and in DoHide by Visible }
    ToolDock.AddSysMenu(Self);
    if Assigned(NotifyLink) then
      NotifyLink(lnFormShown, Self);
    Exit;
  end;
  FWasShown := True;
  LoadState;
  inherited;
  ToolDock.AddSysMenu(Self);
  // showing (here) and a real hiding (DoHide, not for a move of the
  // docking) are reported as lnFormShown; the main window keeps the menu
  // checks of the tool windows from it
  if Assigned(NotifyLink) then
    NotifyLink(lnFormShown, Self);
end;

procedure TMTHForm.DockVisibleChanged(var Message: TLMessage);
begin
  FHideDone := False;
  inherited; // hidden while showing: DoHide runs in here
  if not Visible and not ToolDock.Moving then
  begin
    // closed for real while not showing (its pane or host hidden, an auto
    // hidden pane not armed yet, or moved into a hidden host while the lcl
    // still says Showing): the lcl sends no DoHide then
    if not FHideDone and not (csDestroying in ComponentState) then
    begin
      // guarded like the lcl guards DoHide (TCustomForm.CMShowingChanged)
      try
        if FWasShown then
          SaveState;
        FWasShown := False;
        if Assigned(NotifyLink) then
          NotifyLink(lnFormShown, Self);
      except
        if not HandleShowHideException then
          raise;
      end;
    end;
    FWasShown := False;
  end;
  if Parent <> nil then
    ToolDock.FormVisibleChanged(Self);
end;

procedure TMTHForm.TextChanged;
begin
  inherited;
  if Parent <> nil then
    ToolDock.TitleChanged(Self);
end;

procedure TMTHForm.DockSysCommand(var Message: TWMSysCommand);
begin
  if ToolDock.SysCommand(Self, Message.CmdType) then
    Message.Result := 0
  else
    inherited;
end;

procedure TMTHForm.DoClose(var Action: TCloseAction);
begin
  SaveState;
  inherited;
end;
procedure TMTHForm.DoHide;
begin
  // see DoShow: hidden only for a move, it stays open
  if FWasShown and (Visible or ToolDock.Moving) then
    Exit;
  FWasShown := False;
  FHideDone := True;
  SaveState;
  inherited;
  // see DoShow
  if Assigned(NotifyLink) then
    NotifyLink(lnFormShown, Self);
end;



end.
