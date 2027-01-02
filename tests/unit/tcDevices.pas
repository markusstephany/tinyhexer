(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ drives and process memory without real drives or foreign processes.
  drives: ReadDiskSectors/WriteDiskSectors (uUtils) and the drive window
  (TfmChild.OpenDiskImage, WriteSector) against an image file in the temp
  folder; the read-only view blocks writing, an image with the
  read-only attribute refuses it, cancelling tells how far it got.
  process memory: ReadProcMemory/WriteProcMemory (fdlgOpenProcess) and the
  process window (TfmChild.OpenProcessMemory, WriteProcessMemory) on blocks of
  this test program; a process that is gone gets nothing written.
  the windows are never shown and lie off the screen }
unit tcDevices;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, Controls, Windows, fpcunit, testregistry, uUtils,
  uStrings, uRun, uCmdEffect, fdlgOpenDisk, fdlgOpenProcess, ffmChild;

type
  TTestDiskImage = class(TTestCase)
  private
    FFile: string;
    FCalls, FLast: Integer;
    FCancelAt: Integer;
    FAsked: Integer;
    FMayChange: Boolean;
    procedure SectorChanging(Sender: TfmChild; var CanChange: Boolean);
    procedure Progress(Sender: TObject; Progress: Byte; var Cancel: Boolean);
    function Link(const Kind: TLinkNotify; const Value): Integer;
    function NewChild: TfmChild;
    function ImageInfo(AReadOnly: Boolean): TOpenDiskInfo;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ReadSectors;
    procedure PlaceOfTheWindow;
    procedure WriteSectors;
    procedure ShortReadFillsZeros;
    procedure ShortReadOverChunk;
    procedure ReadBehindEnd;
    procedure MissingDevice;
    procedure ReadOnlyAttribute;
    procedure LargeWithProgress;
    procedure WriteCancelled;
    procedure ReadCancelled;
    procedure ReadOnlyViewBlocksWriteSector;
    procedure ReadOnlyViewLaterBlocks;
    procedure ChangesAreAskedFor;
    procedure ReloadReadsAgain;
    procedure JumpsLoadSectors;
    procedure NoSuchSector;
    procedure SavedAsIsAFile;
    procedure CopyKeepsWindow;
    procedure ReadOnlyMark;
  end;

  { mounted volumes. DriveWithVolume writes: only to a drive that is given with
    TH_TESTDRIVE=\\.\PHYSICALDRIVEn and has one volume with the label THTEST (a
    vhd), as administrator; else it does nothing }
  TTestVolumes = class(TTestCase)
  published
    procedure HitsVolume;
    procedure SystemDrive;
    procedure DriveWithVolume;
  end;

  TTestProcessMemory = class(TTestCase)
  private
    FBlock: Pointer;
    function Link(const Kind: TLinkNotify; const Value): Integer;
    function NewChild: TfmChild;
    function OwnInfo: TMyProcessMemoryInfo;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ReadAndWriteOwnProcess;
    procedure NoAccessPage;
    procedure ReservedTail;
    procedure NoProcess;
    procedure BlockForScript;
    procedure StartTime;
    procedure WindowWritesBack;
    procedure WindowWritesSelection;
    procedure GoneProcessGetsNothing;
    procedure ReadOnlyMark;
    procedure ReloadReadsAgain;
  end;

implementation

const
  SECTOR = 4;
  // the chunk of ReadDiskSectors/WriteDiskSectors (uUtils) is 4 mb
  CHUNK = 4 * 1024 * 1024;

var
  FileCounter: Integer = 0;

// a new file name in the temp folder, unique for this run
function TempName(const Ext: string): string;
begin
  Inc(FileCounter);
  Result := Format('%sth_dev_%d_%d%s', [IncludeTrailingPathDelimiter(GetTempDir),
    GetCurrentProcessId, FileCounter, Ext]);
end;

procedure WriteBytes(const AName: string; const S: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AName, fmCreate);
  try
    if S <> '' then
      F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

function ReadBytes(const AName: string): RawByteString;
var
  F: TFileStream;
