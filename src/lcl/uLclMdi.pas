(*
  Tiny Hexer - mdi client like the vcl
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uLclMdi;

{ mdi client like the vcl.
  the vcl creates the mdi client with WS_EX_CLIENTEDGE (sunken border) and
  WS_GROUP/WS_TABSTOP/MDIS_ALLCHILDSTYLES, the lcl without. the lcl also calls
  CreateWindow on the first access, which sends WM_PARENTNOTIFY to the main
  window; its default handling (DefFrameProc) asks for the client area not set
  yet again, and the lcl creates another one, until windows stops the nesting
  (about 30 empty MDIClient windows). these are removed and the styles are set
  like in delphi, but without the sunken border, which the design has not. }

{$MODE DELPHI}

interface

{ ABack: the colour of the empty workspace behind the child windows }
procedure MDIClientLikeVCL(AMainWnd, AClient: THandle; ABack: DWORD);

{ a new background colour for the workspace (light/dark design): for its
  painting and for the class brush windows fills uncovered parts with }
procedure MDIClientSetBack(AClient: THandle; ABack: DWORD);

implementation

uses
  THCallbacks,
  Windows, CommCtrl, SysUtils, LMessages, Controls, Forms, Menus, THGdi;

{ with a maximized child window the lcl ignores WM_INITMENUPOPUP for every
  first submenu of a menu (it means the menu of the child's icon, at the first
  place of the bar, but checks only the place, not the menu). Those submenus
  (View > Character translation, Tools > Compare) keep the state of their
  actions from before then. Their items are updated here like the lcl does
  for the others; the menu of the child's icon is no item of the main menu. }
function MainFrameSubclass(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM; Id: UINT_PTR;
  RefData: DWORD_PTR): LRESULT; stdcall;
var
  Item: TMenuItem;
  M: TLMessage;
  Maximized: BOOL;
begin
  try
    if (Msg = WM_INITMENUPOPUP) and (HIWORD(LP) = 0) and (LOWORD(LP) = 0) and
      Assigned(Application.MainForm) and (Application.MainForm.Menu <> nil) then
    begin
      Maximized := False;
      if (SendMessage(HWND(RefData), WM_MDIGETACTIVE, 0, LPARAM(@Maximized)) <> 0) and
        Maximized then
      begin
        Item := Application.MainForm.Menu.FindItem(WP, fkHandle);
        if Item <> nil then
        begin
          FillChar(M, SizeOf(M), 0);
          M.Msg := LM_ACTIVATE;
          Item.Dispatch(M);
        end;
      end;
    end;
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, SUBCLASSPROC(@MainFrameSubclass), Id);
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

{ the workspace is painted in the design's window colour (RefData).
  without a child window the mdi client has the focus (the frame passes it on);
  the vcl checks shortcuts for the whole application, the lcl only in the
  focused control, so the keys go to the shortcuts of the main window here }
function MDIClientSubclass(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM; Id: UINT_PTR;
  RefData: DWORD_PTR): LRESULT; stdcall;
var
  R, CR: TRect;
  C: HWND;
  F: TWinControl;
  K: TLMKey;
begin
  try
    if (Msg = WM_KEYDOWN) or (Msg = WM_SYSKEYDOWN) then
    begin
      F := FindControl(GetParent(Wnd));
      if F is TCustomForm then
      begin
        FillChar(K, SizeOf(K), 0);
        if Msg = WM_KEYDOWN then
          K.Msg := LM_KEYDOWN
        else
          K.Msg := LM_SYSKEYDOWN;
        K.CharCode := Word(WP);
        K.KeyData := PtrInt(LP);
        if TCustomForm(F).IsShortcut(K) then
        begin
          Result := 0;
          Exit;
        end;
      end;
    end;
    if Msg = WM_ERASEBKGND then
    begin
      // the workspace in the window colour of the design instead of the grey
      // application workspace colour of windows
      GetClientRect(Wnd, R);
      // not over the child windows: their frames would be painted over
      C := GetWindow(Wnd, GW_CHILD);
      while C <> 0 do
      begin
        if IsWindowVisible(C) then
        begin
          GetWindowRect(C, CR);
          MapWindowPoints(0, Wnd, CR, 2);
          ExcludeClipRect(HDC(WP), CR.Left, CR.Top, CR.Right, CR.Bottom);
        end;
        C := GetWindow(C, GW_HWNDNEXT);
      end;
      FillRgb(HDC(WP), R, COLORREF(RefData));
      Result := 1;
      Exit;
    end;
    Result := DefSubclassProc(Wnd, Msg, WP, LP);
    if Msg = WM_NCDESTROY then
      RemoveWindowSubclass(Wnd, SUBCLASSPROC(@MDIClientSubclass), Id);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

procedure MDIClientLikeVCL(AMainWnd, AClient: THandle; ABack: DWORD);
var
  W, N: HWND;
  Cls: array[0..15] of AnsiChar;
begin
  if (AClient = 0) or (AMainWnd = 0) then
    Exit;
  W := GetWindow(AMainWnd, GW_CHILD);
  while W <> 0 do
  begin
    N := GetWindow(W, GW_HWNDNEXT);
    if (W <> AClient) and (GetClassNameA(W, Cls, SizeOf(Cls)) > 0) and
      (StrIComp(PAnsiChar(@Cls[0]), 'MDIClient') = 0) then
      DestroyWindow(W);
    W := N;
  end;
  SetWindowLong(AClient, GWL_STYLE, GetWindowLong(AClient, GWL_STYLE) or WS_GROUP or
    WS_TABSTOP or MDIS_ALLCHILDSTYLES);
  SetWindowLong(AClient, GWL_EXSTYLE, GetWindowLong(AClient, GWL_EXSTYLE) and not WS_EX_CLIENTEDGE);
  SetWindowPos(AClient, 0, 0, 0, 0, 0, SWP_FRAMECHANGED or SWP_NOMOVE or SWP_NOSIZE or
    SWP_NOZORDER or SWP_NOACTIVATE);
  SetWindowSubclass(AMainWnd, SUBCLASSPROC(@MainFrameSubclass), 2, DWORD_PTR(AClient));
  // the background and the class brush, also when the program starts light
  MDIClientSetBack(AClient, ABack);
end;

procedure MDIClientSetBack(AClient: THandle; ABack: DWORD);
var
  NewBrush: HBRUSH;
begin
  if AClient = 0 then
    Exit;
  // the same subclass again only takes the new reference data
  SetWindowSubclass(AClient, SUBCLASSPROC(@MDIClientSubclass), 1, DWORD_PTR(ABack));
  // windows fills uncovered parts of the work area with the class brush at
  // once, before WM_ERASEBKGND: the same colour (else grey or black flashes).
  // the brush is cached (THGdi) and never deleted: the class MDIClient is
  // shared by all its windows in the process; what SetClassLongPtr gives
  // back is not deleted either (the first time that is COLOR_APPWORKSPACE + 1,
  // no brush)
  NewBrush := CachedBrush(ABack);
  if NewBrush <> 0 then
    SetClassLongPtr(AClient, GCLP_HBRBACKGROUND, LONG_PTR(NewBrush));
  InvalidateRect(AClient, nil, True);
end;

end.
