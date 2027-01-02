(*
  Tiny Hexer - every action describes itself
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  every action of the main window and of the windows with commands for scripts
  has to be registered in the command catalog (uCmdMenu, CmdAddWindow). one that
  is missing works for the user, but no script reaches it
*)
unit uCmdActions;

{$mode objfpc}{$H+}

interface

uses
  ActnList;

{ the actions (ac<name>) that nobody registered, separated by blanks; also logged
  as an error. Window without "fm", '' for the main window }
function CmdMissingActions(List: TCustomActionList; const Window: string): string;

implementation

uses
  SysUtils, uCmdCatalog, uLog;

function CmdMissingActions(List: TCustomActionList; const Window: string): string;
var
  i: Integer;
  S: string;
  Info: TCmdInfo;
begin
  Result := '';
  for i := 0 to List.ActionCount - 1 do
  begin
    S := List.Actions[i].Name;
    if Copy(S, 1, 2) <> 'ac' then
      Continue;
    Delete(S, 1, 2);
    if Window <> '' then
      S := Window + '.' + S;
    if not CmdCatalog.Find(csMenu, S, Info) then
      Result := Result + S + ' ';
  end;
  Result := Trim(Result);
  if Result <> '' then
    Log(llError, 'Commands', 'not described, no script can call them: ' + Result);
end;

end.