begin
  F := TFileStream.Create(AName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

function EdText(Child: TfmChild): RawByteString;
begin
  SetLength(Result, Child.Editor.DataSize);
  if Result <> '' then
    Child.Editor.ReadBuffer(Result[1], 0, Length(Result));
end;

{ TTestDiskImage }

procedure TTestDiskImage.SetUp;
begin
  FFile := TempName('.img');
  // 3 sectors of 4 bytes
  WriteBytes(FFile, 'AAAABBBBCCCC');
  FCalls := 0;
  FLast := -1;
  FCancelAt := -1;
end;

procedure TTestDiskImage.TearDown;
begin
  if FileExists(FFile) then
  begin
    FileSetAttr(FFile, faArchive);
    SysUtils.DeleteFile(FFile);
  end;
end;

{ counts the calls; cancels the call number FCancelAt, but never the last one
  (100) that comes in any case }
procedure TTestDiskImage.Progress(Sender: TObject; Progress: Byte; var Cancel: Boolean);
begin
  Inc(FCalls);
  FLast := Progress;
  if (FCalls = FCancelAt) and (Progress < 100) then
    Cancel := True;
end;

function TTestDiskImage.Link(const Kind: TLinkNotify; const Value): Integer;
begin
  Result := 0;
end;

// a drive window without the main window: never shown, off the screen
function TTestDiskImage.NewChild: TfmChild;
begin
  Result := TfmChild.Create(nil);
  Result.FormStyle := fsNormal;
  Result.Position := poDesigned;
  Result.ShowInTaskBar := stNever;
  Result.SetBounds(-3000, -3000, 400, 200);
end;

function TTestDiskImage.ImageInfo(AReadOnly: Boolean): TOpenDiskInfo;
begin
  Result := Default(TOpenDiskInfo);
  Result.Caption := 'img';
  Result.Device := FFile;
  Result.BytesPerSector := SECTOR;
  Result.FirstSector := 0;
  Result.LastSector := 2;
  Result.SectorsAtOnce := 1;
  Result.ReadOnly := AReadOnly;
end;

procedure TTestDiskImage.PlaceOfTheWindow;
var
  Child: TfmChild;
  S: string;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  Child := NewChild;
  try
    AssertTrue('set', Child.SetPlaceText('-2000, -2100,500,300'));
    AssertEquals('-2000,-2100,500,300', Child.PlaceText);
    for S in TStringArray.Create('', '1,2,3', '1,2,3,4,5', '1,2,0,4', 'a,2,3,4', '1,2,3,99999999') do
      AssertFalse(S, Child.SetPlaceText(S));
    AssertEquals('kept', '-2000,-2100,500,300', Child.PlaceText);
  finally
    Child.Free;
    NotifyLink := Old;
  end;
end;

procedure TTestDiskImage.ReadSectors;
var
  S: RawByteString;
begin
  SetLength(S, 2 * SECTOR);
  AssertEquals('read', 2 * SECTOR, ReadDiskSectors(S[1], FFile, SECTOR, 2 * SECTOR, nil, True));
  AssertEquals('sectors 1 and 2', 'BBBBCCCC', S);
end;

procedure TTestDiskImage.WriteSectors;
var
  S: RawByteString;
begin
  S := 'xyzw';
  AssertEquals('written', SECTOR, WriteDiskSectors(S[1], FFile, SECTOR, SECTOR, nil, True));
  AssertEquals('only sector 1 changed', 'AAAAxyzwCCCC', ReadBytes(FFile));
end;

{ the last sector is shorter than asked: what is there and zeros behind it }
procedure TTestDiskImage.ShortReadFillsZeros;
var
  S: RawByteString;
begin
  S := StringOfChar('#', 2 * SECTOR);
  // an error left by an earlier call must not count. CreateFileW usually resets
  // it anyway, so this only guards against a regression and proves nothing
  SetLastError(ERROR_ACCESS_DENIED);
  AssertEquals('read up to the end', SECTOR, ReadDiskSectors(S[1], FFile, 2 * SECTOR,
    2 * SECTOR, nil, True));
  AssertEquals('zeros behind the end', 'CCCC'#0#0#0#0, S);
end;

{ the end lies inside the second chunk of a larger read: a full chunk, the rest
  of the image and zeros behind it, no error }
procedure TTestDiskImage.ShortReadOverChunk;
var
  S, R: RawByteString;
  i: Integer;
begin
  SetLength(S, CHUNK + CHUNK div 2);
  for i := 1 to Length(S) do
    S[i] := AnsiChar(i mod 251);
  WriteBytes(FFile, S);
  // three chunks: with two the end would be read behind the loop
  SetLength(R, 3 * CHUNK);
  FillChar(R[1], Length(R), '#');
  SetLastError(ERROR_ACCESS_DENIED);
  AssertEquals('read up to the end', Length(S), ReadDiskSectors(R[1], FFile, 0,
    Length(R), Progress, True));
  AssertTrue('data', Copy(R, 1, Length(S)) = S);
  AssertTrue('zeros behind the end',
    Copy(R, Length(S) + 1, MaxInt) = StringOfChar(#0, Length(R) - Length(S)));
  AssertEquals('one full chunk and the end', 2, FCalls);
  AssertEquals('ends at 100', 100, FLast);
end;

{ nothing at all to read is an error, not an empty sector }
procedure TTestDiskImage.ReadBehindEnd;
var
  S: RawByteString;
begin
  S := StringOfChar('#', SECTOR);
  SetLastError(ERROR_ACCESS_DENIED);
  try
    ReadDiskSectors(S[1], FFile, 10 * SECTOR, SECTOR, nil, True);
    Fail('no error behind the end');
  except
    on E: EOSError do
      AssertEquals('end of file', ERROR_HANDLE_EOF, E.ErrorCode);
  end;
end;

procedure TTestDiskImage.MissingDevice;
var
  S: RawByteString;
begin
  S := StringOfChar('#', SECTOR);
  try
    ReadDiskSectors(S[1], FFile + '.none', 0, SECTOR, nil, True);
    Fail('read a missing device');
  except
    on E: EOSError do
      AssertEquals('read: file not found', ERROR_FILE_NOT_FOUND, E.ErrorCode);
  end;
  try
    WriteDiskSectors(S[1], FFile + '.none', 0, SECTOR, nil, True);
    Fail('wrote a missing device');
  except
    on E: EOSError do
      AssertEquals('write: file not found', ERROR_FILE_NOT_FOUND, E.ErrorCode);
  end;
  AssertFalse('nothing created', FileExists(FFile + '.none'));
end;

{ a write protected image (as a write protected medium): reading works,
  writing is refused by windows and changes nothing }
{ (readonly) only if nothing can be changed: "No editing", or an image that
  windows does not let be written }
procedure TTestDiskImage.ReadOnlyMark;
var
  C: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;

  procedure CheckMark(const AWhat: string; AExpected: Boolean);
  begin
    AssertEquals(AWhat, AExpected, C.IsReadOnly);
    AssertEquals(AWhat + ', title', AExpected, Pos(STR_FILE_READONLY, TCustomForm(C).Caption) > 0);
  end;

begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenDiskImage(ImageInfo(False), 0);
      CheckMark('writable', False);
      C.ReadOnlyView := True;
      CheckMark('no editing', True);
      C.CurrentSector := 1;
      CheckMark('no editing, next sector', True);
      C.Editor.ReadOnlyView := False;
      CheckMark('editing', False);
      AssertEquals('attribute set', 0, FileSetAttr(FFile, faReadOnly));
      C.CurrentSector := 2;
      CheckMark('write-protected', True);
      AssertEquals('attribute cleared', 0, FileSetAttr(FFile, 0));
      C.CurrentSector := 0;
      CheckMark('writable again', False);
    finally
      C.Free;
    end;
    C := NewChild;
    try
      C.OpenDiskImage(ImageInfo(True), 0);
      CheckMark('opened without editing', True);
    finally
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

procedure TTestDiskImage.ReadOnlyAttribute;
var
  S: RawByteString;
begin
  AssertEquals('attribute set', 0, FileSetAttr(FFile, faReadOnly));
  S := StringOfChar('#', SECTOR);
  AssertEquals('read', SECTOR, ReadDiskSectors(S[1], FFile, 0, SECTOR, nil, True));
  AssertEquals('sector 0', 'AAAA', S);
  S := 'xyzw';
  try
    WriteDiskSectors(S[1], FFile, 0, SECTOR, nil, True);
    Fail('wrote a write protected image');
  except
    on E: EOSError do
      AssertEquals('access denied', ERROR_ACCESS_DENIED, E.ErrorCode);
  end;
  AssertEquals('unchanged', 'AAAABBBBCCCC', ReadBytes(FFile));
end;

{ more than one chunk: written and read in pieces, the progress ends at 100 }
procedure TTestDiskImage.LargeWithProgress;
var
  S, R: RawByteString;
  i: Integer;
begin
  SetLength(S, 2 * CHUNK + 100);
  for i := 1 to Length(S) do
    S[i] := AnsiChar(i mod 251);
  WriteBytes(FFile, StringOfChar('O', Length(S)));
  AssertEquals('written', Length(S), WriteDiskSectors(S[1], FFile, 0, Length(S), Progress, True));
  AssertEquals('two chunks and the end', 3, FCalls);
  AssertEquals('write ends at 100', 100, FLast);
  FCalls := 0;
  SetLength(R, Length(S));
  AssertEquals('read', Length(S), ReadDiskSectors(R[1], FFile, 0, Length(R), Progress, True));
  AssertEquals('read: two chunks and the end', 3, FCalls);
  AssertEquals('read ends at 100', 100, FLast);
  AssertTrue('same data', R = S);
end;

{ cancelled after the first chunk: that is on the image, the rest is old, and
  the message says how far it got }
procedure TTestDiskImage.WriteCancelled;
var
  S, R: RawByteString;
begin
  S := StringOfChar('N', 2 * CHUNK + 100);
  WriteBytes(FFile, StringOfChar('O', Length(S)));
  FCancelAt := 1;
  try
    WriteDiskSectors(S[1], FFile, 0, Length(S), Progress, True);
    Fail('not cancelled');
  except
    on E: EOSError do
      raise;
    on E: Exception do
      AssertEquals('message', Format(STR_ERR_DISK_WRITE_CANCELLED, [CHUNK, Length(S)]), E.Message);
  end;
  AssertEquals('the end still reported', 100, FLast);
  R := ReadBytes(FFile);
  AssertEquals('size kept', Length(S), Length(R));
  AssertTrue('first chunk new', Copy(R, 1, CHUNK) = StringOfChar('N', CHUNK));
  AssertTrue('rest old', Copy(R, CHUNK + 1, MaxInt) = StringOfChar('O', Length(S) - CHUNK));
end;

procedure TTestDiskImage.ReadCancelled;
var
  S: RawByteString;
begin
  WriteBytes(FFile, StringOfChar('O', 2 * CHUNK + 100));
  SetLength(S, 2 * CHUNK + 100);
  FCancelAt := 1;
  try
    ReadDiskSectors(S[1], FFile, 0, Length(S), Progress, True);
    Fail('not cancelled');
  except
    on E: EAbort do ;
  end;
  AssertEquals('the end still reported', 100, FLast);
end;

{ opened read-only: the window shows the sector, WriteSector (also
  of scripts) is refused and the image unchanged; after the user switches the
  view off, the sector is written }
procedure TTestDiskImage.ReadOnlyViewBlocksWriteSector;
var
  C: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenDiskImage(ImageInfo(True), 1);
      AssertEquals('sector 1', 'BBBB', EdText(C));
      AssertTrue('disk', C.IsDisk and C.IsDiskImage);
      AssertTrue('read-only view', C.Editor.ReadOnlyView);
      AssertTrue('drive read-only', C.IsDiskReadOnly);
      AssertTrue('fixed size', C.Editor.NoSizeChange);
      try
        C.WriteSector;
        Fail('sector written in read-only view');
      except
        on E: Exception do
          AssertEquals('message', STR_ERR_DISK_READONLY, E.Message);
      end;
      AssertEquals('image unchanged', 'AAAABBBBCCCC', ReadBytes(FFile));

      C.ReadOnlyView := False;
      AssertFalse('drive writable', C.IsDiskReadOnly);
      // WriteBuffer (as scripts write) does not mark the data as changed
      C.Editor.WriteBuffer(PAnsiChar('z')^, 0, 1);
      C.Editor.Modified := True;
      C.WriteSector;
      AssertEquals('sector 1 written', 'AAAAzBBBCCCC', ReadBytes(FFile));
      AssertFalse('saved', C.Editor.Modified);
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ jumps to a place that is not loaded load its sectors }
procedure TTestDiskImage.SectorChanging(Sender: TfmChild; var CanChange: Boolean);
begin
  Inc(FAsked);
  CanChange := FMayChange;
end;

{ changed, then "No editing": another sector is not loaded without a question }
procedure TTestDiskImage.ChangesAreAskedFor;
var
  C: TfmChild;
  View: Boolean;
  Way: Integer;
  What: string;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;

  procedure Go;
  begin
    case Way of
      0: C.NextSector;
      1: C.PreviousSector;
      2: C.CurrentSector := 2;
      3: C.GotoPosition(5, soFromBeginning); // from the sector shown
    else
      C.GotoRange(9, 2);
    end;
  end;

begin
  Old := NotifyLink;
  NotifyLink := Link;
  GOnSectorChanging := SectorChanging;
  try
    C := NewChild;
    try
      for View in Boolean do
        for Way := 0 to 4 do
        begin
          What := Format('No editing %s, way %d', [BoolToStr(View, True), Way]);
          C.OpenDiskImage(ImageInfo(False), 1);
          C.ReadOnlyView := View;
          AssertFalse(What + ': nothing to write', C.CanWriteSector);
          C.Editor.WriteBuffer(PAnsiChar('q')^, 0, 1);
          C.Editor.Modified := True;
          AssertEquals(What + ': can write', not View, C.CanWriteSector);
          FAsked := 0;
          FMayChange := False;
          Go;
          AssertEquals(What + ': asked', 1, FAsked);
          AssertEquals(What + ': stays', 1, C.CurrentSector);
          AssertEquals(What + ': data kept', 'qBBB', EdText(C));
          AssertTrue(What + ': still changed', C.Editor.Modified);
          FMayChange := True;
          Go;
          AssertTrue(What + ': gone', C.CurrentSector <> 1);
          AssertFalse(What + ': not changed', C.Editor.Modified);
          FAsked := 0;
          C.CurrentSector := 1;
          AssertEquals(What + ': no question without changes', 0, FAsked);
        end;
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    GOnSectorChanging := nil;
    NotifyLink := Old;
  end;
end;

procedure TTestDiskImage.JumpsLoadSectors;
var
  C: TfmChild;
  Info: TOpenDiskInfo;
  S: string;
  i: Integer;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;

  procedure Check(const What: string; ASector, APos: Int64; const ASel: string);
  var
    T: string;
  begin
    AssertEquals(What + ': sector', ASector, C.CurrentSector);
    AssertEquals(What + ': position', APos, C.AbsoluteOffset +
      Min(C.Editor.SelStart, C.Editor.SelEnd));
    SetLength(T, C.Editor.SelCount);
    if T <> '' then
      C.Editor.ReadBuffer(T[1], Min(C.Editor.SelStart, C.Editor.SelEnd), Length(T));
    AssertEquals(What + ': selected', ASel, T);
  end;

begin
  // 20 sectors of 4 bytes, 4 of them loaded
  S := '';
  for i := 0 to 79 do
    S := S + Char(32 + i);
  WriteBytes(FFile, S);
  Info := ImageInfo(True);
  Info.LastSector := 19;
  Info.SectorsAtOnce := 4;
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenDiskImage(Info, 0);
      C.GotoPosition(5, soFromBeginning);
      Check('loaded', 0, 5, '');
      C.GotoPosition(41, soFromBeginning);
      Check('behind', 8, 41, '');
      C.GotoPosition(2, soFromCurrent);
      Check('in the view', 8, 43, '');
      C.GotoPosition(-30, soFromCurrent);
      Check('before', 1, 13, '');
      C.GotoPosition(1000, soFromBeginning);
      Check('behind the drive: end of the view', 1, 19, '');
      C.GotoPosition(75, soFromBeginning);
      Check('last sectors', 16, 79, '');
      C.GotoRange(20, 3);
      Check('range', 3, 20, Copy(S, 21, 3));
      C.GotoRange(24, 4);
      Check('range in the view', 3, 24, Copy(S, 25, 4));
      C.GotoRange(33, 14);
      Check('four sectors', 8, 33, Copy(S, 34, 14));
      C.GotoRange(10, 40);
      Check('longer than the view', 2, 10, Copy(S, 11, 14));
      AssertFalse('too long', C.ShowRange(10, 40));
      AssertFalse('behind the end', C.ShowRange(78, 4));
      Check('view kept', 2, 10, Copy(S, 11, 14));
      // the position list: end and negative count
      AssertTrue('entry', C.AbsoluteSelection(62, 3));
      AssertEquals('entry start', 62, C.AbsoluteOffset + C.Editor.SelStart);
      AssertFalse('entry behind the end', C.AbsoluteSelection(79, 3));
      // a part of a drive: sectors 5 to 9
      Info.FirstSector := 5;
      Info.LastSector := 9;
      C.OpenDiskImage(Info, 0);
      C.AbsolutePosition := 18;
      Check('part', 1, 18, '');
      C.AbsolutePosition := 30;
      Check('behind the part', 1, 4, '');
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ the view stays when the sector does not exist }
procedure TTestDiskImage.NoSuchSector;
var
  C: TfmChild;
  Info: TOpenDiskInfo;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;

  procedure Check(Sector: Int64);
  begin
    try
      C.CurrentSector := Sector;
      Fail('sector ' + IntToStr(Sector));
    except
      on E: Exception do
        AssertEquals('message', Format(STR_ERR_NO_SECTOR, [Sector, 2]), E.Message);
    end;
    AssertEquals('sector kept', 1, C.CurrentSector);
  end;

begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenDiskImage(ImageInfo(True), 1);
      Check(3);
      Check(-1);
      // more sectors at once than there are
      Info := ImageInfo(True);
      Info.SectorsAtOnce := 8;
      C.OpenDiskImage(Info, 1);
      C.GotoLastPossibleSector;
      AssertEquals('all in view', 0, C.CurrentSector);
      AssertEquals('all loaded', 3 * SECTOR, C.Editor.DataSize);
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ saved under a name the window shows that file: saving again writes the file,
  not the drive }
procedure TTestDiskImage.SavedAsIsAFile;
var
  C: TfmChild;
  Name: string;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Name := FFile + '.new';
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenDiskImage(ImageInfo(False), 1);
      C.SaveAs(Name);
      AssertFalse('no drive', C.IsDisk or C.IsDiskImage);
      C.Editor.Replace(PChar('new'), 0, SECTOR, 3);
      C.SaveFile;
      AssertEquals('the file', 'new', ReadBytes(Name));
      AssertEquals('image unchanged', 'AAAABBBBCCCC', ReadBytes(FFile));
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
    SysUtils.DeleteFile(Name);
  end;
end;

// a copy: the window stays with the drive and its changes
procedure TTestDiskImage.CopyKeepsWindow;
var
  C: TfmChild;
  Name, Before: string;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Name := FFile + '.copy';
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenDiskImage(ImageInfo(False), 1);
      C.Editor.Replace(PChar('new'), 0, SECTOR, 3);
      Before := C.Editor.FileName;
      C.Editor.SaveCopy(Name);
      AssertEquals('the copy', 'newB', ReadBytes(Name));
      AssertEquals('name', Before, C.Editor.FileName);
      AssertTrue('drive', C.IsDisk and C.IsDiskImage);
      AssertTrue('changes', C.Editor.Modified and C.Editor.CanUndo);
      // a file, too
      C.SaveAs(FFile + '.new');
      C.Editor.Replace(PChar('two'), 0, 3, 3);
      C.Editor.SaveCopy(Name);
      AssertEquals('second copy', 'twoB', ReadBytes(Name));
      AssertEquals('the file', 'newB', ReadBytes(FFile + '.new'));
      AssertTrue('changes of the file', C.Editor.Modified);
      try
        C.Editor.SaveCopy(FFile + '.new');
        Fail('its own file');
      except
        on E: Exception do
          AssertTrue(E.Message, Pos('is the file of this window', E.Message) > 0);
      end;
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
    SysUtils.DeleteFile(Name);
    SysUtils.DeleteFile(FFile + '.new');
  end;
end;

{ the current view counts, not the one when opened }
procedure TTestDiskImage.ReadOnlyViewLaterBlocks;
var
  C: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenDiskImage(ImageInfo(False), 2);
      AssertFalse('writable', C.IsDiskReadOnly);
      C.Editor.WriteBuffer(PAnsiChar('q')^, 0, 1);
      C.ReadOnlyView := True;
      AssertTrue('read-only now', C.IsDiskReadOnly);
      try
        C.WriteSector;
        Fail('sector written in read-only view');
      except
        on E: Exception do
          AssertEquals('message', STR_ERR_DISK_READONLY, E.Message);
      end;
      AssertEquals('image unchanged', 'AAAABBBBCCCC', ReadBytes(FFile));
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ the same sectors again, without a question; an error leaves the window alone }
procedure TTestDiskImage.ReloadReadsAgain;
var
  C: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      AssertFalse('nothing to reload', C.CanReload);
      C.OpenDiskImage(ImageInfo(False), 1);
      AssertTrue(C.CanReload);
      C.Editor.WriteBuffer(PAnsiChar('q')^, 0, 1);
      C.Editor.Modified := True;
      with TFileStream.Create(FFile, fmOpenWrite or fmShareDenyNone) do
      try
        Position := SECTOR;
        WriteBuffer(PAnsiChar('new!')^, 4);
      finally
        Free;
      end;
      C.Reload;
      AssertEquals('read again', 'new!', C.Editor.AsText);
      AssertEquals('sector', 1, C.CurrentSector);
      AssertFalse('no changes', C.Editor.Modified or C.Editor.CanUndo);
      AssertFalse('still writable', C.IsDiskReadOnly);
      C.Editor.WriteBuffer(PAnsiChar('q')^, 0, 1);
      C.Editor.Modified := True;
      AssertTrue('deleted', SysUtils.DeleteFile(FFile));
      try
        C.Reload;
        Fail('read without the image');
      except
        on E: EOSError do ;
      end;
      AssertEquals('as before', 'qew!', C.Editor.AsText);
      AssertTrue('still changed', C.Editor.Modified);
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ TTestProcessMemory }

