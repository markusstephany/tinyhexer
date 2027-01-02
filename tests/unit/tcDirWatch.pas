(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany
  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ the watch of an opened file (DirWatch): the state of the file while another
  program writes, renames or deletes it, and the timer started and stopped at
  any moment, also from its own event }
unit tcDirWatch;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Forms, fpcunit, testregistry, uFileWatch, uUtils;

type
  TTestDirWatch = class(TTestCase)
  private
    FDir: string;
    FChanges: Integer;
    function Link(const Kind: TLinkNotify; const Value): Integer;
    procedure WriteFile(const F, S: string);
    function Rec(const F: string): TFileWatchRec;
    // pumps messages for Ms
    procedure Pump(Ms: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure UnchangedFile;
    procedure WrittenSameSize;
    procedure WrittenWhileOpen;
    procedure WriterHoldsFile;
    procedure RenamedAndBack;
    procedure ReplacedByRename;
    procedure Deleted;
    procedure NoFile;
    procedure WindowTellsChange;
  end;

implementation

uses
  ffmChild;

procedure TTestDirWatch.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'th_dirwatch_' +
    IntToStr(GetCurrentProcessId) + '_' + IntToStr(GetTickCount64) + '\';
  ForceDirectories(FDir);
  FChanges := 0;
end;

procedure TTestDirWatch.TearDown;
var
  SR: TSearchRec;
begin
  if FindFirst(FDir + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Attr and faDirectory) = 0 then
        DeleteFile(FDir + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(FDir);
end;

procedure TTestDirWatch.WriteFile(const F, S: string);
var
  fs: TFileStream;
begin
  fs := TFileStream.Create(F, fmCreate);
  try
    if S <> '' then
      fs.WriteBuffer(S[1], Length(S));
  finally
    fs.Free;
  end;
end;

{ the state as TfmChild.GetCurrentFileRec takes it }
function TTestDirWatch.Rec(const F: string): TFileWatchRec;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.HasFile := True;
  Result.DoesExist := FileOrADSExists(F);
  Result.HasRec := GetFileInfo(F, Result.rec);
end;

function TTestDirWatch.Link(const Kind: TLinkNotify; const Value): Integer;
begin
  Result := 0;
  if Kind = lnFileChanged then
    Inc(FChanges);
end;

procedure TTestDirWatch.Pump(Ms: Integer);
var
  T: QWord;
begin
  T := GetTickCount64;
  while GetTickCount64 - T < QWord(Ms) do
  begin
    Application.ProcessMessages;
    Sleep(5);
  end;
end;

procedure TTestDirWatch.UnchangedFile;
var
  F: string;
  A: TFileWatchRec;
begin
  F := FDir + 'a.bin';
  WriteFile(F, 'abc');
  A := Rec(F);
  AssertTrue('exists', A.DoesExist and A.HasRec);
  AssertFalse('same state', FileWatchChanged(A, Rec(F)));
  // read by another program: no change
  with TFileStream.Create(F, fmOpenRead or fmShareDenyNone) do
    Free;
  AssertFalse('read only', FileWatchChanged(A, Rec(F)));
end;

{ the same size, written later: the time tells it (set here, the clock may
  not have moved between two writes) }
procedure TTestDirWatch.WrittenSameSize;
var
  F: string;
  A: TFileWatchRec;
begin
  F := FDir + 'a.bin';
  WriteFile(F, 'abc');
  FileSetDate(F, DateTimeToFileDate(EncodeDate(2020, 1, 1)));
  A := Rec(F);
  WriteFile(F, 'xyz');
  FileSetDate(F, DateTimeToFileDate(EncodeDate(2020, 1, 2)));
  AssertTrue('time', FileWatchChanged(A, Rec(F)));
  // another size at the old time
  A := Rec(F);
  WriteFile(F, 'xyz!');
  FileSetDate(F, DateTimeToFileDate(EncodeDate(2020, 1, 2)));
  AssertTrue('size', FileWatchChanged(A, Rec(F)));
end;

{ another program writes while it holds the file open (shared): every step
  that changes the size is seen, the state stays readable }
procedure TTestDirWatch.WrittenWhileOpen;
var
  F, S: string;
  A, B: TFileWatchRec;
  fs: TFileStream;
begin
  F := FDir + 'a.bin';
  WriteFile(F, 'abc');
  A := Rec(F);
  fs := TFileStream.Create(F, fmOpenReadWrite or fmShareDenyNone);
  try
    fs.Seek(0, soEnd);
    S := 'defg';
    fs.WriteBuffer(S[1], Length(S));
    B := Rec(F);
    AssertTrue('readable while open', B.HasRec);
    AssertTrue('grown while open', FileWatchChanged(A, B));
    AssertEquals('size', 7, Int64(B.rec.nFileSizeLow));
    fs.WriteBuffer(S[1], Length(S));
    AssertTrue('grown again', FileWatchChanged(B, Rec(F)));
    B := Rec(F);
  finally
    fs.Free;
  end;
  // closed: the time of the last write may be set only now
  FileSetDate(F, DateTimeToFileDate(EncodeDate(2021, 5, 5)));
  AssertTrue('closed', FileWatchChanged(B, Rec(F)));
  B := Rec(F);
  AssertFalse('settled', FileWatchChanged(B, Rec(F)));
end;

{ a writer that does not share the file: it still exists, but its state cannot
  be read; that counts as a change, and so does its end }
procedure TTestDirWatch.WriterHoldsFile;
var
  F: string;
  A, B: TFileWatchRec;
  fs: TFileStream;
begin
  F := FDir + 'a.bin';
  WriteFile(F, 'abc');
  A := Rec(F);
  fs := TFileStream.Create(F, fmOpenReadWrite or fmShareExclusive);
  try
    B := Rec(F);
    AssertTrue('still there', B.DoesExist);
    AssertFalse('not readable', B.HasRec);
    AssertTrue('a change', FileWatchChanged(A, B));
    AssertFalse('no change while held', FileWatchChanged(B, Rec(F)));
  finally
    fs.Free;
  end;
  AssertTrue('readable again', FileWatchChanged(B, Rec(F)));
end;

{ renamed away the file is gone; renamed back (time and size as before) it is
  the old one again }
procedure TTestDirWatch.RenamedAndBack;
var
  F: string;
  A, B: TFileWatchRec;
begin
  F := FDir + 'a.bin';
  WriteFile(F, 'abc');
  A := Rec(F);
  AssertTrue('renamed', RenameFile(F, FDir + 'b.bin'));
  B := Rec(F);
  AssertFalse('gone', B.DoesExist);
  AssertFalse('no state', B.HasRec);
  AssertTrue('a change', FileWatchChanged(A, B));
  AssertTrue('back', RenameFile(FDir + 'b.bin', F));
  AssertTrue('there again', FileWatchChanged(B, Rec(F)));
  AssertFalse('the old file', FileWatchChanged(A, Rec(F)));
end;

{ saved by another program through a new file renamed over the old one (as
  WriteFileAtomic does) }
procedure TTestDirWatch.ReplacedByRename;
var
  F, T: string;
  A: TFileWatchRec;
begin
  F := FDir + 'a.bin';
  T := FDir + 'a.tmp';
  WriteFile(F, 'abc');
  FileSetDate(F, DateTimeToFileDate(EncodeDate(2020, 1, 1)));
  A := Rec(F);
  WriteFile(T, 'xyz');
  FileSetDate(T, DateTimeToFileDate(EncodeDate(2020, 1, 3)));
  AssertTrue('replaced', MoveFileExW(PWideChar(UnicodeString(T)),
    PWideChar(UnicodeString(F)), MOVEFILE_REPLACE_EXISTING));
  AssertTrue('a change', FileWatchChanged(A, Rec(F)));
end;

procedure TTestDirWatch.Deleted;
var
  F: string;
  A, B: TFileWatchRec;
begin
  F := FDir + 'a.bin';
  WriteFile(F, 'abc');
  A := Rec(F);
  AssertTrue('deleted', DeleteFile(F));
  B := Rec(F);
  AssertTrue('a change', FileWatchChanged(A, B));
  AssertFalse('stays gone', FileWatchChanged(B, Rec(F)));
  // made new with other data
  WriteFile(F, 'abcd');
  AssertTrue('new file', FileWatchChanged(B, Rec(F)));
end;

{ a window without a file (new or memory) and one that gets a file }
procedure TTestDirWatch.NoFile;
var
  A, B: TFileWatchRec;
begin
  FillChar(A, SizeOf(A), 0);
  FillChar(B, SizeOf(B), 0);
  AssertFalse('both without', FileWatchChanged(A, B));
  WriteFile(FDir + 'a.bin', 'abc');
  B := Rec(FDir + 'a.bin');
  AssertTrue('saved', FileWatchChanged(A, B));
  A := B;
  A.HasFile := False;
  AssertTrue('file name dropped', FileWatchChanged(B, A));
end;

{ the file window tells a change once, and nothing while it does not watch }
procedure TTestDirWatch.WindowTellsChange;
var
  F: string;
  C: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
  OldWatch: Boolean;
begin
  F := FDir + 'a.bin';
  WriteFile(F, 'abc');
  Old := NotifyLink;
  OldWatch := DEF_WATCHFILECHANGES;
  NotifyLink := Link;
  C := TfmChild.Create(nil);
  try
    C.Editor.LoadFromFile(F);
    DEF_WATCHFILECHANGES := False;
    C.EnableWatching;
    WriteFile(F, 'abcd');
    Pump(1300);
    AssertEquals('switched off', 0, FChanges);
    DEF_WATCHFILECHANGES := True;
    C.EnableWatching;
    Pump(1300);
    AssertEquals('not changed', 0, FChanges);
    WriteFile(F, 'abcde');
    Pump(2400);
    AssertEquals('told once', 1, FChanges);
    C.DisableWatching;
    WriteFile(F, 'abcdef');
    Pump(1300);
    AssertEquals('stopped', 1, FChanges);
  finally
    C.Free;
    DEF_WATCHFILECHANGES := OldWatch;
    NotifyLink := Old;
  end;
end;

initialization
  RegisterTest(TTestDirWatch);
end.
