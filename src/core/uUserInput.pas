(*
  Tiny Hexer - whether the user is doing something just now
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  for the warning of uPermit: a hook sees every message the main thread takes
  from its queue. the program works on a message until the same message loop
  takes the next one. a loop inside (a dialog, a long command that lets the
  window paint) has its messages deeper on the stack, so the place on the stack
  tells which one is still worked on.
*)
unit uUserInput;

{$mode objfpc}{$H+}

interface

procedure UserInputStart;
procedure UserInputStop;

implementation

uses
  Windows, Messages, uPermit;

type
  TTaken = record
    Place: PtrUInt;   // on the stack, a smaller one is deeper
    Input: Boolean;
  end;

var
  Hook: HHOOK = 0;
  Taken: array of TTaken;

function IsInput(Msg: UINT): Boolean;
begin
  case Msg of
    WM_KEYFIRST..WM_KEYLAST, WM_COMMAND, WM_SYSCOMMAND, WM_MENUCOMMAND,
    WM_LBUTTONDOWN..WM_MOUSELAST, WM_NCLBUTTONDOWN..WM_NCMBUTTONDBLCLK,
    WM_HOTKEY:
      Result := True;
  else
    Result := False;
  end;
end;

procedure Take(APlace: PtrUInt; AInput: Boolean);
var
  n: Integer;
begin
  // the loops inside have ended, and this one is done with its message
  n := Length(Taken);
  while (n > 0) and (Taken[n - 1].Place <= APlace) do
    Dec(n);
  SetLength(Taken, n + 1);
  Taken[n].Place := APlace;
  Taken[n].Input := AInput;
end;

function GetMsgHook(Code: LongInt; W: WPARAM; L: LPARAM): LRESULT; stdcall;
var
  Here: Byte;
begin
  if (Code = HC_ACTION) and (W and PM_REMOVE <> 0) then
    Take(PtrUInt(@Here), IsInput(PMsg(L)^.message));
  Result := CallNextHookEx(Hook, Code, W, L);
end;

function InputActive: Boolean;
var
  T: TTaken;
begin
  for T in Taken do
    if T.Input then
      Exit(True);
  Result := False;
end;

procedure UserInputStart;
begin
  if Hook <> 0 then
    Exit;
  Hook := SetWindowsHookEx(WH_GETMESSAGE, @GetMsgHook, 0, GetCurrentThreadId);
  if Hook <> 0 then
    UserInputActive := @InputActive;
end;

procedure UserInputStop;
begin
  UserInputActive := nil;
  if Hook <> 0 then
    UnhookWindowsHookEx(Hook);
  Hook := 0;
  Taken := nil;
end;

finalization
  UserInputStop;

end.
