(*
  Tiny Hexer - the visible frame of a top level window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uVisibleFrame;

(* the visible frame of a top level window.

   since windows vista (with the desktop window manager), GetWindowRect of a
   sizeable window includes an invisible border for resizing with the mouse,
   on windows 10 and 11 about 7 pixels at the left, right and bottom. windows
   that snap to each other by GetWindowRect stay apart by that border.
   DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS) gives the visible frame. *)

{$mode delphi}

interface

uses
  Windows;

// the visible frame of a window in screen coordinates; without the desktop
// window manager the same as GetWindowRect
function GetVisibleWindowRect(Wnd: HWND; out R: TRect): boolean;

// the invisible border of a window: how far each side of GetWindowRect lies
// outside of the visible frame (all 0 without the desktop window manager)
procedure GetInvisibleBorder(Wnd: HWND; out Border: TRect);

implementation

uses
  THSysDll;

const
  DWMWA_EXTENDED_FRAME_BOUNDS = 9;

type
  TDwmGetWindowAttribute = function(hwnd: HWND; dwAttribute: DWORD;
    pvAttribute: Pointer; cbAttribute: DWORD): HRESULT; stdcall;

var
  DwmLib: HMODULE = 0;
  DwmGetWindowAttribute: TDwmGetWindowAttribute = nil;
  DwmLoaded: boolean = False;

procedure LoadDwm;
begin
  if DwmLoaded then
    Exit;
  DwmLoaded := True;
  DwmLib := LoadSystemDll('dwmapi.dll');
  if DwmLib <> 0 then
    DwmGetWindowAttribute := TDwmGetWindowAttribute(GetProcAddress(DwmLib,
      'DwmGetWindowAttribute'));
end;

function GetVisibleWindowRect(Wnd: HWND; out R: TRect): boolean;
var
  W: TRect;
begin
  Result := GetWindowRect(Wnd, W);
  R := W;
  if not Result then
    Exit;
  LoadDwm;
  if Assigned(DwmGetWindowAttribute) and
    (DwmGetWindowAttribute(Wnd, DWMWA_EXTENDED_FRAME_BOUNDS, @R, SizeOf(R)) = S_OK) then
  begin
    // an empty or odd answer (hidden or minimized window) is not used
    if (R.Right <= R.Left) or (R.Bottom <= R.Top) or (R.Left < W.Left) or
      (R.Top < W.Top) or (R.Right > W.Right) or (R.Bottom > W.Bottom) then
      R := W;
  end;
end;

procedure GetInvisibleBorder(Wnd: HWND; out Border: TRect);
var
  W, V: TRect;
begin
  FillChar(Border, SizeOf(Border), 0);
  if GetWindowRect(Wnd, W) and GetVisibleWindowRect(Wnd, V) then
  begin
    Border.Left := V.Left - W.Left;
    Border.Top := V.Top - W.Top;
    Border.Right := W.Right - V.Right;
    Border.Bottom := W.Bottom - V.Bottom;
  end;
end;

finalization
  if DwmLib <> 0 then
    FreeLibrary(DwmLib);
end.
