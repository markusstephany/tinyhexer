(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ saving the editor data when something goes wrong: a cancelled
  save, a write error, a locked backup, a locked or read-only target, a folder
  that is not there. the old file (and an old backup) stays as it was, no
  temporary file is left, the editor keeps its changes. the files lie in a
  folder of their own under the temp folder; the editor is not shown }
unit tcSave;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, Windows, fpcunit, testregistry, THHexEditor,
  THHexEditorEx, THFileGate;

type
  TTestSave = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    FDir, FFile: string;
    FOld: string;
    FCalls: Integer;
    procedure CancelLater(Sender: TObject; const ProgressType: TTHProgressKind;
      const aName: TFileName; const Percent: Byte; var Cancel: Boolean);
    procedure FailLater(Sender: TObject; const ProgressType: TTHProgressKind;
      const aName: TFileName; const Percent: Byte; var Cancel: Boolean);
    function Content: string;
    procedure LoadAndChange;
    procedure CheckUntouched(const AWhat: string);
    function TempFilesLeft: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure CancelKeepsOldFile;
    procedure CancelWithoutBackup;
    procedure WriteErrorKeepsOldFile;
    procedure LockedBackup;
    procedure LockedTarget;
    procedure LockedTargetWithBackup;
    procedure ReadOnlyTarget;
    procedure MissingFolder;
    procedure WithoutBackup;
    procedure BackupNamesTheFileItself;
    procedure GateRefusesTheFileAsBackup;
    procedure StreamWithBackup;
    procedure RangeOverOtherFile;
    procedure RangeOverOwnFile;
    procedure RangeIntoStream;
    procedure FailedLoadKeepsWritable;
  end;

implementation

const
  // more than three blocks of Stream2Stream (TH_FILEIO_BLOCKSIZE = $F000), so
  // a cancel in the second block leaves a half written temporary file
  OLD_SIZE = 3 * $F000 + 17;

function ReadFileBytes(const F: string): string;
var
  s: TFileStream;
begin
  s := TFileStream.Create(F, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, s.Size);
    if Result <> '' then
      s.ReadBuffer(Result[1], Length(Result));
  finally
    s.Free;
  end;
end;

procedure WriteFileBytes(const F, S: string);
var
  st: TFileStream;
begin
  st := TFileStream.Create(F, fmCreate);
  try
    if S <> '' then
      st.WriteBuffer(S[1], Length(S));
  finally
    st.Free;
  end;
end;

