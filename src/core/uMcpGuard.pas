(*
  Tiny Hexer - questions to the user for an AI tool
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  what the permission gate (uPermit) asks the user while an ai tool acts,
  without forms, so that the unit tests
  reach the rules: the answer comes through McpAskUser (the dialog in
  uMcpTools).
*)
unit uMcpGuard;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, uCmdCatalog, uPermit;

type
  // maAllowAll: the rest of a script; maAllowFolder: an ai tool until it disconnects
  TMcpAnswer = (maDeny, maAllow, maAllowAll, maAllowFolder);
  { ATitle: the first paragraph ('' for none); OfferMore: also maAllowAll for a
    script, maAllowFolder for an ai tool }
  TMcpAsk = function(const ATitle, AText: string; OfferMore: Boolean): TMcpAnswer;

const
  // questions for one script; after that every step is denied without asking
  MCP_GUARD_MAX_QUESTIONS = 30;
  // %s: the client (McpClientName)
  MCP_ACT_TITLE = '%s wants to act outside the editor.';
  MCP_WANTS = '%s wants to %s';
  MCP_FROM_SCRIPT = '%s (with a script)';
  MCP_FOLDER_HINT = 'With "Allow for this folder until disconnected" it and its scripts may %s "%s" ' +
    'without asking, but not in the folders below, until it disconnects or Tiny Hexer ends.';

var
  { asks the user; unset means deny. set by uMcpTools, a fake in the tests }
  McpAskUser: TMcpAsk = nil;
  // the same for a script without ai tool; unset means deny
  ScriptAskUser: TMcpAsk = nil;

{ an ai tool starts: no answers so far. AScript: it runs a script }
procedure McpGuardBegin(AScript: Boolean = True);
{ the script has ended: the questions and answers, one per line ('' for
  none); the guard asks no more }
function McpGuardEnd: string;
{ asks the user. ATitle, AText: the question; AWhat: the same for the answer to the ai
  tool; Answer: what the user or the guard said, uPermit writes it to the log.
  AFolder: offers to allow a folder. only maAllowFolder if it was offered }
function McpScriptGuard(const ATitle, AText, AWhat: string; AFolder: Boolean;
  out Answer: string): TMcpAnswer;
// for PermitAsk
function McpPermitAsk(const Actor: TActor; const Text: string;
  const Calls: TCmdCalls; out Answer: string): Boolean;

implementation

uses
  uMcpText, uMcpConnection, uCmdEffect;

var
  GuardScript: Boolean = False;   // a script runs, not another tool
  GuardLog: TStringList = nil;    // the questions and answers, for the ai tool
  GuardAsked: Integer = 0;        // questions so far for the script that runs

procedure McpGuardBegin(AScript: Boolean);
begin
  GuardScript := AScript;
  GuardAsked := 0;
  FreeAndNil(GuardLog);
  GuardLog := TStringList.Create;
end;

function McpGuardEnd: string;
begin
  Result := '';
  if Assigned(GuardLog) then
    Result := TrimRight(GuardLog.Text);
  FreeAndNil(GuardLog);
  GuardScript := False;
  GuardAsked := 0;
end;

function McpScriptGuard(const ATitle, AText, AWhat: string; AFolder: Boolean;
  out Answer: string): TMcpAnswer;

  // for the ai tool (GuardLog) and the log
  procedure Say(const S: string);
  begin
    Answer := S;
    if Assigned(GuardLog) then
      GuardLog.Add(McpGuardText(AWhat) + ': ' + S);
  end;

begin
  Result := maDeny;
  // e.g. a moved cursor: a question would come out of nowhere, and often
  if InEventOf(akAi) then
  begin
    Say('denied without asking (a module wants it on an event)');
    Exit;
  end;
  Inc(GuardAsked);
  if GuardAsked > MCP_GUARD_MAX_QUESTIONS then
  begin
    Say('denied without asking (more than ' +
      IntToStr(MCP_GUARD_MAX_QUESTIONS) + ' questions for this script)');
    Exit;
  end;
  if Assigned(McpAskUser) then
    Result := McpAskUser(ATitle, AText, AFolder);
  if (Result = maAllowAll) or (Result = maAllowFolder) and not AFolder then
    Result := maDeny;
  case Result of
    maAllow:
      Say('allowed by the user');
    maAllowFolder:
      Say('allowed by the user, and this folder until disconnected');
  else
    Say('denied by the user');
  end;
