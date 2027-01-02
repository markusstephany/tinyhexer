(*
  Tiny Hexer - the scripts of the scripts folder that offer something
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a tool of the ai (OPTION TOOL), a script that runs automatically on events (OPTION EVENT):
  the user switches each of them on in the settings
*)
unit uScriptFind;

{$mode delphi}

interface

uses
  SysUtils, Classes, uScript;

type
  // the scripts that the user has switched on
  TScriptFiles = record
    Names: string; // below the scripts folder, | between them, as in the settings
    function Has(const FileName: string): Boolean;
    procedure Add(const FileName: string);
    function ToArray: TStringArray;
  end;

  TFoundScript = record
    FileName: string; // below the scripts folder
    Options: TScriptOptions;
    Problem: string;  // why it cannot be used, '' if it can
  end;
  TFoundScripts = array of TFoundScript;

// all scripts whose text has an OPTION that begins with one of Options, sorted by
// the file name. their options may be empty: e.g. it is in a comment
function FindScripts(const Options: array of string): TFoundScripts;
// '' for a script of the user in the scripts folder
function OriginProblem(const FullName: string): string;

implementation

uses
  StrUtils, FileUtil, THScriptFiles;

resourcestring
  STR_FROM_INTERNET = 'The file comes from the internet.';

function TScriptFiles.Has(const FileName: string): Boolean;
begin
  Result := (FileName <> '') and
    (Pos('|' + AnsiUpperCase(FileName) + '|', '|' + AnsiUpperCase(Names) + '|') > 0);
end;

procedure TScriptFiles.Add(const FileName: string);
begin
  if Names <> '' then
    Names := Names + '|';
  Names := Names + FileName;
end;

function TScriptFiles.ToArray: TStringArray;
begin
  Result := Names.Split(['|'], TStringSplitOptions.ExcludeEmpty);
end;

function OriginProblem(const FullName: string): string;
begin
  if ScriptOrigin(FullName, ScriptsFolder) = soOwn then
    Result := ''
  else
    Result := STR_FROM_INTERNET;
end;

// compiling all scripts takes seconds. a file that cannot be read has nothing
function Mentions(const FileName: string; const Options: array of string): Boolean;
var
  S, Option: string;
  p: Integer;
begin
  Result := False;
  try
    S := UpperCase(ReadScriptFile(FileName));
  except
    on EStreamError do
      Exit;
  end;
  p := Pos('OPTION', S);
  while (p > 0) and not Result do
  begin
    Inc(p, Length('OPTION'));
    while (p <= Length(S)) and (S[p] in [#9, ' ']) do
      Inc(p);
    for Option in Options do
      if Copy(S, p, Length(Option)) = Option then
        Result := True;
    p := PosEx('OPTION', S, p);
  end;
end;

function FindScripts(const Options: array of string): TFoundScripts;
var
  L: TStringList;
  FileName, Err: string;
  F: TFoundScript;
begin
  Result := nil;
  L := FindAllFiles(ScriptsFolder, SCRIPT_FILE_MASK, True);
  try
    L.Sort;
    for FileName in L do
      if Mentions(FileName, Options) then
      begin
        F := Default(TFoundScript);
        F.Options := ScriptGetOptions(FileName, Err);
        F.FileName := Copy(FileName, Length(ScriptsFolder) + 1, MaxInt);
        F.Problem := OriginProblem(FileName);
        if F.Problem = '' then
          F.Problem := Err;
        Insert(F, Result, Length(Result));
      end;
  finally
    L.Free;
  end;
end;

end.
