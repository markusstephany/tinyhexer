(*
  Tiny Hexer - folders and files that scripts and ai tools may not change
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  whoever may write there gives itself every right: the settings say what is
  allowed, the program and the scripts are run later. the owner of a folder
  registers it. a name is compared by what windows opens, not by its text, so
  links, short names, substituted drives and \\localhost\c$ do not help.
*)
unit uProtected;

{$mode objfpc}{$H+}

interface

type
  // in the order of strictness
  TProtection = (
    prNone,
    prScripts,   // in the scripts folder: own scripts may change it
    prProgram    // settings or program, or one of the folders itself
  );

procedure ProtectFolder(const AFolder: string; AProtection: TProtection);
{ single files, protected like those in the scripts folder. so are the folders above
  them: renaming one puts another file in the place. they replace the files of the
  last call }
procedure ProtectFiles(const AFiles: array of string);
// for the tests
procedure UnprotectFolder(const AFolder: string);
{ what is changed if AName is written, renamed or deleted. also a folder above
  a protected one counts: renaming it takes the protected one away }
function ProtectionOf(const AName: string): TProtection;

implementation

uses
  SysUtils, StrUtils, THFileGate, THScriptFiles;

type
  TProtected = record
    Name: string;
    Protection: TProtection;
  end;

var
  Folders: array of TProtected;
  Files: array of string;

procedure ProtectFolder(const AFolder: string; AProtection: TProtection);
begin
  if AFolder = '' then
    Exit;
  SetLength(Folders, Length(Folders) + 1);
  Folders[High(Folders)].Name := AFolder;
  Folders[High(Folders)].Protection := AProtection;
end;

procedure ProtectFiles(const AFiles: array of string);
var
  S: string;
begin
  Files := nil;
  for S in AFiles do
    if S <> '' then
      Insert(ExpandFileName(S), Files, MaxInt);
end;

procedure UnprotectFolder(const AFolder: string);
var
  i, n: Integer;
begin
  n := 0;
  for i := 0 to High(Folders) do
    if Folders[i].Name <> AFolder then
    begin
      Folders[n] := Folders[i];
      Inc(n);
    end;
  SetLength(Folders, n);
end;

function Above(const AName: string): string;
begin
  Result := ExcludeTrailingPathDelimiter(ExtractFilePath(ExcludeTrailingPathDelimiter(AName)));
end;

// AFolder is ABelow or a folder above it
function IsAbove(Nodes: TFileNodes; const AFolder, ABelow: string): Boolean;
var
  P, Last: string;
begin
  P := ExcludeTrailingPathDelimiter(ABelow);
  Last := '';
  while (P <> '') and (P <> Last) do
  begin
    if Nodes.SameFolder(AFolder, P) then
      Exit(True);
    Last := P;
    P := Above(P);
  end;
  Result := False;
end;

// AName is a real name
function CheckReal(Nodes: TFileNodes; const AName: string): TProtection;
var
  P, Last, F: string;
  i: Integer;
  IsFile: Boolean;
begin
  // the innermost folder counts: the scripts are below the program
  P := ExcludeTrailingPathDelimiter(AName);
  repeat
    for i := 0 to High(Folders) do
      if Nodes.SameFolder(P, Folders[i].Name) then
      begin
        if P = ExcludeTrailingPathDelimiter(AName) then
          Exit(prProgram); // the folder itself
        Exit(Folders[i].Protection);
      end;
    Last := P;
    P := Above(P);
  until (P = '') or (P = Last);
  // nothing is below a file
  IsFile := Nodes.IsFile(AName);
  if not IsFile then
    for i := 0 to High(Folders) do
      if IsAbove(Nodes, AName, Nodes.RealName(Folders[i].Name)) then
        Exit(prProgram);
  for F in Files do
  begin
    if Nodes.SameFile(AName, F) then
      Exit(prScripts);
    // the name of a link and what it leads to
    if not IsFile and (IsAbove(Nodes, AName, F) or IsAbove(Nodes, AName, Nodes.RealName(F))) then
      Exit(prScripts);
  end;
  Result := prNone;
end;

function ProtectionOf(const AName: string): TProtection;
var
  Name, Itself, Leads: string;
  p: Integer;
  Nodes: TFileNodes;
  Target: TProtection;
begin
  Result := prNone;
  if Trim(AName) = '' then
    Exit;
  Name := ExpandFileName(StringReplace(AName, '/', '\', [rfReplaceAll]));
  if Copy(Name, 1, 4) = '\??\' then
    Name[2] := '\';
  // a device, not a file: \\.\COM1. opening a pipe would take a connection
  if ((Copy(Name, 1, 4) = '\\.\') or (Copy(Name, 1, 4) = '\\?\')) and
    ((Pos('\', Copy(Name, 5, MaxInt)) = 0) or SameText(Copy(Name, 5, 5), 'pipe\')) then
    Exit;
  // a stream belongs to its file
  p := RPos('\', Name) + 1;
  if (p > 1) and (Pos(':', Copy(Name, p, MaxInt)) > 0) then
    Name := Copy(Name, 1, p + Pos(':', Copy(Name, p, MaxInt)) - 2);
  // a link is changed itself (delete, rename) or what it leads to (write)
  Itself := RealFileName(Name, False);
  Leads := RealFileName(Name, True);
  if Leads = '' then
    Exit(prProgram); // a link to something that is not there yet
  Nodes := TFileNodes.Create;
  try
    Result := CheckReal(Nodes, Itself);
    if (Result < prProgram) and (Leads <> Itself) then
    begin
      Target := CheckReal(Nodes, Leads);
      if Target > Result then
        Result := Target;
    end;
  finally
    Nodes.Free;
  end;
end;

initialization
  ProtectFolder(ExtractFilePath(ParamStr(0)), prProgram);
  ProtectFolder(ScriptsFolder, prScripts);

end.
