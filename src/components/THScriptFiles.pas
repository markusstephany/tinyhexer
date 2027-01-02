(*
  Tiny Hexer - script files
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the folder of the scripts and their extension,
  and the origin of a script started from outside
*)
unit THScriptFiles;

{$mode delphi}

interface

uses
  SysUtils;

const
  SCRIPT_EXT = '.ths';
  SCRIPT_FILE_MASK = '*' + SCRIPT_EXT;

  // folders below the scripts folder
  SCRIPTS_STRUCTVIEW = 'Structure Viewer';
  SCRIPTS_EXPORT = 'export';
  SCRIPTS_IMPORT = 'import';
  SCRIPTS_INC = 'inc';
  SCRIPTS_LIB = 'lib';

type
  // soOwn: in the scripts folder, soOutside: somewhere else, soInternet: the file
  // carries the mark of the web
  TScriptOrigin = (soOwn, soOutside, soInternet);

// the scripts folder next to the program, with a path delimiter at the end
function ScriptsFolder: string;
function ScriptsSubFolder(const Name: string): string;
function IsScriptFileName(const FileName: string): Boolean;

// the name the system opens: GetFullPathNameW, then GetLongPathNameW if it
// succeeds; '' for ''
function FullScriptPath(const FileName: string): string;
// FileName lies in Folder or below; both through FullScriptPath, compared ordinal
// without case (no linguistic compare); 'C:\scripts2\a' is not in 'C:\scripts',
// the folder itself is not in it, '' contains nothing
function IsFileInFolder(const FileName, Folder: string): Boolean;
// for names that come from FullScriptPath: it reads every folder on the way
function IsFullNameInFolder(const FullName, FullFolder: string): Boolean;
// the same for the file windows opens: links lead where they lead, and the way
// to it does not matter (SameFolder)
function IsReallyBelow(const FileName, Folder: string): Boolean;
// the zone of the content of a Zone.Identifier stream, -1 if there is none
function ZoneIdOfText(const S: string): Integer;
// the file comes from the internet or a restricted zone, or its mark cannot be read
function HasMarkOfTheWeb(const FileName: string): Boolean;
function ScriptOrigin(const FileName, Folder: string): TScriptOrigin;

implementation

uses
  Windows,
  THFileGate;

// not declared in the Windows unit of fpc
function GetLongPathNameW(lpszShortPath, lpszLongPath: PWideChar; cchBuffer: DWORD): DWORD;
  stdcall; external 'kernel32.dll' name 'GetLongPathNameW';

function ScriptsFolder: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'scripts' + PathDelim;
end;

function ScriptsSubFolder(const Name: string): string;
begin
  Result := ScriptsFolder + Name + PathDelim;
end;

function IsScriptFileName(const FileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(FileName), SCRIPT_EXT);
end;

function FullScriptPath(const FileName: string): string;
var
  U, Full, Long: UnicodeString;
  n, m: DWORD;
  FilePart: PWideChar;
begin
  Result := '';
  if FileName = '' then
    Exit;
  U := UnicodeString(FileName);
  FilePart := nil;
  m := 0;
  n := GetFullPathNameW(PWideChar(U), 0, nil, FilePart);
  if n > 0 then
  begin
    SetLength(Full, n);
    m := GetFullPathNameW(PWideChar(U), n, PWideChar(Full), FilePart);
  end;
  if (m = 0) or (m >= n) then
    Full := UnicodeString(ExpandFileName(FileName))
  else
    SetLength(Full, m);
  // 8.3 names become long ones (only for files that exist). each call reads
  // all folders of the name: a second one only if the room was too small
  n := Length(Full) + MAX_PATH;
  SetLength(Long, n);
  m := GetLongPathNameW(PWideChar(Full), PWideChar(Long), n);
  if m >= n then
  begin
    n := m;
    SetLength(Long, n);
    m := GetLongPathNameW(PWideChar(Full), PWideChar(Long), n);
  end;
  if m > 0 then
  begin
    if m < n then
    begin
      SetLength(Long, m);
      Full := Long;
    end;
  end;
  Result := string(Full);