const
  TEXT = 'MPTH-Prozess';

procedure TTestProcessMemory.SetUp;
begin
  FBlock := VirtualAlloc(nil, 4096, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  AssertTrue('block', FBlock <> nil);
  StrPCopy(PAnsiChar(FBlock), TEXT);
end;

procedure TTestProcessMemory.TearDown;
begin
  if FBlock <> nil then
    VirtualFree(FBlock, 0, MEM_RELEASE);
  FBlock := nil;
end;

function TTestProcessMemory.Link(const Kind: TLinkNotify; const Value): Integer;
begin
  Result := 0;
end;

function TTestProcessMemory.NewChild: TfmChild;
begin
  Result := TfmChild.Create(nil);
  Result.FormStyle := fsNormal;
  Result.Position := poDesigned;
  Result.ShowInTaskBar := stNever;
  Result.SetBounds(-3000, -3000, 400, 200);
end;

function TTestProcessMemory.OwnInfo: TMyProcessMemoryInfo;
begin
  Result := Default(TMyProcessMemoryInfo);
  Result.cPID := GetCurrentProcessId;
  Result.szProc := ExtractFileName(ParamStr(0));
  Result._BaseAddress := FBlock;
  Result._MaxBlockSize := 4096;
  Result.StartTime := ProcessStartTime(GetCurrentProcessId);
end;

procedure TTestProcessMemory.ReadAndWriteOwnProcess;
var
  S: RawByteString;
begin
  SetLength(S, Length(TEXT));
  AssertTrue('read', ReadProcMemory(S[1], GetCurrentProcessId, PtrUInt(FBlock), Length(S)));
  AssertEquals('content', TEXT, S);
  S := 'mp';
  AssertTrue('written', WriteProcMemory(S[1], GetCurrentProcessId, PtrUInt(FBlock) + 1, Length(S)));
  AssertEquals('in memory', 'MmpH-Prozess', StrPas(PAnsiChar(FBlock)));
end;

{ a page without access: neither read nor written, windows says why }
procedure TTestProcessMemory.NoAccessPage;
var
  S: RawByteString;
  OldProt: DWORD;
begin
  AssertTrue('protected', VirtualProtect(FBlock, 4096, PAGE_NOACCESS, OldProt));
  try
    SetLength(S, 4);
    SetLastError(0);
    AssertFalse('read', ReadProcMemory(S[1], GetCurrentProcessId, PtrUInt(FBlock), Length(S)));
    AssertTrue('read: error kept', GetLastError <> 0);
    S := 'XXXX';
    SetLastError(0);
    AssertFalse('written', WriteProcMemory(S[1], GetCurrentProcessId, PtrUInt(FBlock), Length(S)));
    AssertTrue('write: error kept', GetLastError <> 0);
  finally
    VirtualProtect(FBlock, 4096, PAGE_READWRITE, OldProt);
  end;
  AssertEquals('unchanged', TEXT, StrPas(PAnsiChar(FBlock)));
end;

{ a block that runs into reserved, not committed memory is not read in part }
procedure TTestProcessMemory.ReservedTail;
var
  P: Pointer;
  S: RawByteString;
begin
  P := VirtualAlloc(nil, 2 * 65536, MEM_RESERVE, PAGE_NOACCESS);
  AssertTrue('reserved', P <> nil);
  try
    AssertTrue('first page', VirtualAlloc(P, 4096, MEM_COMMIT, PAGE_READWRITE) <> nil);
    SetLength(S, 2 * 4096);
    AssertFalse('read over the end', ReadProcMemory(S[1], GetCurrentProcessId, PtrUInt(P), Length(S)));
    AssertFalse('written over the end', WriteProcMemory(S[1], GetCurrentProcessId, PtrUInt(P), Length(S)));
  finally
    VirtualFree(P, 0, MEM_RELEASE);
  end;
end;

{ process 0 (the idle process) cannot be opened }
procedure TTestProcessMemory.NoProcess;
var
  S: RawByteString;
begin
  SetLength(S, 4);
  AssertFalse('read', ReadProcMemory(S[1], 0, PtrUInt(FBlock), Length(S)));
  AssertFalse('written', WriteProcMemory(S[1], 0, PtrUInt(FBlock), Length(S)));
  AssertEquals('unchanged', TEXT, StrPas(PAnsiChar(FBlock)));
end;

procedure TTestProcessMemory.BlockForScript;
var
  Info: TMyProcessMemoryInfo;
  Own, Addr: string;

  procedure Refused(const What, AProc, AAddr, ASize, Say: string);
  begin
    try
      ProcessMemoryAt(AProc, AAddr, ASize, False);
    except
      on E: Exception do
      begin
        AssertTrue(What + ': ' + E.Message, Pos(Say, E.Message) > 0);
        Exit;
      end;
    end;
    Fail(What);
  end;

begin
  Own := IntToStr(GetCurrentProcessId);
  Addr := IntToStr(Int64(PtrUInt(FBlock)) + 5);
  Info := ProcessMemoryAt(Own, Addr, '', True);
  AssertEquals('name', LowerCase(ExtractFileName(ParamStr(0))), LowerCase(Info.szProc));
  AssertEquals('address', PtrUInt(FBlock) + 5, PtrUInt(Info._BaseAddress));
  AssertEquals('to the end of the block', 4096 - 5, Int64(Info._MaxBlockSize));
  AssertTrue('unicode', Info.bIsUtf16);
  AssertEquals('start', ProcessStartTime(GetCurrentProcessId), Info.StartTime);
  Info := ProcessMemoryAt(Own, '$' + IntToHex(PtrUInt(FBlock), 1), '16', False);
  AssertEquals('size', 16, Int64(Info._MaxBlockSize));
  Refused('no process', 'th-no-such-program.exe', Addr, '', 'There is no process');
  Refused('several', 'svchost.exe', Addr, '', 'several');
  Refused('no address', Own, '', '', 'no memory');
  Refused('free memory', Own, '16', '', 'no memory');
  Refused('bad size', Own, Addr, '-1', 'no size');
  Refused('size text', Own, Addr, 'x', 'no size');
end;

procedure TTestProcessMemory.StartTime;
begin
  AssertTrue('own process', ProcessStartTime(GetCurrentProcessId) <> 0);
  AssertEquals('same each time', ProcessStartTime(GetCurrentProcessId),
    ProcessStartTime(GetCurrentProcessId));
  AssertEquals('no process', 0, ProcessStartTime(0));
end;

procedure TTestProcessMemory.WindowWritesBack;
var
  C: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenProcessMemory(OwnInfo);
      AssertTrue('virtual', C.IsVirtual);
      AssertEquals('size', 4096, C.Editor.DataSize);
      AssertEquals('content', TEXT, Copy(EdText(C), 1, Length(TEXT)));
      AssertTrue('fixed size', C.Editor.NoSizeChange);
      AssertEquals('base', PtrUInt(FBlock), C.VMemBaseAddress);
      AssertEquals('source', 'process', C.SourceKind);
      AssertEquals('program', ExtractFileName(ParamStr(0)), C.SourceName);
      AssertEquals('address', Int64(PtrUInt(FBlock)), C.SourceStart);
      AssertEquals('bytes', 4096, C.SourceCount);
      C.Editor.WriteBuffer(PAnsiChar('m')^, 0, 1);
      C.Editor.Modified := True;
      C.WriteProcessMemory(C.VMemBaseAddress, False);
      AssertEquals('written back', 'mPTH-Prozess', StrPas(PAnsiChar(FBlock)));
      AssertFalse('saved', C.Editor.Modified);
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ the mark says the same as windows when the memory is written }
procedure TTestProcessMemory.ReadOnlyMark;
const
  PAGES: array[0..4] of DWORD = (PAGE_READWRITE, PAGE_READONLY, PAGE_EXECUTE_READ,
    PAGE_EXECUTE_READWRITE, PAGE_WRITECOPY);