end;

// the question of an ai tool
function AskForAi(const Text, AHint: string; const Calls: TCmdCalls; out Answer: string): Boolean;
const
  VERBS: array[Boolean, Boolean] of string = (('', 'write files, also existing ones, in'),
    ('read all files in', 'read and write all files in'));
var
  Id, Client, Folder, Title, Body, Hint: string;
  C: TCmdCall;
  Reads, Writes: Boolean;
  Said: TMcpAnswer;
begin
  Id := AiConnection;
  // one folder for all of it, or none
  Folder := '';
  Reads := False;
  Writes := False;
  if (Id <> '') and (Calls <> nil) then
  begin
    Folder := PermitFolder(Calls[0]);
    for C in Calls do
    begin
      if not SameText(PermitFolder(C), Folder) then
        Folder := '';
      Reads := Reads or (C.Effect = ceFileRead);
      Writes := Writes or (C.Effect = ceFileWrite);
    end;
  end;
  Client := McpClientName(Id);
  if GuardScript then
    Client := Format(MCP_FROM_SCRIPT, [Client]);
  if (Calls <> nil) and (Text = PermitText('', Calls)) then
  begin
    Title := '';
    Body := Format(MCP_WANTS, [Client, LowerCase(Copy(Text, 1, 1)) + Copy(Text, 2, MaxInt)]);
  end
  else
  begin
    Title := Format(MCP_ACT_TITLE, [Client]);
    Body := McpGuardText(Text);
  end;
  Hint := AHint;
  if Folder <> '' then
    Hint := Hint + LineEnding + LineEnding + Format(MCP_FOLDER_HINT, [VERBS[Reads, Writes],
      McpGuardText(Folder)]);
  Said := McpScriptGuard(Title, Body + Hint, Text, Folder <> '', Answer);
  Result := Said <> maDeny;
  if Said = maAllowFolder then
    for C in Calls do
      McpAllowFolder(Id, C.Effect, Folder);
end;

function McpPermitAsk(const Actor: TActor; const Text: string;
  const Calls: TCmdCalls; out Answer: string): Boolean;
var
  C: TCmdCall;
  Hint, Head: string;
  Powerful, Dll: Boolean;
begin
  Answer := '';
  Hint := '';
  Powerful := False;
  Dll := False;
  for C in Calls do
  begin
    Powerful := Powerful or IsPowerful(C);
    Dll := Dll or (C.Effect = ceLoadDll);
    if (C.Effect = ceFileWrite) and IsLocalPath(C.Target) and FileExists(C.Target) then
    begin
      Hint := LineEnding + LineEnding + 'This file exists and will be changed';
      if C.Backup <> '' then
        Hint := Hint + ' (backup ' + McpGuardText(ExtractFileName(C.Backup)) + ')';
      Hint := Hint + '.';
    end;
  end;
  if Dll then
    Hint := LineEnding + LineEnding + 'Allow all dll calls until the script ends?';
  if ActorActs(akAi) then
    Exit(AskForAi(Text, Hint, Calls, Answer));
  if Dll then
    Head := 'The script "%s" wants to call functions of dlls. With this it can do ' +
      'everything that Tiny Hexer can do.'
  else if Powerful then
    Head := 'The script "%s" wants to change files of Tiny Hexer itself.'
  else
    Head := 'The script "%s" wants to act outside the editor.';
  if not Assigned(ScriptAskUser) then
    Exit(False);
  case ScriptAskUser(Format(Head, [McpGuardText(Actor.Name)]), Text + Hint, not Powerful) of
    maAllow:
      Result := True;
    maAllowAll:
      begin
        Result := not Powerful;
        if Result then
        begin
          PermitRestOfScript;
          Answer := 'allowed by the user, and all further steps of this script';
        end;
      end;
  else
    Result := False;
  end;
end;

finalization
  FreeAndNil(GuardLog);

end.
