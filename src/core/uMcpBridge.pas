(*
  Tiny Hexer - mcp: which running Tiny Hexer the bridge thmcp talks to
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the two tools of the bridge itself, list_instances and use_instance, and the
  choice. only texts, no files and no connections. no LCL (see uMcpShared)
*)
unit uMcpBridge;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, uMcpShared;

const
  TOOL_LIST_INSTANCES = 'list_instances';
  TOOL_USE_INSTANCE = 'use_instance';

type
  TMcpInstances = array of TMcpInstance;
  // mpNone: none is running; mpAsk: the ai has to choose one
  TMcpPick = (mpFound, mpNone, mpAsk);

procedure McpSortByNumber(var List: TMcpInstances);
{ the one that gets a message. Chosen: the process id of use_instance, 0: none
  yet. IsCall: a tool call. it never goes to one the ai may not mean: with several
  the ai has to choose, and when the chosen one has ended, too. everything else
  (tools/list, ping) is the same in all of them }
function McpPick(const List: TMcpInstances; Chosen: Cardinal; IsCall: Boolean;
  out Index: Integer): TMcpPick;
// index of this number, -1: none
function McpIndexOfNumber(const List: TMcpInstances; Number: Integer): Integer;

// True for tools/call: the name of the tool and the argument "number" (0: none)
// Number: the argument of this name, 0 if it is none or too large: no instance has it
function McpToolCall(const Body: string; out Name: string; out Number: Integer): Boolean;
// the answer to the tool call in Body; '' if it has no id
function McpToolAnswer(const Body, Text: string; IsError: Boolean): string;
// adds the tools and what to know about them to an answer of Tiny Hexer
function McpAddBridge(const Answer: string): string;

{ the text of list_instances. Editors: the answers to list_editors, '' for one
  that did not answer }
function McpInstanceList(const List: TMcpInstances; Chosen: Cardinal;
  const Editors: array of string): string;
// why the call was not carried out: the text for mpAsk
function McpAskText(Chosen: Cardinal; const InstanceList: string): string;

implementation

const
  BRIDGE_TOOLS =
    '[{"name":"list_instances","description":"Lists the running Tiny Hexer programs: number, name ' +
      '(usually the open workspace), the files open in each, the active one, and which is chosen.",' +
      '"inputSchema":{"type":"object","properties":{}}},' +
    '{"name":"use_instance","description":"Chooses the running Tiny Hexer that all further tool calls go to. ' +
      'Needed only when several are running, and again when the chosen one has ended.",' +
      '"inputSchema":{"type":"object","properties":{' +
        '"number":{"type":"integer","description":"The number from list_instances"}},' +
      '"required":["number"]}}]';
  BRIDGE_INSTRUCTIONS = ' If several Tiny Hexer are running, choose one with use_instance ' +
    '(see list_instances) before the other tools.';

procedure McpSortByNumber(var List: TMcpInstances);
var
  i, k: Integer;
  T: TMcpInstance;
begin
  for i := 1 to High(List) do
  begin
    T := List[i];
    k := i;
    while (k > 0) and (List[k - 1].Number > T.Number) do
    begin
      List[k] := List[k - 1];
      Dec(k);
    end;
    List[k] := T;
  end;
end;

function McpPick(const List: TMcpInstances; Chosen: Cardinal; IsCall: Boolean;
  out Index: Integer): TMcpPick;
var
  i: Integer;
begin
  Index := -1;
  if Length(List) = 0 then
    Exit(mpNone);
  for i := 0 to High(List) do
    if (List[i].Pid = Chosen) and (Chosen <> 0) then
      Index := i;
  if (Index < 0) and ((Chosen = 0) and (Length(List) = 1) or not IsCall) then
    Index := 0;
  if Index < 0 then
    Result := mpAsk
  else
    Result := mpFound;
end;

function McpIndexOfNumber(const List: TMcpInstances; Number: Integer): Integer;
begin
  Result := High(List);
  while (Result >= 0) and (List[Result].Number <> Number) do
    Dec(Result);
end;

// nil if it is no object
function ObjectOf(const S: string): TJSONObject;
var
  D: TJSONData;
begin
  Result := nil;
  try
    D := GetJSON(S);
  except
    Exit;
  end;
  if D is TJSONObject then
    Result := TJSONObject(D)
  else
    D.Free;
end;

function SubObject(O: TJSONObject; const Name: string): TJSONObject;
begin
  Result := nil;
  if (O <> nil) and (O.Find(Name) is TJSONObject) then
    Result := O.Objects[Name];
end;

function McpToolCall(const Body: string; out Name: string; out Number: Integer): Boolean;
var
  O, P: TJSONObject;
  F: Double;