var
  C: TfmChild;
  Info: TMyProcessMemoryInfo;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
  P, Before: DWORD;
  Written: Boolean;
  B: AnsiChar;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    for P in PAGES do
    begin
      // private memory cannot be copied on write
      if not VirtualProtect(FBlock, 4096, P, @Before) then
        Continue;
      B := 'M';
      Written := WriteProcMemory(B, GetCurrentProcessId, PtrUInt(FBlock), 1);
      Info := OwnInfo;
      Info._Protect := P;
      C := NewChild;
      try
        C.OpenProcessMemory(Info);
        AssertEquals('protection ' + IntToHex(P, 2), not Written, C.IsReadOnly);
        AssertEquals('title ' + IntToHex(P, 2), not Written,
          Pos(STR_FILE_READONLY, TCustomForm(C).Caption) > 0);
      finally
        C.Free;
      end;
    end;
    AssertFalse('read-only memory', ProtectionWritable(PAGE_READONLY));
  finally
    VirtualProtect(FBlock, 4096, PAGE_READWRITE, @Before);
    NotifyLink := Old;
  end;
end;

{ only the selection: the other changes stay in the window }
procedure TTestProcessMemory.WindowWritesSelection;
var
  C: TfmChild;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenProcessMemory(OwnInfo);
      C.Editor.WriteBuffer(PAnsiChar('x')^, 0, 1);
      C.Editor.WriteBuffer(PAnsiChar('XY')^, 5, 2);
      C.Editor.SelStart := 5;
      C.Editor.SelCount := 2;
      AssertEquals('selection', 2, Abs(C.Editor.SelCount));
      C.WriteProcessMemory(C.VMemBaseAddress, True);
      AssertEquals('selection written', 'MPTH-XYozess', StrPas(PAnsiChar(FBlock)));
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ another start time: the process number belongs to another process now, so
  nothing is written }
