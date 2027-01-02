(*
  Tiny Hexer - checks a script without running it
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  finds what the compiler finds (syntax, unknown commands, functions and
  variables, wrong numbers of parameters, options) and constant names that do
  not exist: menu commands, and what modules check (RegisterNameCheck). the compiler stops at the first error. used by check_script (ai
  tools) and thcheck
*)
unit uScriptCheck;

{$mode delphi}

interface

type
  TScriptProblem = record
    FileName: string;   // '': the text itself
    Line: Integer;      // 0: not known
    Text: string;
  end;
  TScriptProblems = array of TScriptProblem;
  // what is wrong with the name, '': nothing
  TNameCheck = function(const Name: string): string;

// checks the first parameter of a script function if it is a constant
procedure RegisterNameCheck(const Func: string; Check: TNameCheck);

// without the main window the modules must have been started (Modules.Start)
function CheckScriptFile(const FileName: string): TScriptProblems;
function CheckScriptText(const Text: string): TScriptProblems;
// Name(Line): text, or Line n: text, one line for each
function ScriptProblemsText(const Problems: TScriptProblems): string;

implementation

uses
  SysUtils, uScript, uCmdNames, uHostFuncs, uModules;

resourcestring
  STR_CHECK_COMMAND = 'Unknown menu command: "%s"';

var
  NameChecks: array of record
    Func: string;
    Check: TNameCheck;
  end;

procedure RegisterNameCheck(const Func: string; Check: TNameCheck);
begin
  SetLength(NameChecks, Length(NameChecks) + 1);
  NameChecks[High(NameChecks)].Func := Func;
  NameChecks[High(NameChecks)].Check := Check;
end;

type
  TScriptChecker = class
  private
    FProblems: TScriptProblems;
    procedure Add(const FileName: string; Line: Integer; const Text: string);
    procedure ConstantName(const FileName: string; Line: Integer; const Func, Name: string);
    procedure Check(const FileName, Text: string);
  end;

procedure TScriptChecker.Add(const FileName: string; Line: Integer; const Text: string);
begin
  SetLength(FProblems, Length(FProblems) + 1);
  FProblems[High(FProblems)].FileName := FileName;
  if Line > 0 then
    FProblems[High(FProblems)].Line := Line;
  FProblems[High(FProblems)].Text := Trim(Text);
end;

function CommandProblem(const Name: string): string;
var
  S: string;
begin
  Result := '';
  S := Trim(Name);
  if SameText(Copy(S, 1, 4), 'CMD.') then
  begin
    Delete(S, 1, 4);
    if (CmdResolve(S).Kind <> crkUnknown) or CmdItemNames.HasPrefix(S) then
      Exit;
  end;
  Result := Format(STR_CHECK_COMMAND, [Name]);
end;

procedure TScriptChecker.ConstantName(const FileName: string; Line: Integer;
  const Func, Name: string);
var
  i: Integer;
  Problem: string;
begin
  for i := 0 to High(NameChecks) do
    if SameText(NameChecks[i].Func, Func) then
    begin
      Problem := NameChecks[i].Check(Name);
      if Problem <> '' then
        Add(FileName, Line, Problem);
    end;
end;

procedure TScriptChecker.Check(const FileName, Text: string);
var
  Script: TScript;
begin
  Script := TScript.Create;
  try
    if Assigned(_SetScriptEvents) then
      SetScriptEvents(Script)
    else
    begin
      Script.ClearExtFuncs;
      AddHostFuncNames(Script);
      Modules.AddFunctions(Script);
    end;
    Script.OnConstantName := ConstantName;
    try
      if FileName <> '' then
        Script.LoadFromFile(FileName)
      else
        Script.LoadFromString(Text, '');
    except
      on E: Exception do
        if Script.ErrorMessage <> '' then
          Add(Script.ErrorFile, Script.ErrorLine, Script.ErrorMessage)
        else // the file cannot be read
          Add(FileName, 0, E.Message);
    end;
  finally
    Script.Free;
  end;
end;

function Checked(const FileName, Text: string): TScriptProblems;
var
  C: TScriptChecker;
begin
  C := TScriptChecker.Create;
  try
    C.Check(FileName, Text);
    Result := C.FProblems;
  finally
    C.Free;
  end;
end;

function CheckScriptFile(const FileName: string): TScriptProblems;
begin
  Result := Checked(FileName, '');
end;

function CheckScriptText(const Text: string): TScriptProblems;
begin
  Result := Checked('', Text);
end;

function ScriptProblemsText(const Problems: TScriptProblems): string;
var
  P: TScriptProblem;
begin
  Result := '';
  for P in Problems do
  begin
    if Result <> '' then
      Result := Result + LineEnding;
    if (P.Line > 0) and (P.FileName = '') then
      Result := Result + Format('Line %d: ', [P.Line])
    else if P.Line > 0 then
      Result := Result + Format('%s(%d): ', [P.FileName, P.Line])
    else if P.FileName <> '' then
      Result := Result + P.FileName + ': ';
    Result := Result + P.Text;
  end;
end;

initialization
  RegisterNameCheck('EXTERN', CommandProblem);
end.
