(*
  Tiny Hexer - thcheck: checks scripts without the program
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  thcheck <file or folder>...
  compiles the scripts (.ths, folders with all below but without the includes in
  folders "inc", their scripts check them) without running them and
  prints each problem as "file(line): text". the exit code is 1 if there is one.
  an include is searched as in the program; in place of its scripts\inc the next
  folder "inc" beside or above the script counts
*)
program thcheck;

{$mode delphi}

uses
  uCheckMode, Interfaces, Forms, SysUtils, Classes, FileUtil,
  uScript, uScriptCheck, uModules, uAllModules, uRun, uCmdEffect,
  // they register commands and a script type
  uCmdMenu, ffmStructView, ffmPosList, ffmEditValue;

{$R *.res}

var
  DefaultInclude: string;

function IncludeFolder(const FileName: string): string;
var
  Dir, Up: string;
begin
  Dir := ExtractFileDir(FileName);
  repeat
    Result := Dir + PathDelim + 'inc' + PathDelim;
    if DirectoryExists(Result) then
      Exit;
    Up := Dir;
    Dir := ExtractFileDir(Dir);
  until Dir = Up;
  Result := DefaultInclude;
end;

var
  Files: TStringList;
  i, k, Failed, Depth: Integer;
  Name: string;
  Problems: TScriptProblems;
begin
  Application.Initialize;
  if ParamCount = 0 then
  begin
    WriteLn('thcheck <file or folder>...');
    Halt(2);
  end;
  DefaultInclude := SCRIPT_INCLUDE_PATH;
  Failed := 0;
  Files := TStringList.Create;
  Depth := RunBegin(akUser, 'thcheck');
  try
    for i := 1 to ParamCount do
    begin
      Name := ExpandFileName(ParamStr(i));
      if DirectoryExists(Name) then
      begin
        FindAllFiles(Files, Name, '*.ths');
        for k := Files.Count - 1 downto 0 do
          if SameText(ExtractFileName(ExtractFileDir(Files[k])), 'inc') then
            Files.Delete(k);
      end
      else
        Files.Add(Name);
    end;
    Modules.Start;
    for Name in Files do
    begin
      SCRIPT_INCLUDE_PATH := IncludeFolder(Name);
      Problems := CheckScriptFile(Name);
      if Problems <> nil then
      begin
        Inc(Failed);
        WriteLn(ScriptProblemsText(Problems));
      end;
    end;
    WriteLn(Format('%d scripts, %d with errors', [Files.Count, Failed]));
  finally
    RunEnd(Depth);
    Files.Free;
  end;
  if Failed > 0 then
    ExitCode := 1;
end.
