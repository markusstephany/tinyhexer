(*
  Tiny Hexer - version resource of a file
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  an empty file name means the program itself
*)
unit THVersion;

{$mode delphi}

interface

uses
  Windows;

// the fixed version info; False and zeros for a file without one
function FileVersionInfo(const FileName: string; out Info: TVSFixedFileInfo): Boolean;
// 'a.b.c.d'
function VersionText(const Info: TVSFixedFileInfo): string;
// VersionText of a file, '0.0.0.0' without version info
function FileVersionText(const FileName: string = ''): string;
// LegalCopyright of the english or german string table, or empty
function FileCopyright(const FileName: string = ''): string;

implementation

uses
  SysUtils;

// the version resource of a file, nil without one; free it with FreeMem
function LoadVersionData(const FileName: string): Pointer;
var
  Name: UnicodeString;
  dwSize, dwDummy: Cardinal;
begin
  Result := nil;
  if FileName = '' then
    Name := UnicodeString(ParamStr(0))
  else
    Name := UnicodeString(FileName);
  dwSize := GetFileVersionInfoSizeW(PWideChar(Name), dwDummy);
  if dwSize = 0 then
    Exit;
  GetMem(Result, dwSize);
  if not GetFileVersionInfoW(PWideChar(Name), 0, dwSize, Result) then
  begin
    FreeMem(Result);
    Result := nil;
  end;
end;

function FileVersionInfo(const FileName: string; out Info: TVSFixedFileInfo): Boolean;
var
  pData: Pointer;
  pInfo: PVSFixedFileInfo;
  dwLen: Cardinal;
begin
  Result := False;
  FillChar(Info, SizeOf(Info), 0);
  pData := LoadVersionData(FileName);
  if pData = nil then
    Exit;
  try
    if VerQueryValueW(pData, '\', Pointer(pInfo), dwLen) then
    begin
      Info := pInfo^;
      Result := True;
    end;
  finally
    FreeMem(pData);
  end;
end;

function VersionText(const Info: TVSFixedFileInfo): string;
begin
  Result := Format('%d.%d.%d.%d', [Info.dwFileVersionMS shr 16,
    Info.dwFileVersionMS and 65535, Info.dwFileVersionLS shr 16,
    Info.dwFileVersionLS and 65535]);
end;

function FileVersionText(const FileName: string = ''): string;
var
  Info: TVSFixedFileInfo;
begin
  FileVersionInfo(FileName, Info);
  Result := VersionText(Info);
end;

function FileCopyright(const FileName: string = ''): string;
var
  pData: Pointer;
  pInfo: PWideChar;
  dwLen: Cardinal;
begin
  Result := '';
  pData := LoadVersionData(FileName);
  if pData = nil then
    Exit;
  try
    if VerQueryValueW(pData, '\StringFileInfo\040904E4\LegalCopyright',
      Pointer(pInfo), dwLen) or
      VerQueryValueW(pData, '\StringFileInfo\040704E4\LegalCopyright',
      Pointer(pInfo), dwLen) then
      Result := UTF8Encode(UnicodeString(pInfo));
  finally
    FreeMem(pData);
  end;
end;

end.
