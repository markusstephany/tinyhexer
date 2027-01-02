(*
  Tiny Hexer - what a command may do for whoever calls it
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a script calls a menu command as EXTERN "CMD.<name>" (without "ac"), and
  functions of the program by name. before one of them runs,
  the permission for what it was registered with is asked here (uPermit), so
  that the question does not come in the middle of its work. which command a
  name means is resolved in the same place as for the execution (uCmdNames).

  what a command of the program does to a target that is not known yet (a
  dialog asks for the file) is left to the gate, which knows it. an
  unknown command and one of another window ("CMD.<window>.<name>") ask even if
  nothing is known about them.
*)
unit uCmdPermit;

{$mode objfpc}{$H+}

interface

uses
  uCmdEffect, uCmdCatalog;

const
  // a gate asks for these where they happen, with the target
  GATED_EFFECTS = [ceFileRead, ceFileWrite, ceFileDelete, ceNetRead,
    ceDriveRead, ceDriveWrite, ceProcessRead, ceProcessWrite, ceRegRead,
    ceRegWrite, ceScriptSettingsWrite, ceSharedSettingsRead, ceSharedSettingsWrite,
    ceClipRead, ceClipWrite, ceRunProgram, ceLoadDll, cePrint];

{ EXTERN Name with Args. raises EPermitDenied. only needed while somebody acts
  who may not do everything (PermitLimited) }
procedure CmdPermit(const Name: string; const Args: array of string);
// a script function; What: 'Function X' or 'Set X'
procedure FuncPermit(const What: string; Effects: TCmdEffects);

implementation

uses
  SysUtils, uCmdMenu, uCmdNames, uPermit;

procedure Add(var Calls: TCmdCalls; const Call: TCmdCall);
begin
  SetLength(Calls, Length(Calls) + 1);
  Calls[High(Calls)] := Call;
end;

procedure CmdPermit(const Name: string; const Args: array of string);
const
  // these are the same for every target
  NO_TARGET = [ceClipRead, ceClipWrite, cePrint];
  FILE_EFFECTS = [ceFileRead, ceFileWrite, ceFileDelete, ceNetRead];
var
  Ref: TCmdRef;
  What: string;
  Calls: TCmdCalls;
  Call: TCmdCall;
begin
  What := 'Command ' + Name;
  Calls := nil;
  if not SameText(Copy(Name, 1, 4), 'CMD.') then
  begin
    PermitStep(What, Calls);
    Exit;
  end;
  Ref := CmdResolve(Copy(Name, 5, MaxInt));
  if Ref.Kind = crkUnknown then
  begin
    PermitStep(What, nil);
    Exit;
  end;
  for Call in CmdCalls(Ref.Info, Args) do
    // a possible one without target (export to a file or to the clipboard):
    // its gate asks where it really happens
    if (Call.Effect in NO_TARGET) and not (Call.Effect in Ref.Info.Always) then
      Continue
    // no file ('::clipboard', '::current'): what it stands for has its own gate
    else if (Call.Effect in FILE_EFFECTS) and (Copy(Call.Target, 1, 2) = '::') then
      Continue
    else if (Call.Target <> '') or not (Call.Effect in GATED_EFFECTS - NO_TARGET) then
      Add(Calls, Call);
  if Ref.Kind = crkWindow then
  begin
    // asked in any case, one question with all of it
    for Call in Calls do
      if PermitAnswer(Call) <> paAllow then
      begin
        PermitStep(What, Calls);
        Exit;
      end;
    PermitStep(What, nil);
  end
  else if Calls <> nil then
    PermitStep(What, Calls);
end;

procedure FuncPermit(const What: string; Effects: TCmdEffects);
var
  E: TCmdEffect;
  Calls: TCmdCalls;
  Call: TCmdCall;
begin
  Calls := nil;
  for E in Effects do
    if not (E in GATED_EFFECTS) then
    begin
      Call.Effect := E;
      Call.Target := '';
      Add(Calls, Call);
    end;
  if Calls <> nil then
    PermitStep(What, Calls);
end;

end.