procedure TTestProcessMemory.GoneProcessGetsNothing;
var
  C: TfmChild;
  Info: TMyProcessMemoryInfo;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    Info := OwnInfo;
    Info.StartTime := Info.StartTime - 1;
    C := NewChild;
    try
      C.OpenProcessMemory(Info);
      C.Editor.WriteBuffer(PAnsiChar('m')^, 0, 1);
      C.Editor.Modified := True;
      try
        C.WriteProcessMemory(C.VMemBaseAddress, False);
        Fail('written into another process');
      except
        on E: Exception do
          AssertEquals('message', Format(STR_PROC_GONE, [C.VMemProcess]), E.Message);
      end;
      AssertEquals('unchanged', TEXT, StrPas(PAnsiChar(FBlock)));
      AssertTrue('still modified', C.Editor.Modified);
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

procedure TTestProcessMemory.ReloadReadsAgain;
var
  C: TfmChild;
  Info: TMyProcessMemoryInfo;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
  S: string;
begin
  Old := NotifyLink;
  NotifyLink := Link;
  try
    C := NewChild;
    try
      C.OpenProcessMemory(OwnInfo);
      AssertTrue(C.CanReload);
      C.Editor.WriteBuffer(PAnsiChar('q')^, 0, 1);
      C.Editor.Modified := True;
      C.ReadOnlyView := True;
      PAnsiChar(FBlock)[1] := 'x';
      C.Reload;
      AssertEquals('read again', 'MxTH', Copy(C.Editor.AsText, 1, 4));
      AssertEquals('size', 4096, C.Editor.DataSize);
      AssertFalse('no changes', C.Editor.Modified or C.Editor.CanUndo);
      AssertTrue('view kept', C.Editor.ReadOnlyView);
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
    // ended: a message, and the window stays
    Info := OwnInfo;
    Info.StartTime := Info.StartTime - 1;
    C := NewChild;
    try
      C.OpenProcessMemory(Info);
      C.Editor.WriteBuffer(PAnsiChar('q')^, 0, 1);
      C.Editor.Modified := True;
      S := C.Editor.AsText;
      try
        C.Reload;
        Fail('read from another process');
      except
        on E: Exception do
          AssertEquals('message', Format(STR_PROC_GONE_READ, [C.VMemProcess]), E.Message);
      end;
      AssertTrue('as before', (C.Editor.AsText = S) and C.Editor.Modified);
    finally
      C.Editor.Modified := False;
      C.Free;
    end;
  finally
    NotifyLink := Old;
  end;
