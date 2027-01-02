(*
  Tiny Hexer - the scripts of the scripts folder that are tools of the ai
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uScriptTools;

{$mode delphi}

interface

uses
  SysUtils, uToolSpec, uScriptFind;

type
  TScriptTool = record
    FileName: string; // below the scripts folder
    Spec: TToolSpec;
    Problem: string;  // why it cannot be used, '' if it can
  end;
  TScriptTools = array of TScriptTool;

var
  // set by the main window
  ToolsOn: TScriptFiles;

// all scripts with OPTION TOOL, sorted by the file name
function FindScriptTools: TScriptTools;
// the ones the ai gets
function UsableScriptTools: TScriptTools;
// Name with USER_TOOL_PREFIX
function FindUsableTool(const Name: string; out Tool: TScriptTool): Boolean;

implementation

resourcestring
  STR_TOOL_NO_TEXT = 'OPTION TOOLTEXT is missing.';
  STR_TOOL_TWICE = 'Another script has the same name for its tool.';

function FindScriptTools: TScriptTools;
var
  F: TFoundScript;
  T: TScriptTool;
  i, k: Integer;
begin
  Result := nil;
  for F in FindScripts(['TOOL']) do
  begin
    if F.Options.Tool.Name = '' then
      Continue;
    T.FileName := F.FileName;
    T.Spec := F.Options.Tool;
    T.Problem := F.Problem;
    if (T.Problem = '') and (T.Spec.Text = '') then
      T.Problem := STR_TOOL_NO_TEXT;
    Insert(T, Result, Length(Result));
  end;
  // none of them: which one the ai gets must not depend on the file name
  for i := 0 to High(Result) do
    for k := 0 to High(Result) do
      if (i <> k) and (Result[i].Spec.Name = Result[k].Spec.Name) and (Result[i].Problem = '') then
        Result[i].Problem := STR_TOOL_TWICE;
end;

function UsableScriptTools: TScriptTools;
var
  T: TScriptTool;
begin
  Result := nil;
  if ToolsOn.Names = '' then
    Exit;
  for T in FindScriptTools do
    if (T.Problem = '') and ToolsOn.Has(T.FileName) then
      Insert(T, Result, Length(Result));
end;

function FindUsableTool(const Name: string; out Tool: TScriptTool): Boolean;
var
  T: TScriptTool;
begin
  Result := False;
  Tool := Default(TScriptTool);
  if Copy(Name, 1, Length(USER_TOOL_PREFIX)) <> USER_TOOL_PREFIX then
    Exit;
  for T in UsableScriptTools do
    if USER_TOOL_PREFIX + T.Spec.Name = Name then
    begin
      Tool := T;
      Exit(True);
    end;
end;

end.