// a handle on the file that shares only reading: it cannot be deleted,
// renamed or replaced while the handle is open
function LockFile(const F: string): THandle;
begin
  Result := CreateFileW(PWideChar(UnicodeString(UTF8Decode(F))), GENERIC_READ,
    FILE_SHARE_READ, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
end;

procedure TTestSave.CancelLater(Sender: TObject;
  const ProgressType: TTHProgressKind; const aName: TFileName;
  const Percent: Byte; var Cancel: Boolean);
begin
  // the first block is written, then esc
  Inc(FCalls);
  if (ProgressType = pkSave) and (FCalls > 1) then
    Cancel := True;
end;

procedure TTestSave.FailLater(Sender: TObject;
  const ProgressType: TTHProgressKind; const aName: TFileName;
  const Percent: Byte; var Cancel: Boolean);
begin
  // as a full disk in the second block
  Inc(FCalls);
  if (ProgressType = pkSave) and (FCalls > 1) then
    raise EWriteError.Create('disk full');
end;

function TTestSave.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestSave.SetUp;
var
  G: TGUID;
  i: Integer;
begin
  CreateGUID(G);
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'th_x2_' +
    Copy(GUIDToString(G), 2, 36) + '\';
  ForceDirectories(FDir);
  FFile := FDir + 'data_äö.bin';
  SetLength(FOld, OLD_SIZE);
  for i := 1 to OLD_SIZE do
    FOld[i] := Char(Ord('a') + i mod 26);
  WriteFileBytes(FFile, FOld);
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.BackupExtension := '.bak';
  FCalls := 0;
end;

procedure TTestSave.TearDown;
var
  SR: TSearchRec;
begin
  FEditor := nil;
  FreeAndNil(FForm);
  if FindFirst(FDir + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Attr and faDirectory) = 0 then
      begin
        FileSetAttr(FDir + SR.Name, 0);
        SysUtils.DeleteFile(FDir + SR.Name);
      end;
    until FindNext(SR) <> 0;
    SysUtils.FindClose(SR);
  end;
  RemoveDir(FDir);
end;

procedure TTestSave.LoadAndChange;
begin
  FEditor.LoadFromFile(FFile);
  FEditor.SelStart := 0;
  FEditor.SelCount := 4;
  FEditor.DeleteSelection;
  AssertTrue('modified', FEditor.Modified);
end;

function TTestSave.TempFilesLeft: Integer;
var
  SR: TSearchRec;
begin
  Result := 0;
  if FindFirst(FDir + '*.thtmp', faAnyFile, SR) = 0 then
  begin
    repeat
      Inc(Result);
    until FindNext(SR) <> 0;
    SysUtils.FindClose(SR);
  end;
end;

// the old file is there as it was, the editor still holds the changes
procedure TTestSave.CheckUntouched(const AWhat: string);
begin
  AssertTrue(AWhat + ': old file there', FileExists(FFile));
  AssertTrue(AWhat + ': old file intact', ReadFileBytes(FFile) = FOld);
  AssertEquals(AWhat + ': temporary files left', 0, TempFilesLeft);
  AssertTrue(AWhat + ': still modified', FEditor.Modified);
  AssertTrue(AWhat + ': changes kept', Content = Copy(FOld, 5, MaxInt));
  AssertEquals(AWhat + ': file name', FFile, FEditor.FileName);
end;

procedure TTestSave.CancelKeepsOldFile;
var
  Raised: Boolean;
begin
  // an old backup of an earlier save must survive the cancelled one too
  WriteFileBytes(FFile + '.bak', 'earlier backup');
  LoadAndChange;
  FEditor.CreateBackup := True;
  FEditor.OnProgress := CancelLater;
  Raised := False;
  try
    FEditor.Save;
  except
    on E: ETHHexEditor do
      Raised := True;
  end;
  AssertTrue('cancel raises', Raised);
  AssertTrue('progress called more than once', FCalls > 1);
  CheckUntouched('cancel');
  AssertEquals('old backup', 'earlier backup', ReadFileBytes(FFile + '.bak'));
  // the next save without cancel works and makes the backup
  FEditor.OnProgress := nil;
  FEditor.Save;
  AssertTrue('saved', ReadFileBytes(FFile) = Copy(FOld, 5, MaxInt));
  AssertTrue('backup', ReadFileBytes(FFile + '.bak') = FOld);
  AssertFalse('not modified', FEditor.Modified);
end;

procedure TTestSave.CancelWithoutBackup;
var
  Raised: Boolean;
begin
  // without a backup the old file must stay, too
  LoadAndChange;
  FEditor.CreateBackup := False;
  FEditor.OnProgress := CancelLater;
  Raised := False;
  try
    FEditor.Save;
  except
    on E: ETHHexEditor do
      Raised := True;
  end;
  AssertTrue('cancel raises', Raised);
  CheckUntouched('cancel without backup');
  AssertFalse('no backup', FileExists(FFile + '.bak'));
end;

procedure TTestSave.WriteErrorKeepsOldFile;
var
  Raised: Boolean;
begin
  LoadAndChange;
  FEditor.CreateBackup := True;
  FEditor.OnProgress := FailLater;
  Raised := False;
  try
    FEditor.Save;
  except
    on E: EWriteError do
      Raised := True;
  end;
  AssertTrue('the write error comes through', Raised);
  CheckUntouched('write error');
  AssertFalse('no backup', FileExists(FFile + '.bak'));
end;

procedure TTestSave.LockedBackup;
var
  h: THandle;
  Raised: Boolean;
begin
  // the old backup is open in another program: it cannot be replaced
  WriteFileBytes(FFile + '.bak', 'locked backup');
  LoadAndChange;
  FEditor.CreateBackup := True;
  h := LockFile(FFile + '.bak');
  AssertTrue('lock backup', h <> INVALID_HANDLE_VALUE);
  Raised := False;
  try
    try
      FEditor.Save;
    except
      on E: ETHHexEditor do
        Raised := True;
    end;
  finally
    CloseHandle(h);
  end;
  AssertTrue('locked backup raises', Raised);
  CheckUntouched('locked backup');
  AssertEquals('backup intact', 'locked backup', ReadFileBytes(FFile + '.bak'));
end;

procedure TTestSave.LockedTarget;
var
  h: THandle;
  Raised: Boolean;
begin
  LoadAndChange;
  FEditor.CreateBackup := False;
  h := LockFile(FFile);
  AssertTrue('lock file', h <> INVALID_HANDLE_VALUE);
  Raised := False;
  try
    try
      FEditor.Save;
    except
      on E: Exception do
        Raised := True;
    end;
  finally
    CloseHandle(h);
  end;
  AssertTrue('locked file raises', Raised);
  CheckUntouched('locked file');
  AssertFalse('no backup', FileExists(FFile + '.bak'));
end;

procedure TTestSave.LockedTargetWithBackup;
var
  h: THandle;
  Raised: Boolean;
begin
  LoadAndChange;
  FEditor.CreateBackup := True;
  h := LockFile(FFile);
  AssertTrue('lock file', h <> INVALID_HANDLE_VALUE);
  Raised := False;
  try
    try
      FEditor.Save;
    except
      on E: Exception do
        Raised := True;
    end;
  finally
    CloseHandle(h);
  end;
  AssertTrue('locked file raises', Raised);
  CheckUntouched('locked file with backup');
  AssertFalse('no backup', FileExists(FFile + '.bak'));
end;

procedure TTestSave.ReadOnlyTarget;
var
  Raised: Boolean;
begin
  FileSetAttr(FFile, faReadOnly);
  LoadAndChange;
  Raised := False;
  try
    FEditor.Save;
  except
    on E: EFOpenError do
      Raised := True;
  end;
  AssertTrue('read-only raises', Raised);
  CheckUntouched('read-only');
  AssertFalse('no backup', FileExists(FFile + '.bak'));
  FileSetAttr(FFile, 0);
end;

procedure TTestSave.MissingFolder;
var
  Raised: Boolean;
begin
  LoadAndChange;
  Raised := False;
  try
    FEditor.SaveToFile(FDir + 'not there\x.bin');
  except
    on E: Exception do
      Raised := True;
  end;
  AssertTrue('missing folder raises', Raised);
  CheckUntouched('missing folder');
  AssertFalse('nothing made', DirectoryExists(FDir + 'not there'));
end;

procedure TTestSave.WithoutBackup;
begin
  // a stale backup of an earlier session stays as it is
  WriteFileBytes(FFile + '.bak', 'stale');
  LoadAndChange;
  FEditor.CreateBackup := False;
  FEditor.Save;
  AssertTrue('saved', ReadFileBytes(FFile) = Copy(FOld, 5, MaxInt));
  AssertEquals('backup untouched', 'stale', ReadFileBytes(FFile + '.bak'));
  AssertFalse('not modified', FEditor.Modified);
  AssertEquals('temporary files left', 0, TempFilesLeft);
end;

procedure TTestSave.BackupNamesTheFileItself;
const
  // windows drops dots and spaces at the end of a name
  EXTS: array[0..6] of string = ('.', '..', ' ', '. ', ' .', '...', '');
var
  i: Integer;
  Other, LNew: string;
begin
  Other := FDir + 'other.bin';
  for i := Low(EXTS) to High(EXTS) do
  begin
    WriteFileBytes(FFile, FOld);
    WriteFileBytes(Other, 'other');
    SysUtils.DeleteFile(FFile + '.bak');
    SysUtils.DeleteFile(Other + '.bak');
    LoadAndChange;
    FEditor.CreateBackup := True;
    FEditor.BackupExtension := EXTS[i];
    LNew := Content;
    FEditor.Save;
    AssertTrue('saved with "' + EXTS[i] + '"', ReadFileBytes(FFile) = LNew);
    AssertTrue('backup with "' + EXTS[i] + '"', ReadFileBytes(FFile + '.bak') = FOld);
    FEditor.SaveToFile(Other);
    AssertTrue('saved as with "' + EXTS[i] + '"', ReadFileBytes(Other) = LNew);
    AssertEquals('other backup with "' + EXTS[i] + '"', 'other', ReadFileBytes(Other + '.bak'));
    AssertEquals('temporary files', 0, TempFilesLeft);
  end;
end;

procedure TTestSave.GateRefusesTheFileAsBackup;
const
  ENDS: array[0..3] of string = ('', '.', ' ', '.\..\data_äö.bin');
var
  Save: TGateSave;
  i: Integer;
  Raised: Boolean;
begin
  for i := Low(ENDS) to High(ENDS) do
  begin
    Raised := False;
    Save := TGateSave.Create(FFile);
    try
      Save.Stream.WriteBuffer(FOld[1], 5);
      try
        Save.Commit(FFile + ENDS[i]);
      except
        on E: EFileGate do
          Raised := True;
      end;
    finally
      Save.Free;
    end;
    AssertTrue('refused "' + ENDS[i] + '"', Raised);
    AssertTrue('old file "' + ENDS[i] + '"', ReadFileBytes(FFile) = FOld);
    AssertFalse('moved "' + ENDS[i] + '"', GateMoveToBackup(FFile, FFile + ENDS[i]));
    AssertTrue('still there "' + ENDS[i] + '"', ReadFileBytes(FFile) = FOld);
  end;
end;

{ a stream of a file cannot be renamed: its backup is a copy. an empty one has none }
procedure TTestSave.StreamWithBackup;

  procedure Save(const AOld: string; ABackup: Boolean);
  var
    LStream: string;
  begin
    LStream := FFile + ':strom';
    WriteFileBytes(LStream, AOld);
    FEditor.CreateBackup := True;
    FEditor.BackupExtension := '.bak';
    FEditor.LoadFromFile(LStream);
    FEditor.InsertBuffer(PChar('neu'), 3, 0, '', False);
    FEditor.SaveToFile(LStream);
    AssertEquals('saved', 'neu' + AOld, ReadFileBytes(LStream));
    AssertEquals('backup', ABackup, GateExists(LStream + '.bak'));
    if ABackup then
      AssertEquals('old data', AOld, ReadFileBytes(LStream + '.bak'));
  end;

begin
  Save('', False);
  Save('alter Inhalt', True);
end;

{ "Save selection" over another file keeps the old one as backup }
procedure TTestSave.RangeOverOtherFile;
var
  LOther: string;
begin
  LoadAndChange;
  FEditor.CreateBackup := True;
  FEditor.BackupExtension := '.bak';
  LOther := FFile + '2';
  WriteFileBytes(LOther, 'other');
  FEditor.SaveRangeCopy(LOther, 2, 3);
  AssertEquals('range', Copy(Content, 3, 3), ReadFileBytes(LOther));
  AssertEquals('backup', 'other', ReadFileBytes(LOther + '.bak'));
  AssertTrue('still modified', FEditor.Modified);
  SysUtils.DeleteFile(LOther + '.bak');
  SysUtils.DeleteFile(LOther);
  FEditor.SaveRangeCopy(LOther, 0, 1);
  AssertFalse('a new file has none', FileExists(LOther + '.bak'));
  SysUtils.DeleteFile(LOther);
end;

procedure TTestSave.RangeOverOwnFile;
var
  LRefused: Boolean;
begin
  LoadAndChange;
  LRefused := False;
  try
    // the same file, written in another way
    FEditor.SaveRangeCopy(ExtractFilePath(FFile) + '.\' + UpperCase(ExtractFileName(FFile)), 2, 3);
  except
    on ETHHexEditor do
      LRefused := True;
  end;
  AssertTrue('refused', LRefused);
  CheckUntouched('range over the own file');
end;

procedure TTestSave.RangeIntoStream;
begin
  LoadAndChange;
  FEditor.CreateBackup := True;
  WriteFileBytes(FFile + ':teil', 'other data');
  FEditor.SaveRangeCopy(FFile + ':teil', 2, 3);
  AssertEquals(Copy(Content, 3, 3), ReadFileBytes(FFile + ':teil'));
end;

{ the file is in use: the editor keeps its data and can still be edited }
procedure TTestSave.FailedLoadKeepsWritable;
var
  LLock: TFileStream;
  LFailed: Boolean;
  LBefore: string;
begin
  LoadAndChange;
  LBefore := Content;
  LFailed := False;
  LLock := TFileStream.Create(FFile, fmOpenReadWrite or fmShareExclusive);
  try
    try
      FEditor.LoadFromFile(FFile);
    except
      on EFOpenError do
        LFailed := True;
    end;
  finally
    LLock.Free;
  end;
  AssertTrue('failed', LFailed);
  AssertFalse('not read only', FEditor.ReadOnlyFile);
  AssertEquals('data', LBefore, Content);
end;

initialization
  RegisterTest(TTestSave);
end.