end;

{ TTestVolumes }

procedure TTestVolumes.HitsVolume;
const
  MB = 1024 * 1024;
begin
  AssertFalse('before', WriteHitsVolume(0, MB, MB, 5 * MB));
  AssertTrue('one sector into it', WriteHitsVolume(0, MB + 512, MB, 5 * MB));
  AssertTrue('inside', WriteHitsVolume(2 * MB, 512, MB, 5 * MB));
  AssertTrue('last sector', WriteHitsVolume(6 * MB - 512, 512, MB, 5 * MB));
  AssertFalse('behind', WriteHitsVolume(6 * MB, 512, MB, 5 * MB));
  AssertTrue('around', WriteHitsVolume(0, 20 * MB, MB, 5 * MB));
  AssertFalse('boot sectors', WriteHitsVolume(MB, 8192, MB, 5 * MB));
  AssertTrue('more than the boot sectors', WriteHitsVolume(MB, 8704, MB, 5 * MB));
end;

function OpenDevice(const AName: string; AAccess: DWORD): THandle;
begin
  Result := CreateFileW(PWideChar(UnicodeString(AName)), AAccess,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
end;

// only looks: the volume of windows is found, by its letter and as a part of it
procedure TTestVolumes.SystemDrive;
var
  h: THandle;
  V: TMountedVolumes;
  Letter: string;
begin
  Letter := Copy(SysUtils.GetEnvironmentVariable('SystemRoot'), 1, 2);
  h := OpenDevice('\\.\' + Letter, 0);
  AssertTrue('opened', h <> INVALID_HANDLE_VALUE);
  try
    V := MountedVolumesAt(h, 1024 * 1024, 512);
    AssertEquals('one', 1, Length(V));
    AssertEquals('letter', Letter, Copy(V[0].Title, 1, 2));
    AssertTrue('the device itself', V[0].IsDevice);
    AssertEquals('boot sectors', 0, Length(MountedVolumesAt(h, 0, 512)));
  finally
    CloseHandle(h);
  end;
end;

var
  UnmountAnswer: Boolean;
  UnmountAsked: string;

function AnswerUnmount(const AText: string): Boolean;
begin
  UnmountAsked := AText;
  Result := UnmountAnswer;
end;

procedure TTestVolumes.DriveWithVolume;
const
  POS_IN = 80 * 1024 * 1024; // in the free part of the volume
  LEN = 65536;
var
  Drive, Root, S, Old, Back: RawByteString;
  h: THandle;
  V: TMountedVolumes;
  OldAsk: function(const AText: string): Boolean;
  F: TextFile;

  function Write(AAnswer: Boolean): string;
  begin
    UnmountAnswer := AAnswer;
    UnmountAsked := '';
    Result := '';
    try
      WriteDiskSectors(S[1], Drive, POS_IN, LEN, nil, False);
    except
      on E: Exception do
        Result := E.Message;
    end;
  end;

begin
  Drive := SysUtils.GetEnvironmentVariable('TH_TESTDRIVE');
  if Drive = '' then
    Ignore('no drive in TH_TESTDRIVE');
  h := OpenDevice(Drive, GENERIC_READ);
  AssertTrue('opened', h <> INVALID_HANDLE_VALUE);
  V := MountedVolumesAt(h, POS_IN, LEN);
  CloseHandle(h);
  AssertEquals('one volume', 1, Length(V));
  AssertTrue('the test drive: ' + V[0].Title, Pos('(THTEST)', V[0].Title) > 0);
  Root := Copy(V[0].Title, 1, 2) + '\';
  SetLength(Old, LEN);
  SetLength(Back, LEN);
  S := StringOfChar('T', LEN);
  ReadDiskSectors(Old[1], Drive, POS_IN, LEN, nil, False);
  OldAsk := OnAskUnmount;
  OnAskUnmount := @AnswerUnmount;
  try
    AssertEquals('no', Format(STR_VOLUME_MOUNTED, [V[0].Title]), Write(False));
    AssertTrue('asked', Pos(V[0].Title, UnmountAsked) > 0);
    ReadDiskSectors(Back[1], Drive, POS_IN, LEN, nil, False);
    AssertTrue('unchanged after no', Back = Old);

    RunBegin(akOwnScript, 'test');
    try
      AssertEquals('script', Format(STR_VOLUME_MOUNTED, [V[0].Title]), Write(True));
      AssertEquals('a script does not ask', '', UnmountAsked);
    finally
      RunEnd(0);
    end;

    AssignFile(F, Root + 'open.txt');
    Rewrite(F);
    try
      AssertTrue('in use', Pos('cannot be unmounted', Write(True)) > 0);
      WriteLn(F, 'still there');
    finally
      CloseFile(F);
    end;
    ReadDiskSectors(Back[1], Drive, POS_IN, LEN, nil, False);
    AssertTrue('unchanged while in use', Back = Old);

    AssertEquals('yes', '', Write(True));
    ReadDiskSectors(Back[1], Drive, POS_IN, LEN, nil, False);
    AssertTrue('written', Back = S);
    AssertTrue('mounted again', FileExists(Root + 'open.txt'));

    // the volume itself, through its letter
    Drive := '\\.\' + Copy(Root, 1, 2);
    S := StringOfChar('U', LEN);
    AssertEquals('letter: no', Format(STR_VOLUME_MOUNTED, [V[0].Title]), Write(False));
    AssertEquals('letter: yes', '', Write(True));
    ReadDiskSectors(Back[1], Drive, POS_IN, LEN, nil, False);
    AssertTrue('letter: written', Back = S);
    // the boot sectors of a mounted volume need no question
    SetLength(S, 8192);
    ReadDiskSectors(S[1], Drive, 0, 8192, nil, False);
    UnmountAsked := '';
    AssertEquals('boot sectors', 8192, WriteDiskSectors(S[1], Drive, 0, 8192, nil, False));
    AssertEquals('not asked', '', UnmountAsked);
    AssertTrue('mounted at the end', FileExists(Root + 'open.txt'));
  finally
    OnAskUnmount := OldAsk;
  end;
end;

initialization
  RegisterTest(TTestVolumes);
  RegisterTest(TTestDiskImage);
  RegisterTest(TTestProcessMemory);
end.
