(*
  Tiny Hexer - unit tests: files, clipboard, programs ... only through a gate
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  looks through the source of the program (not the bridge thmcp)
  for calls that act outside of it.
  only the units that are the gates may have them. dlls: see tcDllGate
*)
unit tcGateUsage;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, THFileGate;

type
  TTestGateUsage = class(TTestCase)
  private
    FDir, FTold: string;
    FOldGate: procedure(AUse: TFileUse; const AFileName: string);
    procedure Told(AUse: TFileUse; const AFileName: string);
    // AEach: with each call and how often it is in the unit
    procedure CheckOnly(const ACalls, AGates: string; AEach: Boolean = False);
    procedure Put(const AName, AText: string);
    function Get(const AName: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Files;
    procedure OwnFiles;
    procedure Registry;
    procedure Programs;
    procedure Devices;
    procedure Clipboard;
    procedure Printer;
    procedure GateIsAskedFirst;
    procedure SaveKeepsOldFile;
    procedure EmptiedNotReplaced;
  end;

implementation

uses
  Windows, RegExpr;

var
  Test: TTestGateUsage;

procedure GateHook(AUse: TFileUse; const AFileName: string);
begin
  Test.Told(AUse, AFileName);
end;

procedure DenyHook(AUse: TFileUse; const AFileName: string);
begin
  raise EFileGate.Create('no');
end;

procedure TTestGateUsage.SetUp;
begin
  Test := Self;
  FOldGate := OnFileGate;
  FTold := '';
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'thgate' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(FDir);
end;

procedure TTestGateUsage.TearDown;
var
  F: TSearchRec;
begin
  OnFileGate := FOldGate;
  if FindFirst(FDir + '*', faAnyFile, F) = 0 then
  begin
    repeat
      if F.Attr and faDirectory = 0 then
        SysUtils.DeleteFile(FDir + F.Name);
    until FindNext(F) <> 0;
    SysUtils.FindClose(F);
  end;
  RemoveDir(FDir);
end;

procedure TTestGateUsage.Told(AUse: TFileUse; const AFileName: string);
const
  NAMES: array[TFileUse] of string = ('probe', 'read', 'write', 'delete');
begin
  FTold := FTold + NAMES[AUse] + ' ' + ExtractFileName(AFileName) + ';';
end;

procedure TTestGateUsage.Put(const AName, AText: string);
begin
  WriteFileAtomic(FDir + AName, AText);
end;

function TTestGateUsage.Get(const AName: string): string;
begin
  with TOwnFileStream.Create(FDir + AName, fmOpenRead) do
  try
    SetLength(Result, Size);
    if Result <> '' then
      ReadBuffer(Result[1], Length(Result));
  finally
    Free;
  end;
end;

// the code without comments and texts
function CodeOf(const S: string): string;
var
  i: Integer;

  procedure Skip(const AEnd: string);
  begin
    while (i <= Length(S)) and (Copy(S, i, Length(AEnd)) <> AEnd) do
      Inc(i);
    Inc(i, Length(AEnd));
  end;

begin
  Result := '';
  i := 1;
  while i <= Length(S) do
    if Copy(S, i, 2) = '//' then
      Skip(#10)
    else if Copy(S, i, 2) = '(*' then
      Skip('*)')
    else if S[i] = '{' then
      Skip('}')
    else if S[i] = '''' then
    begin
      Inc(i);
      Skip('''');
    end
    else
    begin
      Result := Result + S[i];
      Inc(i);
    end;
end;

procedure TTestGateUsage.CheckOnly(const ACalls, AGates: string; AEach: Boolean);
var
  Found, Root: string;

  procedure Count(const AUnit: string; R: TRegExpr);
  var
    N: TStringList;
    i, k: Integer;
  begin
    N := TStringList.Create;
    try
      N.Sorted := True;
      N.Duplicates := dupAccept;
      repeat
        N.Add(LowerCase(R.Match[1]));
      until not R.ExecNext;
      i := 0;
      while i < N.Count do
      begin
        k := i;
        while (i < N.Count) and (N[i] = N[k]) do
          Inc(i);
        Found := Found + Format('%s %s %d'#10, [AUnit, N[k], i - k]);
      end;
    finally
      N.Free;
    end;
  end;

  procedure Scan(const Dir: string);
  var
    F: TSearchRec;
    L: TStringList;
    R: TRegExpr;
  begin
    if FindFirst(Dir + '*', faAnyFile, F) <> 0 then
      Exit;
    L := TStringList.Create;
    R := TRegExpr.Create('(?i)\b(' + ACalls + ')');
    try
      repeat
        if F.Name[1] = '.' then
          Continue;
        if F.Attr and faDirectory <> 0 then
        begin
          if (F.Name <> 'lib') and (F.Name <> 'thmcp') and
            not ((Dir = Root + 'plugins\') and (F.Name <> 'host')) then
            Scan(Dir + F.Name + '\');
          Continue;
        end;
        if Pos(LowerCase(ExtractFileExt(F.Name)) + '.', '.pas.lpr.inc.') = 0 then
          Continue;
        L.LoadFromFile(Dir + F.Name);
        if R.Exec(CodeOf(L.Text)) then
          if AEach then
            Count(F.Name, R)
          else
            Found := Found + F.Name + ' ';
      until FindNext(F) <> 0;
    finally
      R.Free;
      L.Free;
      SysUtils.FindClose(F);
    end;
  end;

begin
  Found := '';
  Root := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..\..\src\');
  Scan(Root);
  AssertEquals(AGates, Trim(Found));
end;

procedure TTestGateUsage.Files;
begin
  CheckOnly('TFileStream\.Create|THandleStream\.Create|FileOpen\s*\(|FileCreate\s*\(|' +
    'AssignFile|DeleteFile(W|A|UTF8)?\s*\(|RenameFile(UTF8)?\s*\(|MoveFile(Ex)?(W|A)?\s*\(|' +
    'CopyFile(Ex)?(W|A)?\s*\(|ReplaceFile(W|A)?\s*\(|ForceDirectories(UTF8)?\s*\(|' +
    'CreateDir\w*\s*\(|RemoveDir\w*\s*\(|FileSetAttr\w*\s*\(|SetFileAttributes\w*\s*\(|' +
    'FileSetDate\w*\s*\(|SetFileTime\s*\(|SHFileOperation\w*',
    'THFileGate.pas');
end;

{ the Own functions do not ask the gate: only for files of the program itself.
  every call is counted, a new one has to be added here with its reason }
procedure TTestGateUsage.OwnFiles;
var
  L: TStringList;
  R: TRegExpr;
  Names: string;
begin
  Names := '';
  L := TStringList.Create;
  R := TRegExpr.Create('(?i)\bfunction\s+(Own\w+)');
  try
    L.LoadFromFile(ExtractFilePath(ParamStr(0)) + '..\..\src\components\THFileGate.pas');
    if R.Exec(Copy(CodeOf(L.Text), 1, Pos('implementation', CodeOf(L.Text)))) then
      repeat
        Names := Names + R.Match[1] + '\b|';
      until not R.ExecNext;
  finally
    R.Free;
    L.Free;
  end;
  AssertTrue('OwnSize is known', Pos('OwnSize\b|', Names) > 0);
  SetLength(Names, Length(Names) - 1);
  CheckOnly(Names,
    // the gates: declared, implemented and used by GateSize, GateList and WriteFileAtomic
    'THFileGate.pas owncopy 2'#10 +
    'THFileGate.pas owndelete 4'#10 +
    'THFileGate.pas ownfolder 2'#10 +
    'THFileGate.pas ownlist 3'#10 +
    'THFileGate.pas ownrename 2'#10 +
    'THFileGate.pas ownreserve 2'#10 +
    'THFileGate.pas ownsize 3'#10 +
    // the temporary file of inserting and deleting half bytes
    'THHexEditor.pas owndelete 2'#10 +
    // the log: its folder, the old files
    'uLog.pas owndelete 2'#10 +
    'uLog.pas ownfolder 1'#10 +
    'uLog.pas ownrename 2'#10 +
    // the temporary script and log of run_script
    'uMcpTools.pas owndelete 4'#10 +
    // the settings: their folder, a broken file is put aside
    'uSettings.pas ownfolder 1'#10 +
    'uSettings.pas ownrename 1'#10 +
    // the folder of the settings on a U3 drive, new names for temporary files
    'uUtils.pas ownfolder 1'#10 +
    'uUtils.pas ownreserve 1'#10 +
    // the state for the bridge thmcp, the temporary file of replace all
    'ffmTinyHexer1Main.pas owndelete 2'#10 +
    // the states of other instances for the bridge, in the settings folder
    'ffmTinyHexer1Main.pas ownlist 1'#10 +
    // the size of the file that is open, only shown to the user
    'fdlgStatusWindow.pas ownsize 1', True);
end;

procedure TTestGateUsage.Registry;
begin
  // THDarkMode looks for the theme of windows, uUtils has the fixed keys for
  // the explorer
  CheckOnly('TRegistry\.Create|TRegIniFile|Reg(Open|Create|Set|Delete|Query)\w*\s*\(',
    'THDarkMode.pas uPersistence.pas uUtils.pas');
end;

procedure TTestGateUsage.Programs;
begin
  CheckOnly('CreateProcess\w*\s*\(|ShellExecute\w*\s*\(|WinExec|TProcess\w*\.Create|' +
    'OpenURL|OpenDocument\s*\(', 'uConsoleExec.pas uUtils.pas');
end;

procedure TTestGateUsage.Devices;
begin
  // fdlgOpenDisk only lists the drives
  CheckOnly('CreateFile(W|A)?\s*\(|DeviceIoControl\s*\(',
    'THFileGate.pas uUtils.pas fdlgOpenDisk.pas');
end;

procedure TTestGateUsage.Clipboard;
begin
  // the value editor only looks whether there is a text to paste
  CheckOnly('Clipboard\.[a-gi-z]|OpenClipboard|SetClipboardData|GetClipboardData|' +
    'EmptyClipboard|Ole(Set|Get|Flush)Clipboard', 'THClipGate.pas');
end;

procedure TTestGateUsage.Printer;
begin
  CheckOnly('Printer\.BeginDoc|StartDoc\w*\s*\(', 'THPrintGate.pas');
end;

procedure TTestGateUsage.GateIsAskedFirst;
var
  RO, Failed: Boolean;
  i: Integer;
begin
  Put('a', 'old');
  OnFileGate := @GateHook;
  TGateFileStream.Create(FDir + 'a', fmOpenRead).Free;
  TGateFileStream.Create(FDir + 'a', fmOpenReadWrite).Free;
  GateOpenRead(FDir + 'a', RO).Free;
  AssertFalse('can be written', RO);
  AssertTrue('there', GateExists(FDir + 'a'));
  AssertFalse('a folder', GateExists(ExcludeTrailingPathDelimiter(FDir)));
  AssertEquals('size', 3, GateSize(FDir + 'a'));
  AssertEquals('no file', -1, GateSize(FDir + 'b'));
  AssertEquals('read a;write a;read a;probe a;probe thgate' +
    IntToStr(GetCurrentProcessId) + ';probe a;probe b;', FTold);

  // denied: nothing has happened
  OnFileGate := @DenyHook;
  for i := 1 to 5 do
  begin
    Failed := False;
    try
      case i of
        1: TGateFileStream.Create(FDir + 'a', fmCreate).Free;
        2: TGateFileStream.CreateEmpty(FDir + 'a', fmOpenWrite).Free;
        3: TGateSave.Create(FDir + 'a').Free;
        4: GateDelete(FDir + 'a');
        5: GateMoveToBackup(FDir + 'a', FDir + 'b');
      end;
    except
      on EFileGate do
        Failed := True;
    end;
    AssertTrue(IntToStr(i), Failed);
    AssertEquals(IntToStr(i), 'old', Get('a'));
  end;
end;

procedure TTestGateUsage.SaveKeepsOldFile;
var
  F: TSearchRec;
  n: Integer;
begin
  Put('a', 'old');
  with TGateSave.Create(FDir + 'a') do
  try
    Stream.WriteBuffer('new', 3);
  finally
    Free;
  end;
  AssertEquals('without Commit', 'old', Get('a'));
  with TGateSave.Create(FDir + 'a') do
  try
    Stream.WriteBuffer('new', 3);
    Commit(FDir + 'a.bak');
  finally
    Free;
  end;
  AssertEquals('new', Get('a'));
  AssertEquals('backup', 'old', Get('a.bak'));
  n := 0;
  if FindFirst(FDir + '*.thtmp', faAnyFile, F) = 0 then
    n := 1;
  SysUtils.FindClose(F);
  AssertEquals('no temporary file left', 0, n);
end;

procedure TTestGateUsage.EmptiedNotReplaced;
begin
  Put('a', 'old');
  FileSetAttr(FDir + 'a', faHidden);
  TGateFileStream.CreateEmpty(FDir + 'a', fmOpenWrite or fmShareDenyWrite).Free;
  AssertEquals('empty', '', Get('a'));
  AssertTrue('still hidden', FileGetAttr(FDir + 'a') and faHidden <> 0);
  TGateFileStream.CreateEmpty(FDir + 'n', fmOpenWrite or fmShareDenyWrite).Free;
  AssertEquals('new', '', Get('n'));
end;

initialization
  RegisterTest(TTestGateUsage);

end.
