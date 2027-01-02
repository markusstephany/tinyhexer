(*
  Tiny Hexer - folders that ai tools may read without a question
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  only for reading; the list is empty until the user adds a folder on the
  settings page "Permissions"
*)
unit uSafeFolders;

{$mode objfpc}{$H+}

interface

// one folder per line; empty lines are ignored
procedure SetSafeFolders(const AFolders: string);
{ AFileName lies in one of the folders or below. False if a link or junction
  below the folder is on the way: it may lead somewhere else }
function InSafeFolder(const AFileName: string): Boolean;
// the same for one folder
function IsReallyInFolder(const AFileName, AFolder: string): Boolean;

implementation

uses
  Classes, SysUtils, THScriptFiles;

const
  // the reparse point stands for another name (IsReparseTagNameSurrogate);
  // files of a cloud storage are reparse points as well, but no links
  NAME_SURROGATE = $20000000;

var
  Folders: TStringList;

procedure SetSafeFolders(const AFolders: string);
var
  i: Integer;
begin
  Folders.Text := AFolders;
  for i := Folders.Count - 1 downto 0 do
  begin
    Folders[i] := Trim(Folders[i]);
    if Folders[i] = '' then
      Folders.Delete(i);
  end;
end;

function IsLink(const AName: string): Boolean;
var
  R: TSearchRec;
begin
  Result := False;
  if FindFirst(AName, faAnyFile, R) = 0 then
  begin
    Result := (R.FindData.dwFileAttributes and faSymLink <> 0) and
      (R.FindData.dwReserved0 and NAME_SURROGATE <> 0);
    FindClose(R);
  end;
end;

function IsReallyInFolder(const AFileName, AFolder: string): Boolean;
var
  Full, Folder: string;
  p: Integer;
begin
  Result := False;
  // \\?\ names are not normalized by the system
  if Copy(StringReplace(AFileName, '/', '\', [rfReplaceAll]), 1, 2) = '\\' then
    Exit;
  Full := FullScriptPath(AFileName);
  Folder := FullScriptPath(AFolder);
  if not IsFullNameInFolder(Full, Folder) then
    Exit;
  for p := Length(IncludeTrailingPathDelimiter(Folder)) + 1 to Length(Full) + 1 do
    if ((p > Length(Full)) or (Full[p] = PathDelim)) and IsLink(Copy(Full, 1, p - 1)) then
      Exit;
  Result := True;
end;

function InSafeFolder(const AFileName: string): Boolean;
var
  i: Integer;
begin
  for i := 0 to Folders.Count - 1 do
    if IsReallyInFolder(AFileName, Folders[i]) then
      Exit(True);
  Result := False;
end;

initialization
  Folders := TStringList.Create;

finalization
  Folders.Free;

end.
