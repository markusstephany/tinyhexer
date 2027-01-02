(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ texts are utf-8, data are bytes: the conversions between them, script
  files, and a text search in the data }
unit tcUnicode;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Forms, fpcunit, testregistry, THHexEditor, THHexEditorEx,
  uUtils, FileUtil, fdlgOpenProcess, THAnsiText;

type
  TTestUnicode = class(TTestCase)
  published
    procedure BytesToText;
    procedure TextToBytes;
    procedure ByteToWide;
    procedure FileText;
    procedure SearchUmlaut;
    procedure ExecQuotedProgram;
    procedure TempNames;
    procedure TempNamesWithExtension;
    procedure DiskWriteImage;
    procedure ProcessIdentity;
  private
    procedure CancelWrite(Sender: TObject; Progress: Byte; var DoCancel: boolean);
  end;

implementation

function Hex(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
    Result := Result + IntToHex(Ord(S[i]), 2);
end;

procedure TTestUnicode.TempNames;
var
  A, B: string;
begin
  // unpredictable and reserved at once
  A := GetTempName;
  B := GetTempName;
  try
    AssertTrue('different', A <> B);
    AssertTrue('reserved', FileExists(A) and FileExists(B));
    AssertEquals('empty', 0, FileUtil.FileSize(A));
    AssertEquals('guid name', 36 + 4, Length(ExtractFileName(A)));
  finally
    SysUtils.DeleteFile(A);
    SysUtils.DeleteFile(B);
  end;
end;

type
  // stands in for the main window that knows the temp folder of the options
  TTempFolder = class
    Folder: string;
    function Get: string;
  end;

function TTempFolder.Get: string;
begin
  Result := Folder;
end;

procedure TTestUnicode.TempNamesWithExtension;
var
  A, B: string;
  T: TTempFolder;
  Old: function: string of object;
begin
  Old := LGetTempDir;
  T := TTempFolder.Create;
  try
    T.Folder := IncludeTrailingPathDelimiter(SysUtils.GetTempDir) + 'th_tempname_test\';
    ForceDirectories(T.Folder);
    LGetTempDir := T.Get;
    A := GetTempNameExt('.log');
    B := GetTempNameExt('.log');
    try
      AssertTrue('different', A <> B);
      AssertTrue('reserved', FileExists(A) and FileExists(B));
      AssertEquals('empty', 0, FileUtil.FileSize(A));
      AssertEquals('.log', ExtractFileExt(A));
      AssertEquals('in the folder of the options', T.Folder, ExtractFilePath(A));
    finally
      SysUtils.DeleteFile(A);
      SysUtils.DeleteFile(B);
      RemoveDir(T.Folder);
    end;
    // the folder is gone: an error, no file elsewhere
    try
      GetTempNameExt('.ths');
      Fail('name in a missing folder');
    except
      on E: EOSError do
        ;
    end;
  finally
    LGetTempDir := Old;
    T.Free;
  end;
end;

procedure TTestUnicode.CancelWrite(Sender: TObject; Progress: Byte; var DoCancel: boolean);
begin
  DoCancel := Progress < 100;
end;

procedure TTestUnicode.DiskWriteImage;
var
  F: string;
  B: TBytes;
  Big: TBytes;
  fs: TFileStream;
  Msg: string;
begin
  // writing sectors into an image file: data lands at the position, a cancel says how far
  // it got
  F := GetTempName;
  try
    SetLength(B, 16);
    FillChar(B[0], 16, 0);
    fs := TFileStream.Create(F, fmCreate);
    try
      fs.WriteBuffer(B[0], 16);
    finally
      fs.Free;
    end;
    B[0] := $11; B[1] := $22; B[2] := $33; B[3] := $44;
    AssertEquals('written', 4, WriteDiskSectors(B[0], F, 4, 4, nil, True));
    fs := TFileStream.Create(F, fmOpenRead);
    try
      fs.ReadBuffer(B[0], 16);
    finally
      fs.Free;
    end;
    AssertEquals('before', 0, B[3]);
    AssertEquals('first', $11, B[4]);
    AssertEquals('last', $44, B[7]);
    AssertEquals('after', 0, B[8]);
    // and read back from the position
    FillChar(B[0], 16, 0);
    AssertEquals('read', 2, ReadDiskSectors(B[0], F, 5, 2, nil, True));
    AssertEquals('read first', $22, B[0]);
    AssertEquals('read second', $33, B[1]);
    AssertEquals('size', 16, GetFileSize(F));
    SetLength(Big, 9 * 1024 * 1024);
    FillChar(Big[0], Length(Big), $AA);
    Msg := '';
    try
      WriteDiskSectors(Big[0], F, 0, Length(Big), CancelWrite, True);
    except
      on E: Exception do
        Msg := E.Message;
    end;
    AssertTrue('cancel reported: ' + Msg, Pos('4194304 of 9437184', Msg) > 0);
  finally
    SysUtils.DeleteFile(F);
  end;
end;

procedure TTestUnicode.ProcessIdentity;
var
  T: Int64;
begin
  // a process is told apart from a later one with the same number by its start time
  T := ProcessStartTime(GetCurrentProcessId);
  AssertTrue('own process', T <> 0);
  AssertEquals('stable', T, ProcessStartTime(GetCurrentProcessId));
  AssertEquals('no process', 0, ProcessStartTime($FFFFFFF0));
end;

procedure TTestUnicode.ExecQuotedProgram;
var
  Cmd, Output: string;
begin
  // AppExec takes a program name that is quoted already and starts
  // console programs with output (the cmd of dos programs with its path)
  Cmd := GetEnvironmentVariable('SystemRoot') + '\System32\cmd.exe';
  AssertEquals('quoted', 3, AppExec('"' + Cmd + '"', '/c exit 3', '', 0, True));
  AssertEquals('plain', 4, AppExec(Cmd, '/c exit 4', '', 0, True));
  AssertEquals('with output', 0, AppExec('cmd.exe', '/c echo th_ok', '', 0, Output));
  AssertTrue('output', Pos('th_ok', Output) > 0);
end;

procedure TTestUnicode.BytesToText;
begin
  // a umlaut and the euro sign of the ansi code page (1252)
  AssertEquals('umlaut euro', 'C3A4E282AC', Hex(AnsiBytesToText(#$E4#$80)));
  AssertEquals('ascii', 'abc', AnsiBytesToText('abc'));
  AssertEquals('empty', '', AnsiBytesToText(''));
end;

procedure TTestUnicode.TextToBytes;
begin
  // a character beyond the code page becomes '?'
  AssertEquals('umlaut euro zhe', 'E4803F', Hex(TextToAnsiBytes('ä€Ж')));
  AssertEquals('zero byte', '610062', Hex(TextToAnsiBytes('a'#0'b')));
  AssertEquals('round trip', 'C3A4C39F', Hex(AnsiBytesToText(TextToAnsiBytes('äß'))));
end;

procedure TTestUnicode.ByteToWide;
begin
  AssertEquals('euro', $20AC, Ord(AnsiByteToWide(#$80)));
  AssertEquals('umlaut', $E4, Ord(AnsiByteToWide(#$E4)));
  AssertEquals('ascii', Ord('A'), Ord(AnsiByteToWide('A')));
end;

procedure TTestUnicode.FileText;
begin
  // a byte order mark is removed, utf-8 stays, an older ansi text is converted
  AssertEquals('bom', 'abc', FileTextToUtf8(#$EF#$BB#$BF'abc'));
  AssertEquals('utf-8', 'C3A4', Hex(FileTextToUtf8('ä')));
  AssertEquals('ansi', 'C3A4E282AC', Hex(FileTextToUtf8(#$E4#$80)));
  AssertEquals('bom only', '', FileTextToUtf8(#$EF#$BB#$BF));
  // with a byte order mark the valid characters stay, only the bad byte is repaired
  AssertEquals('bom, one bad byte', 'C3A4C3A9', Hex(FileTextToUtf8(#$EF#$BB#$BF'ä'#$E9)));
end;

procedure TTestUnicode.SearchUmlaut;
var
  F: TForm;
  E: TTHHexEditorEx;
  m: TStringStream;
  s: string;
begin
  F := TForm.CreateNew(nil);
  try
    E := TTHHexEditorEx.Create(F);
    E.Parent := F;
    m := TStringStream.Create('xx'#$E4#$80'yy');
    try
      E.LoadFromStream(m);
    finally
      m.Free;
    end;
    // the text (utf-8) is searched as bytes of the ansi code page
    s := E.PrepareFindReplaceData('ä€', False, True);
    AssertEquals('bytes', 'E480', Hex(s));
    AssertEquals('found', 2, E.Find(PChar(s), Length(s), 0, E.DataSize - 1, False));
    // ignoring the case: the upper case umlaut finds the lower case byte
    s := E.PrepareFindReplaceData('Ä', True, True);
    AssertEquals('no case', 2, E.Find(PChar(s), Length(s), 0, E.DataSize - 1, True));
  finally
    F.Free;
  end;
end;

initialization
  RegisterTest(TTestUnicode);
end.
