(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the scripts folder, the script extensions and the origin of a script
  (THScriptFiles) }
unit tcScriptFiles;

{$mode delphi}

interface

uses
  Windows, Classes, SysUtils, fpcunit, testregistry, THScriptFiles;

type
  TTestScriptFiles = class(TTestCase)
  private
    FDir, FScripts: string;
    procedure WriteText(const AName, AText: string);
    procedure WriteZone(const AName, AText: string);
    procedure ClearFolder(const AFolder: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Extensions;
    procedure Folders;
    procedure FolderInside;
    procedure FolderOutside;
    procedure FullPath;
    procedure ZoneIdText;
    procedure MarkOfTheWeb;
    procedure Origin;
  end;

implementation

procedure TTestScriptFiles.SetUp;
begin
  FDir := GetTempDir + 'thunit-scriptorigin\' + IntToStr(GetProcessID) + '\';
  FScripts := FDir + 'scripts\';
  ForceDirectories(FScripts + 'inc');
end;

procedure TTestScriptFiles.ClearFolder(const AFolder: string);
var
  R: TSearchRec;
begin
  if SysUtils.FindFirst(AFolder + '*', faAnyFile, R) = 0 then
  try
    repeat
      if R.Attr and faDirectory = 0 then
        SysUtils.DeleteFile(AFolder + R.Name); // the streams go with it
    until SysUtils.FindNext(R) <> 0;
  finally
    SysUtils.FindClose(R);
  end;
end;

procedure TTestScriptFiles.TearDown;
begin
  ClearFolder(FScripts + 'inc\');
  ClearFolder(FScripts);
  ClearFolder(FDir + 'scripts2\');
  ClearFolder(FDir);
  RemoveDir(FScripts + 'inc');
  RemoveDir(FScripts);
  RemoveDir(FDir + 'scripts2');
  RemoveDir(FDir);
  RemoveDir(ExtractFileDir(ExcludeTrailingPathDelimiter(FDir)));
end;

procedure TTestScriptFiles.WriteText(const AName, AText: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AName, fmCreate);
  try
    if AText <> '' then
      F.WriteBuffer(AText[1], Length(AText));
  finally
    F.Free;
  end;
end;

procedure TTestScriptFiles.WriteZone(const AName, AText: string);
begin
  try
    WriteText(AName + ':Zone.Identifier', AText);
  except
    on EStreamError do
      Ignore('temp folder without streams');
  end;
end;

procedure TTestScriptFiles.Extensions;
begin
  AssertTrue(IsScriptFileName('a.THS'));
  AssertFalse(IsScriptFileName('a.mps'));
  AssertFalse(IsScriptFileName('a.thp'));
  AssertFalse(IsScriptFileName('ths'));
end;

procedure TTestScriptFiles.Folders;
begin
  AssertEquals(ExtractFilePath(ParamStr(0)) + 'scripts' + PathDelim, ScriptsFolder);
  AssertEquals(ScriptsFolder + 'inc' + PathDelim, ScriptsSubFolder(SCRIPTS_INC));
end;

procedure TTestScriptFiles.FolderInside;
var
  sOld: string;
begin
  AssertTrue(IsFileInFolder('C:\th\scripts\a.ths', 'C:\th\scripts\'));
  AssertTrue(IsFileInFolder('C:\th\scripts\a.ths', 'C:\th\scripts'));
  AssertTrue(IsFileInFolder('C:\th\scripts\inc\b.ths', 'C:\th\scripts'));
  AssertTrue(IsFileInFolder('c:\TH\Scripts\A.THS', 'C:\th\scripts'));
  AssertTrue(IsFileInFolder('C:/th/scripts/a.ths', 'C:\th\scripts'));
  AssertTrue(IsFullNameInFolder('c:\TH\Scripts\a.ths', 'C:\th\scripts'));
  // an existing file: only those get long names (the temp folder may be 8.3)
  WriteText(FScripts + 'a.ths', 'x');
  sOld := GetCurrentDir;
  SetCurrentDir(FScripts);
  try
    AssertTrue(IsFileInFolder('a.ths', FScripts));
  finally
    SetCurrentDir(sOld);
  end;
end;

procedure TTestScriptFiles.FolderOutside;
begin
  AssertFalse(IsFileInFolder('C:\th\scripts2\a.ths', 'C:\th\scripts'));
  AssertFalse(IsFileInFolder('C:\th\a.ths', 'C:\th\scripts'));
  AssertFalse(IsFileInFolder('C:\th\scripts\..\a.ths', 'C:\th\scripts'));
  AssertFalse(IsFileInFolder('C:\th\scripts', 'C:\th\scripts'));
  AssertFalse(IsFileInFolder('C:\th\scripts\', 'C:\th\scripts'));
  AssertFalse(IsFileInFolder('D:\th\scripts\a.ths', 'C:\th\scripts'));
  AssertFalse(IsFileInFolder('C:\th\scripts\a.ths', ''));
  AssertFalse(IsFileInFolder('', 'C:\th\scripts'));
  AssertFalse(IsFullNameInFolder('C:\th\scripts2\a.ths', 'C:\th\scripts'));
  AssertFalse(IsFullNameInFolder('C:\th\scripts\a.ths', ''));
  AssertFalse(IsFullNameInFolder('', ''));
  // a soft hyphen (utf-8) is a character of the name
  AssertFalse(IsFileInFolder('C:\th\scri'#$C2#$AD'pts\a.ths', 'C:\th\scripts'));
  AssertFalse(IsFileInFolder('C:\th\scripts.\..\a.ths', 'C:\th\scripts'));
end;

procedure TTestScriptFiles.FullPath;
var
  sOld, sLong: string;
  Short: array[0..MAX_PATH] of WideChar;
  W: UnicodeString;
  n: DWORD;
begin
  AssertEquals('', FullScriptPath(''));
  WriteText(FScripts + 'a.ths', 'x');
  sOld := GetCurrentDir;
  SetCurrentDir(FScripts);
  try
    AssertEquals(FullScriptPath(FScripts) + 'a.ths', FullScriptPath('a.ths'));
  finally
    SetCurrentDir(sOld);
  end;
  sLong := FDir + 'a long script name.ths';
  WriteText(sLong, 'x');
  W := UnicodeString(sLong);
  n := GetShortPathNameW(PWideChar(W), @Short[0], Length(Short));
  // only if the volume makes 8.3 names
  if (n > 0) and (n < Length(Short)) and (Pos('~', string(UnicodeString(PWideChar(@Short[0])))) > 0) then
    AssertEquals('a long script name.ths',
      ExtractFileName(FullScriptPath(string(UnicodeString(PWideChar(@Short[0]))))));
end;

procedure TTestScriptFiles.ZoneIdText;

  function Utf16(const S: string): string;
  var
    i: Integer;
  begin
    Result := '';
    Result := Result + AnsiChar($FF);
    Result := Result + AnsiChar($FE);
    for i := 1 to Length(S) do
    begin
      Result := Result + S[i];
      Result := Result + AnsiChar(0);
    end;
  end;

var
  sBom: string;
begin
  AssertEquals(3, ZoneIdOfText('[ZoneTransfer]'#13#10'ZoneId=3'#13#10));
  AssertEquals(4, ZoneIdOfText('[ZoneTransfer]'#10'ZoneId = 4'));
  AssertEquals(0, ZoneIdOfText('ZoneId=0'));
  AssertEquals(-1, ZoneIdOfText(''));
  AssertEquals(-1, ZoneIdOfText('[ZoneTransfer]'#13#10));
  AssertEquals(-1, ZoneIdOfText('abc'));
  AssertEquals(3, ZoneIdOfText(Utf16('[ZoneTransfer]'#13#10'ZoneId=3'#13#10)));
  sBom := '';
  sBom := sBom + AnsiChar($EF);
  sBom := sBom + AnsiChar($BB);
  sBom := sBom + AnsiChar($BF);
  AssertEquals(3, ZoneIdOfText(sBom + 'ZoneId=3'));
  AssertEquals(-1, ZoneIdOfText('ZoneId=-1'));
end;

procedure TTestScriptFiles.MarkOfTheWeb;
var
  sFile: string;

  procedure CheckZone(const AText: string; Expected: Boolean);
  begin
    WriteZone(sFile, AText);
    AssertEquals(AText, Expected, HasMarkOfTheWeb(sFile));
  end;

begin
  sFile := FDir + 'm.ths';
  WriteText(sFile, 'x');
  AssertFalse(HasMarkOfTheWeb(sFile));
  CheckZone('[ZoneTransfer]'#13#10'ZoneId=3', True);
  CheckZone('[ZoneTransfer]'#13#10'ZoneId=4', True);
  CheckZone('[ZoneTransfer]'#13#10'ZoneId=2', False);
  CheckZone('[ZoneTransfer]'#13#10'ZoneId=0', False);
  CheckZone('', True);
  CheckZone('[ZoneTransfer]', True);
  CheckZone('ZoneId=x', True);
  AssertFalse(HasMarkOfTheWeb(FDir + 'missing.ths'));
end;

procedure TTestScriptFiles.Origin;

  procedure CheckOrigin(const AFile: string; Expected: TScriptOrigin);
  begin
    AssertEquals(AFile, Ord(Expected), Ord(ScriptOrigin(AFile, FScripts)));
  end;

begin
  ForceDirectories(FDir + 'scripts2');
  WriteText(FScripts + 'a.ths', 'x');
  WriteText(FScripts + 'inc\b.ths', 'x');
  WriteText(FDir + 'c.ths', 'x');
  WriteText(FDir + 'scripts2\d.ths', 'x');
  CheckOrigin(FScripts + 'a.ths', soOwn);
  CheckOrigin(FScripts + 'inc\b.ths', soOwn);
  CheckOrigin(FDir + 'c.ths', soOutside);
  CheckOrigin(FDir + 'scripts2\d.ths', soOutside);
  WriteZone(FScripts + 'a.ths', 'ZoneId=3');
  WriteZone(FDir + 'c.ths', 'ZoneId=3');
  CheckOrigin(FScripts + 'a.ths', soInternet);
  CheckOrigin(FDir + 'c.ths', soInternet);
  // a stream part in the name would hide the Zone.Identifier stream
  CheckOrigin(FScripts + 'a.ths::$DATA', soOutside);
  CheckOrigin(FScripts + 'inc\b.ths:x', soOutside);
end;

initialization
  RegisterTest(TTestScriptFiles);
end.