begin
  Name := '';
  Number := 0;
  O := ObjectOf(Body);
  try
    Result := (O <> nil) and (O.Find('method') is TJSONString) and
      (O.Strings['method'] = 'tools/call');
    P := SubObject(O, 'params');
    if not Result or (P = nil) then
      Exit;
    if P.Find('name') is TJSONString then
      Name := P.Strings['name'];
    P := SubObject(P, 'arguments');
    if (P <> nil) and (P.Find('number') is TJSONNumber) then
    begin
      F := P.Floats['number'];
      if Abs(F) <= MaxInt then
        Number := Round(F);
    end;
  finally
    O.Free;
  end;
end;

function McpToolAnswer(const Body, Text: string; IsError: Boolean): string;
var
  O, A: TJSONObject;
begin
  Result := '';
  O := ObjectOf(Body);
  if O = nil then
    Exit;
  A := nil;
  try
    if O.Find('id') = nil then
      Exit;
    A := TJSONObject.Create(['jsonrpc', '2.0', 'id', O.Find('id').Clone, 'result',
      TJSONObject.Create(['content', TJSONArray.Create([
        TJSONObject.Create(['type', 'text', 'text', Text])]), 'isError', IsError])]);
    Result := A.AsJSON;
  finally
    A.Free;
    O.Free;
  end;
end;

function McpAddBridge(const Answer: string): string;
var
  O, R: TJSONObject;
  T: TJSONArray;
begin
  Result := Answer;
  O := ObjectOf(Answer);
  try
    R := SubObject(O, 'result');
    if R = nil then
      Exit;
    if R.Find('tools') is TJSONArray then
    begin
      T := GetJSON(BRIDGE_TOOLS) as TJSONArray;
      try
        while T.Count > 0 do
          R.Arrays['tools'].Add(T.Extract(0));
      finally
        T.Free;
      end;
    end
    else if R.Find('instructions') is TJSONString then
      R.Strings['instructions'] := R.Strings['instructions'] + BRIDGE_INSTRUCTIONS
    else
      Exit;
    Result := O.AsJSON;
  finally
    O.Free;
  end;
end;

// the editors in the answer to list_editors; nil: none
function EditorsOf(const Answer: string): TJSONArray;
var
  O, R: TJSONObject;
  D: TJSONData;
begin
  Result := nil;
  O := ObjectOf(Answer);
  try
    R := SubObject(O, 'result');
    if (R = nil) or not (R.Find('content') is TJSONArray) or (R.Arrays['content'].Count = 0) or
      not (R.Arrays['content'][0] is TJSONObject) then
      Exit;
    try
      D := GetJSON(R.Arrays['content'].Objects[0].Get('text', ''));
    except
      Exit;
    end;
    try
      if (D is TJSONObject) and (TJSONObject(D).Find('editors') is TJSONArray) then
        Result := TJSONObject(D).Extract('editors') as TJSONArray;
    finally
      D.Free;
    end;
  finally
    O.Free;
  end;
end;

function McpInstanceList(const List: TMcpInstances; Chosen: Cardinal;
  const Editors: array of string): string;
var
  A, E, Files: TJSONArray;
  O, F: TJSONObject;
  i, k: Integer;
  Name: string;
begin
  A := TJSONArray.Create;
  try
    for i := 0 to High(List) do
    begin
      O := TJSONObject.Create(['number', List[i].Number, 'name', List[i].Name,
        'chosen', (Chosen <> 0) and (List[i].Pid = Chosen)]);
      A.Add(O);
      E := EditorsOf(Editors[i]);
      if E = nil then
      begin
        O.Add('note', 'busy: does not answer now, for example because it asks the user something');
        Continue;
      end;
      try
        Files := TJSONArray.Create;
        O.Add('files', Files);
        for k := 0 to E.Count - 1 do
          if E[k] is TJSONObject then
          begin
            F := E.Objects[k];
            Name := F.Get('path', '');
            if Name = '' then
              Name := F.Get('name', '');
            Files.Add(Name);
            if F.Get('active', False) then
              O.Add('active', Name);
          end;
      finally
        E.Free;
      end;
    end;
  except
    A.Free;
    raise;
  end;
  Result := McpListText('instances', A);
end;

function McpAskText(Chosen: Cardinal; const InstanceList: string): string;
begin
  if Chosen <> 0 then
    Result := 'Not carried out: the chosen Tiny Hexer has ended.'
  else
    Result := 'Not carried out: several Tiny Hexer are running.';
  Result := Result + ' Choose one with use_instance, then repeat the call. Running now:' +
    LineEnding + InstanceList;
end;

end.
