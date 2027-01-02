(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ an exception in a callback that windows calls must not leave it (under
  64 bit windows ends the program then): THCallbacks takes it and shows it
  a moment later through ApplicationHandleException }
unit tcCallbacks;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Forms, fpcunit, testregistry, THCallbacks;

type
  TTestCallbacks = class(TTestCase)
  private
    FShown: string;
    FHelp: Longint;
    procedure Handler(Sender: TObject);
  published
    procedure ExceptionShownLater;
  end;

implementation

var
  Calls: Integer;

function RaisingEnum(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  try
    Inc(Calls);
    raise Exception.CreateHelp('callback test', 2005);
  except
    CallbackFailed;
    Result := False;
  end;
end;

procedure TTestCallbacks.Handler(Sender: TObject);
begin
  if ExceptObject is Exception then
  begin
    FShown := Exception(ExceptObject).Message;
    FHelp := Exception(ExceptObject).HelpContext;
  end;
end;

procedure TTestCallbacks.ExceptionShownLater;
var
  Old: procedure(Sender: TObject) of object;
  I: Integer;
begin
  Old := ApplicationHandleException;
  ApplicationHandleException := Handler;
  try
    FShown := '';
    Calls := 0;
    EnumWindows(@RaisingEnum, 0);
    AssertEquals('the callback ran once and stopped the enumeration', 1, Calls);
    AssertEquals('not shown inside the callback', '', FShown);
    for I := 1 to 50 do
    begin
      Application.ProcessMessages;
      if FShown <> '' then
        Break;
      Sleep(10);
    end;
    AssertEquals('shown afterwards', 'callback test', FShown);
    AssertEquals('with its help', 2005, FHelp);
  finally
    ApplicationHandleException := Old;
  end;
end;

initialization
  RegisterTest(TTestCallbacks);
end.