end;

function IsFileInFolder(const FileName, Folder: string): Boolean;
begin
  Result := IsFullNameInFolder(FullScriptPath(FileName), FullScriptPath(Folder));
end;

function IsFullNameInFolder(const FullName, FullFolder: string): Boolean;
var
  F, D: UnicodeString;
begin
  Result := False;
  if (FullName = '') or (FullFolder = '') then
    Exit;
  // not SameFileName/AnsiCompareText: the linguistic compare skips characters
  // without weight, like the soft hyphen
  F := WideUpperCase(UnicodeString(FullName));
  D := WideUpperCase(UnicodeString(IncludeTrailingPathDelimiter(FullFolder)));
  Result := (Length(F) > Length(D)) and (Copy(F, 1, Length(D)) = D);
end;

function IsReallyBelow(const FileName, Folder: string): Boolean;
var
  P, Last: string;
begin
  Result := False;
  if (FileName = '') or (Folder = '') then
    Exit;
  P := RealFileName(FileName, True);
  while P <> '' do
  begin
    Last := P;
    P := ExcludeTrailingPathDelimiter(ExtractFilePath(P));
    if P = Last then
      Exit;
    if SameFolder(P, Folder) then
      Exit(True);
  end;
end;

function ZoneIdOfText(const S: string): Integer;
var
  Text, Line: string;
  i, p: Integer;
begin
  Result := -1;
  if (Length(S) >= 2) and (S[1] = #$FF) and (S[2] = #$FE) then
  begin
    // utf-16 le: only ascii matters here
    Text := '';
    i := 3;
    while i < Length(S) do
    begin
      if S[i + 1] = #0 then
        Text := Text + S[i]
      else
        Text := Text + '?';
      Inc(i, 2);
    end;
  end
  else if (Length(S) >= 3) and (S[1] = #$EF) and (S[2] = #$BB) and (S[3] = #$BF) then
    Text := Copy(S, 4, MaxInt)
  else
    Text := S;

  while Text <> '' do
  begin
    p := Pos(#10, Text);
    if p = 0 then
      p := Length(Text) + 1;
    Line := Trim(Copy(Text, 1, p - 1));
    Delete(Text, 1, p);
    p := Pos('=', Line);
    if (p > 0) and SameText(Trim(Copy(Line, 1, p - 1)), 'ZoneId') then
      Exit(StrToIntDef(Trim(Copy(Line, p + 1, MaxInt)), -1));
  end;
end;

function HasMarkOfTheWeb(const FileName: string): Boolean;
const
  MAX_STREAM = 64 * 1024;
var
  Err: DWORD;
  S: RawByteString;
  Zone: Integer;
begin
  if not GateReadNote(FileName, 'Zone.Identifier', MAX_STREAM, S) then
  begin
    Err := GetLastError;
    // no stream (or no streams at all here); any other failure counts as foreign
    Result := not ((Err = ERROR_FILE_NOT_FOUND) or (Err = ERROR_PATH_NOT_FOUND) or
      (Err = ERROR_INVALID_NAME) or (Err = ERROR_INVALID_PARAMETER) or
      (Err = ERROR_NOT_SUPPORTED));
    Exit;
  end;
  Zone := ZoneIdOfText(S);
  // 3 = internet, 4 = restricted sites
  Result := (Zone < 0) or (Zone >= 3);
end;

function ScriptOrigin(const FileName, Folder: string): TScriptOrigin;
begin
  // a name with a stream part ("a.ths::$DATA", "a.ths:x") would hide the
  // Zone.Identifier stream of the file; such a name counts as outside
  if LastDelimiter(':', FileName) > 2 then
    Result := soOutside
  else if HasMarkOfTheWeb(FileName) then
    Result := soInternet
  else if not IsReallyBelow(FileName, Folder) then
    Result := soOutside
  else
    Result := soOwn;
end;

end.
