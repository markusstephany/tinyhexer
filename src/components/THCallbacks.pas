(*
  Tiny Hexer - guard for callbacks called by windows
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  an exception must not leave a function that windows calls (window and
  subclass procedures, hooks, enumerations, redirected imports): under
  64 bit windows ends the program then (0xC000041D). the lcl catches the
  exceptions of its own message delivery, the own callbacks catch theirs
  and call CallbackFailed in the except part; the message is shown a moment
  later the usual way (Application.HandleException: error window, or the
  log file in batch mode). the unit does not use
  Forms (the theme engine uses it and must start before the lcl): it calls
  Classes.ApplicationHandleException, which THThemedForm sets (the base of
  the forms)
*)

unit THCallbacks;

{$mode delphi}

interface

// in the except part of a callback: shows the exception a moment later
procedure CallbackFailed;

implementation

uses
  Windows, SysUtils, Classes;

var
  Pending: string = '';
  PendingHelp: Longint = 0; // its help context, for the help button
  TimerId: UINT_PTR = 0;

procedure ShowLater(Wnd: HWND; Msg: UINT; Id: UINT_PTR; Time: DWORD); stdcall;
var
  S: string;
begin
  try
    if TimerId <> 0 then
      KillTimer(0, TimerId);
    TimerId := 0;
    S := Pending;
    Pending := '';
    if (S = '') or not Assigned(ApplicationHandleException) then
      Exit;
    try
      raise Exception.CreateHelp(S, PendingHelp);
    except
      ApplicationHandleException(nil);
    end;
  except
    // nothing may leave here either
  end;
end;

procedure CallbackFailed;
var
  E: TObject;
begin
  try
    E := ExceptObject;
    if (E is EAbort) or (Pending <> '') then
      Exit;
    PendingHelp := 0;
    if E is Exception then
    begin
      Pending := Exception(E).Message;
      PendingHelp := Exception(E).HelpContext;
    end
    else if Assigned(E) then
      Pending := E.ClassName
    else
      Pending := 'Unknown error';
    if Pending = '' then
      Pending := E.ClassName;
    if TimerId = 0 then
      TimerId := SetTimer(0, 0, 1, @ShowLater);
  except
  end;
end;

end.
