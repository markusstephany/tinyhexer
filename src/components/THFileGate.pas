(*
  Tiny Hexer - the only way to files
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  nothing else in the program opens, writes, renames or deletes a file
  (tcGateUsage looks for it), so a permission is asked for at one place.

  a name that may come from outside (a dialog, a script, an ai tool, the
  clipboard) goes through TGateFileStream, TGateSave and the Gate* functions:
  OnFileGate is told before anything happens and raises if it is not allowed.

  the files of the program itself, whose names no script can choose (settings,
  temporary files, logs), use TOwnFileStream and the Own* functions.

  the components do not know who acts, that is behind OnFileGate
*)
unit THFileGate;

{$mode objfpc}{$H+}

interface

uses
  Windows, Classes, SysUtils;

type
  TFileUse = (
    fuProbe,    // is it there, how large, which attributes; not the contents
    fuRead,
    fuWrite,
    fuDelete
  );

  EFileGate = class(Exception);

  TDataStream = record
    Name: string; // without the colon and the type
    Size: Int64;
  end;
  TDataStreams = array of TDataStream;

  // for names from outside
  TGateFileStream = class(TFileStream)
  public
    constructor Create(const AFileName: string; AMode: Word);
    // an existing file is emptied, not replaced: it keeps its attributes
    constructor CreateEmpty(const AFileName: string; AMode: Word);
  end;

  { the files of a script: small writes are collected. what is collected goes to
    the file before anybody looks at any file (FileGate, FlushGateFiles), a
    failure then raises EWriteError with the name.
    small reads get more than they need, for the next ones. that lasts only for
    a tick of the system (about 16 ms), as another program may write to the
    file, and ends when one of these streams writes }
  TGateBufStream = class(TGateFileStream)
  private
    FBuf: array of Byte;
    FUsed: Integer;
    // read ahead. FAhead: the position is FPos, not that of the handle
    FAhead: Boolean;
    FRead: array of Byte;
    FPos, FReadStart, FFileSize: Int64;
    FReadLen, FBlock: Integer;
    FReadTick, FReadWrites: QWord;
    procedure WriteOut;
    procedure ReadBegin;
    procedure ReadEnd;
    procedure CheckRead;
    procedure Fill;
  public
    destructor Destroy; override;
    procedure AfterConstruction; override;
    // the file and the position of its handle are as they should be
    procedure Flush;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
    procedure SetSize(const NewSize: Int64); override;
  end;

  // for files of the program
  TOwnFileStream = class(TFileStream);

  { nobody else has a lock with this name meanwhile, also no program with other
    rights: a file that is gone with the lock or the program. after AWait
    milliseconds, or if the folder cannot be written, it goes on without }
  TFileLock = class
  private
    FHandle: THandle;
  public
    constructor Create(const AFileName: string; AWait: Cardinal);
    destructor Destroy; override;
    function Locked: Boolean;
  end;

  { writes a file so that a cancelled or failed save (esc, disk full, crash)
    leaves the old one as it was: the data go to a temporary file next to it,
    and only Commit lets that replace the target (ReplaceFileW keeps the
    attributes, the security and the streams of the old file and makes the
    backup at the same time). freed without Commit: nothing has happened.
    a stream of a file is written at once, Commit has no effect. a device is
    refused: drives have their own gate and question }
  TGateSave = class
  private
    FName, FTmp: string;
    FStream: TFileStream;
    procedure Fail(const AMsg: string);
  public
    // ABackup: the name for the old file if there is one, '' for none
    constructor Create(const AFileName: string; const ABackup: string = '');
    destructor Destroy; override;
    // ABackup: the name for the old file, '' for none
    procedure Commit(const ABackup: string);
    property Stream: TFileStream read FStream;
  end;

var
  // raises if it is not allowed; nil: everything is
  OnFileGate: procedure(AUse: TFileUse; const AFileName: string) = nil;
  // instead of it for a write that keeps the old file under another name
  OnBackupGate: procedure(const AFileName, ABackup: string) = nil;

procedure FileGate(AUse: TFileUse; const AFileName: string);
// writes what the files of scripts have collected: something outside may look at them
procedure FlushGateFiles;
// \\.\c:, \\?\GLOBALROOT\...: anything but a file with a drive or a server
function IsDeviceName(const AFileName: string): Boolean;
// a stream of a file (c:\x.bin:stream): windows cannot replace it
function WrittenInPlace(const AFileName: string): Boolean;

{ for who guards the gate, asks nobody: the name of the file windows opens for
  AFileName, without links, short names and substituted drives. what is not
  there yet keeps its name in the real folder. AFollow False: a link is not
  followed itself, only those on the way to it. '' for a link that leads to
  nothing }
function RealFileName(const AFileName: string; AFollow: Boolean): string;
{ both are the same, also over different ways (\\localhost\c$). by name if one
  of them is not there }
function SameFolder(const A, B: string): Boolean;

type
  { the same for many names. windows is asked only once for each of them, so it is
    for one check, not to be kept }
  TFileNodes = class
  private type
    TNode = record
      Name: string;
      Found: Boolean;
      Info: TByHandleFileInformation;
    end;
    TReal = record
      Name, Real: string;
    end;
  private
    FNodes: array of TNode;
    FReals: array of TReal;
    function Find(const AName: string): Integer;
  public
    function SameFolder(const A, B: string): Boolean;
    // also over a hard link
    function SameFile(const A, B: string): Boolean;
    // it is there, and no folder
    function IsFile(const AName: string): Boolean;
    // RealFileName, links are followed
    function RealName(const AName: string): string;
  end;

{ opens a file for an editor. AReadOnly: it cannot be written now. raises
  EFOpenError with the reason of windows }
function GateOpenRead(const AFileName: string; out AReadOnly: Boolean): TFileStream;
// a file, or a stream of one (name:stream), or a device
function GateExists(const AFileName: string): Boolean;
// only an ordinary file
function GateFileExists(const AFileName: string): Boolean;
// -1 if there is none
function GateSize(const AFileName: string): Int64;
function GateInfo(const AFileName: string; out AInfo: TByHandleFileInformation): Boolean;
{ the beginning of a stream that windows keeps with a file. only a probe for
  the gate: the program asks where the file is from, nobody gets to see it.
  False with the reason in GetLastError }
function GateReadNote(const AFileName, AStream: string; AMax: Integer;
  out S: RawByteString): Boolean;
// the alternate data streams of a file or folder
function GateStreams(const AFileName: string): TDataStreams;
// the names of the files that fit, sorted, without their path
function GateList(const AMask: string): TStringList;
// with those above it
function GateFolder(const AFolder: string): Boolean;
function GateDelete(const AFileName: string): Boolean;
function GateRename(const AOld, ANew: string): Boolean;
// cuts it off, or adds zeros
function GateResize(const AFileName: string; ASize: Int64): Boolean;
// nil: this time stays
function GateSetTimes(const AFileName: string;
  ACreated, AAccessed, AWritten: PFileTime): Boolean;
function GateSetAttributes(const AFileName: string; AAttributes: DWORD): Boolean;
{ moves the file away before it is written in place, also a stream of a file.
  belongs to a write, so the gate is asked for AFileName }
function GateMoveToBackup(const AFileName, ABackup: string): Boolean;

{ GateSize without asking: for what the program shows by itself about a file
  that is open already }
function OwnSize(const AFileName: string): Int64;
function OwnDelete(const AFileName: string): Boolean;
function OwnRename(const AOld, ANew: string): Boolean;
function OwnFolder(const AFolder: string): Boolean;
// GateList without asking: files of the program in its own folders
function OwnList(const AMask: string): TStringList;
// AFrom from outside: ask the gate before
function OwnCopy(const AFrom, ATo: string): Boolean;
// reserves the name: an empty new file, False if there is one already
function OwnReserve(const AFileName: string): Boolean;
{ a small file in one step: there is always either the old or the new one.
  ATmpName: '' for AFileName.tmp }
procedure WriteFileAtomic(const AFileName: string; const AData: RawByteString;
  const ATmpName: string = '');

implementation

uses
  THWinApi;

const
  // missing in the windows unit of fpc
  REPLACEFILE_IGNORE_MERGE_ERRORS = 2;
  ERROR_UNABLE_TO_MOVE_REPLACEMENT_2 = 1177;
  MOVEFILE_WRITE_THROUGH = 8;
  FILE_FLAG_OPEN_REPARSE_POINT = $00200000;

  ERR_FILE_OPEN_FAILED = 'Cannot open %s.' + #13#10 + '(%s.)';

function ReplaceFileW(lpReplacedFileName, lpReplacementFileName,
  lpBackupFileName: PWideChar; dwReplaceFlags: DWORD; lpExclude,
  lpReserved: Pointer): BOOL; stdcall; external 'kernel32.dll';

function GetFinalPathNameByHandleW(hFile: THandle; lpszFilePath: PWideChar;
  cchFilePath, dwFlags: DWORD): DWORD; stdcall; external 'kernel32.dll';

const
  STREAM_INFO_STANDARD = 0;

type
  TStreamData = record // WIN32_FIND_STREAM_DATA
    Size: Int64;
    Name: array[0..MAX_PATH + 35] of WideChar;
  end;

function FindFirstStreamW(lpFileName: PWideChar; InfoLevel: DWORD;
  out lpFindStreamData: TStreamData; dwFlags: DWORD): THandle; stdcall;
  external 'kernel32.dll';
function FindNextStreamW(hFindStream: THandle;
  out lpFindStreamData: TStreamData): BOOL; stdcall; external 'kernel32.dll';

function W(const S: string): UnicodeString;
begin
  Result := UTF8Decode(S);
end;

var
  BufStreams: TList = nil; // of TGateBufStream with something collected or read ahead
  BufWrites: QWord = 0;    // how often they have written

constructor TFileLock.Create(const AFileName: string; AWait: Cardinal);
var
  T, Denied: QWord;
  Err: DWORD;
begin
  inherited Create;
  T := GetTickCount64;
  Denied := 0;
  repeat
    FHandle := CreateFileW(PWideChar(W(AFileName)), GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
      FILE_ATTRIBUTE_HIDDEN or FILE_FLAG_DELETE_ON_CLOSE, 0);
    if Locked then
      Exit;
    Err := GetLastError;
    // denied: just being deleted, or all the time: there is no right to write
    if Err = ERROR_ACCESS_DENIED then
    begin
      if Denied = 0 then
        Denied := GetTickCount64
      else if GetTickCount64 - Denied >= 200 then
        Exit;
    end
    else if Err = ERROR_SHARING_VIOLATION then
      Denied := 0
    else
      Exit;
    Sleep(10);
  until GetTickCount64 - T >= AWait;
end;

destructor TFileLock.Destroy;
begin
  if Locked then
    CloseHandle(FHandle);
  inherited Destroy;
end;

function TFileLock.Locked: Boolean;
begin
  Result := FHandle <> INVALID_HANDLE_VALUE;
end;

procedure FlushGateFiles;
begin
  while (BufStreams <> nil) and (BufStreams.Count > 0) do
    TGateBufStream(BufStreams.Last).Flush;
end;

procedure FileGate(AUse: TFileUse; const AFileName: string);
begin
  FlushGateFiles;
  if Assigned(OnFileGate) then
    OnFileGate(AUse, AFileName);
end;

// for the name and the number only, so also a file in use can be opened
function OpenNode(const AName: string; AFlags: DWORD): THandle;
var
  Mode: DWORD;
begin
  Mode := SetErrorMode(SEM_FAILCRITICALERRORS);
  Result := CreateFileW(PWideChar(W(AName)), 0,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS or AFlags, 0);
  SetErrorMode(Mode);
end;

function RealFileName(const AFileName: string; AFollow: Boolean): string;
var
  h: THandle;
  U: UnicodeString;
  n, m: DWORD;
  Dir, Name: string;
begin
  Name := ExtractFileName(ExcludeTrailingPathDelimiter(AFileName));
  Dir := ExtractFilePath(ExcludeTrailingPathDelimiter(AFileName));
  if AFollow or (Name = '') or (Dir = '') then
  begin
    h := OpenNode(AFileName, 0);
    if h <> INVALID_HANDLE_VALUE then
    try
      n := GetFinalPathNameByHandleW(h, nil, 0, 0);
      if n > 0 then
      begin
        SetLength(U, n);
        m := GetFinalPathNameByHandleW(h, PWideChar(U), n, 0);
        if (m > 0) and (m < n) then
        begin
          SetLength(U, m);
          Result := UTF8Encode(U);
          if Copy(Result, 1, 8) = '\\?\UNC\' then
            Result := '\\' + Copy(Result, 9, MaxInt)
          else if (Copy(Result, 1, 4) = '\\?\') and (Copy(Result, 6, 1) = ':') then
            Delete(Result, 1, 4);
          Exit;
        end;
      end;
    finally
      CloseHandle(h);
    end
    else
    begin
      h := OpenNode(AFileName, FILE_FLAG_OPEN_REPARSE_POINT);
      if h <> INVALID_HANDLE_VALUE then
      begin
        CloseHandle(h);
        Exit('');
      end;
    end;
  end;
  if (Name = '') or (Dir = '') or (Dir = AFileName) then
    Exit(AFileName);
  Dir := RealFileName(Dir, True);
  if Dir = '' then
    Exit('');
  Result := IncludeTrailingPathDelimiter(Dir) + Name;
end;

{ TFileNodes }

function TFileNodes.Find(const AName: string): Integer;
var
  h: THandle;
begin
  for Result := 0 to High(FNodes) do
    if FNodes[Result].Name = AName then
      Exit;
  Result := Length(FNodes);
  SetLength(FNodes, Result + 1);
  FNodes[Result].Name := AName;
  h := OpenNode(AName, 0);
  if h <> INVALID_HANDLE_VALUE then
  begin
    FNodes[Result].Found := GetFileInformationByHandle(h, FNodes[Result].Info);
    CloseHandle(h);
  end;
end;

function TFileNodes.SameFile(const A, B: string): Boolean;
var
  i, k: Integer;
begin
  Result := WideUpperCase(W(ExcludeTrailingPathDelimiter(A))) =
    WideUpperCase(W(ExcludeTrailingPathDelimiter(B)));
  if Result then
    Exit;
  i := Find(A);
  if not FNodes[i].Found then
    Exit;
  k := Find(B);
  Result := FNodes[k].Found and
    (FNodes[i].Info.dwVolumeSerialNumber = FNodes[k].Info.dwVolumeSerialNumber) and
    (FNodes[i].Info.nFileIndexHigh = FNodes[k].Info.nFileIndexHigh) and
    (FNodes[i].Info.nFileIndexLow = FNodes[k].Info.nFileIndexLow);
end;

function TFileNodes.SameFolder(const A, B: string): Boolean;
begin
  Result := SameFile(IncludeTrailingPathDelimiter(A), IncludeTrailingPathDelimiter(B));
end;

function TFileNodes.IsFile(const AName: string): Boolean;
begin
  with FNodes[Find(AName)] do
    Result := Found and (Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0);
end;

function TFileNodes.RealName(const AName: string): string;
var
  i: Integer;
begin
  for i := 0 to High(FReals) do
    if FReals[i].Name = AName then
      Exit(FReals[i].Real);
  Result := RealFileName(AName, True);
  SetLength(FReals, Length(FReals) + 1);
  FReals[High(FReals)].Name := AName;
  FReals[High(FReals)].Real := Result;
end;

function SameFolder(const A, B: string): Boolean;
var
  Nodes: TFileNodes;
begin
  Nodes := TFileNodes.Create;
  try
    Result := Nodes.SameFolder(A, B);
  finally
    Nodes.Free;
  end;
end;

function UseOfMode(AMode: Word): TFileUse;
begin
  if (AMode and fmCreate = fmCreate) or (AMode and 3 <> fmOpenRead) then
    Result := fuWrite
  else
    Result := fuRead;
end;

constructor TGateFileStream.Create(const AFileName: string; AMode: Word);
begin
  FileGate(UseOfMode(AMode), AFileName);
  inherited Create(AFileName, AMode);
end;

constructor TGateFileStream.CreateEmpty(const AFileName: string; AMode: Word);
begin
  FileGate(fuWrite, AFileName);
  if not FileExists(AFileName) then
    AMode := fmCreate or (AMode and $F0);
  inherited Create(AFileName, AMode);
  Size := 0;
end;

{ TGateBufStream }

const
  COLLECT = 65536;
  // read ahead: at first, and while the reads follow each other twice as much
  // each time. somewhere else it begins again, a long read there would be wasted
  AHEAD_MIN = 4096;
  AHEAD_MAX = 65536;

procedure TGateBufStream.AfterConstruction;
begin
  inherited AfterConstruction;
  if BufStreams = nil then
    BufStreams := TList.Create;
end;

destructor TGateBufStream.Destroy;
begin
  // closed without Flush: something failed already
  if BufStreams <> nil then
    BufStreams.Remove(Self);
  inherited Destroy;
end;

procedure TGateBufStream.Flush;
begin
  WriteOut;
  ReadEnd;
end;

procedure TGateBufStream.ReadBegin;
begin
  if FAhead then
    Exit;
  FPos := inherited Seek(0, soCurrent);
  FReadLen := 0;
  FFileSize := -1;
  FBlock := AHEAD_MIN;
  FAhead := True;
  BufStreams.Add(Self);
end;

procedure TGateBufStream.ReadEnd;
begin
  if not FAhead then
    Exit;
  FAhead := False;
  FReadLen := 0;
  BufStreams.Remove(Self);
  inherited Seek(FPos, soBeginning);
end;

// forgets what may be old
procedure TGateBufStream.CheckRead;
begin
  if (FReadTick = GetTickCount64) and (FReadWrites = BufWrites) then
    Exit;
  FFileSize := -1;
  // it goes on there: still one read after the other
  if (FReadLen > 0) and (FPos >= FReadStart) and (FPos <= FReadStart + FReadLen) then
    FReadStart := FPos;
  FReadLen := 0;
  FReadTick := GetTickCount64;
  FReadWrites := BufWrites;
end;

procedure TGateBufStream.Fill;
begin
  // a read may lie across the end of what is there
  if (FPos < FReadStart) or (FPos > FReadStart + FReadLen) then
    FBlock := AHEAD_MIN
  else if FBlock < AHEAD_MAX then
    FBlock := FBlock * 2;
  if Length(FRead) < FBlock then
    SetLength(FRead, FBlock);
  FReadStart := FPos;
  FReadLen := 0;
  if inherited Seek(FPos, soBeginning) = FPos then
    FReadLen := inherited Read(FRead[0], FBlock);
  if FReadLen < 0 then
    FReadLen := 0;
  FReadTick := GetTickCount64;
end;

procedure TGateBufStream.WriteOut;
var
  n: Integer;
begin
  n := FUsed;
  if n = 0 then
    Exit;
  // also if it fails: not again and again
  FUsed := 0;
  BufStreams.Remove(Self);
  Inc(BufWrites);
  if inherited Write(FBuf[0], n) <> n then
    raise EWriteError.CreateFmt('Cannot write to %s.', [FileName]);
end;

function TGateBufStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  WriteOut;
  if (Count > 0) and (Count < AHEAD_MIN) then
  begin
    ReadBegin;
    CheckRead;
    if (FPos < FReadStart) or (FPos + Count > FReadStart + FReadLen) then
      Fill;
    if FReadLen - (FPos - FReadStart) >= Count then
    begin
      Move(FRead[FPos - FReadStart], Buffer, Count);
      Inc(FPos, Count);
      Exit(Count);
    end;
  end;
  // much, or behind the end, or an error
  ReadEnd;
  Result := inherited Read(Buffer, Count);
end;

function TGateBufStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  ReadEnd;
  if FUsed + Count > COLLECT then
    WriteOut;
  // the first one goes to the file: it fails at once if that is not possible
  if (Count >= COLLECT) or (FBuf = nil) then
  begin
    Inc(BufWrites);
    Result := inherited Write(Buffer, Count);
    if (Result = Count) and (FBuf = nil) then
      SetLength(FBuf, COLLECT);
    Exit;
  end;
  if FUsed = 0 then
    BufStreams.Add(Self);
  Move(Buffer, FBuf[FUsed], Count);
  Inc(FUsed, Count);
  Result := Count;
end;

function TGateBufStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  if FAhead then
  begin
    case Origin of
      soCurrent: Result := FPos + Offset;
      soEnd:
        begin
          CheckRead;
          if FFileSize < 0 then
            FFileSize := inherited Seek(0, soEnd);
          Result := FFileSize + Offset;
        end;
    else
      Result := Offset;
    end;
    if (Result >= 0) and ((Origin <> soEnd) or (FFileSize >= 0)) then
    begin
      FPos := Result;
      Exit;
    end;
  end;
  // only asks for the position
  if (Offset = 0) and (Origin = soCurrent) then
    Exit(inherited Seek(Offset, Origin) + FUsed);
  Flush;
  Result := inherited Seek(Offset, Origin);
end;

procedure TGateBufStream.SetSize(const NewSize: Int64);
begin
  Flush;
  Inc(BufWrites);
  inherited SetSize(NewSize);
end;

// windows takes / like \
function Backslashes(const AFileName: string): string;
begin
  Result := StringReplace(AFileName, '/', '\', [rfReplaceAll]);
end;

function IsDeviceName(const AFileName: string): Boolean;
var
  S: string;
begin
  S := Backslashes(AFileName);
  Result := Copy(S, 1, 4) = '\\.\';
  // a volume by its name: the volume itself is one, a file on it is none
  if ((Copy(S, 1, 4) = '\\.\') or (Copy(S, 1, 4) = '\\?\')) and SameText(Copy(S, 5, 7), 'Volume{') then
    Result := Length(S) <= Pos('\', S + '\', 5)
  else if Copy(S, 1, 4) = '\\?\' then
    Result := not ((Length(S) > 6) and (UpCase(S[5]) in ['A'..'Z']) and
      (Copy(S, 6, 2) = ':\') or SameText(Copy(S, 5, 4), 'UNC\'));
end;

function WrittenInPlace(const AFileName: string): Boolean;
var
  S: string;
begin
  S := Backslashes(AFileName);
  if Copy(S, 1, 4) = '\\?\' then
    Delete(S, 1, 4);
  Result := not IsDeviceName(AFileName) and (Pos(':', Copy(S, 3, MaxInt)) > 0);
end;

// the name as windows takes it: without . and .., dots and spaces at the end
function WindowsName(const AFileName: string): UnicodeString;
var
  U: UnicodeString;
  FilePart: PWideChar;
  n, m: DWORD;
begin
  U := W(AFileName);
  FilePart := nil;
  Result := '';
  n := GetFullPathNameW(PWideChar(U), 0, nil, FilePart);
  SetLength(Result, n);
  m := 0;
  if n > 0 then
    m := GetFullPathNameW(PWideChar(U), n, PWideChar(Result), FilePart);
  if (m = 0) or (m >= n) then
    Result := U
  else
    SetLength(Result, m);
  Result := WideUpperCase(Result);
end;

// the backup would be the file itself: deleting or replacing it loses both
function IsItsOwnBackup(const AFileName, ABackup: string): Boolean;
begin
  Result := WindowsName(AFileName) = WindowsName(ABackup);
end;

constructor TGateSave.Create(const AFileName, ABackup: string);
var
  i: Integer;
begin
  inherited Create;
  if (ABackup <> '') and Assigned(OnBackupGate) then
    OnBackupGate(AFileName, ABackup)
  else
    FileGate(fuWrite, AFileName);
  FName := AFileName;
  if IsDeviceName(FName) then
    raise EFileGate.CreateFmt('%s is a device, not a file.', [FName]);
  if WrittenInPlace(FName) then
  begin
    FStream := TFileStream.Create(FName, fmCreate);
    Exit;
  end;
  i := 0;
  repeat
    FTmp := AFileName + '.' + IntToHex(GetCurrentProcessId, 4) +
      IntToHex(i, 2) + '.thtmp';
    Inc(i);
  until not FileExists(FTmp);
  try
    FStream := TFileStream.Create(FTmp, fmCreate);
  except
    FTmp := '';
    raise;
  end;
end;

destructor TGateSave.Destroy;
begin
  FStream.Free;
  if FTmp <> '' then
    DeleteFileW(PWideChar(W(FTmp)));
  inherited Destroy;
end;

procedure TGateSave.Fail(const AMsg: string);
begin
  raise EFileGate.CreateFmt('%s (%s)', [AMsg, SysErrorMessage(GetLastError)]);
end;

procedure TGateSave.Commit(const ABackup: string);
var
  Bak: PWideChar;
  BakW: UnicodeString;
begin
  if FTmp = '' then
    Exit;
  if not FlushFileBuffers(FStream.Handle) then
    RaiseLastOSError;
  FreeAndNil(FStream);
  if FileExists(FName) then
  begin
    Bak := nil;
    if ABackup <> '' then
    begin
      if IsItsOwnBackup(FName, ABackup) then
        raise EFileGate.CreateFmt('Cannot save %s: the backup has the same name.', [FName]);
      BakW := W(ABackup);
      Bak := PWideChar(BakW);
      if FileExists(ABackup) and not DeleteFileW(Bak) then
        Fail(Format('Cannot delete backup %s.', [ABackup]));
    end;
    if not ReplaceFileW(PWideChar(W(FName)), PWideChar(W(FTmp)), Bak,
      REPLACEFILE_IGNORE_MERGE_ERRORS, nil, nil) then
    begin
      // the old file has the name of the backup already: give it back
      if (Bak <> nil) and (GetLastError = ERROR_UNABLE_TO_MOVE_REPLACEMENT_2) then
        MoveFileW(Bak, PWideChar(W(FName)));
      Fail(Format('Cannot save %s.', [FName]));
    end;
  end
  else if not MoveFileExW(PWideChar(W(FTmp)), PWideChar(W(FName)),
    MOVEFILE_WRITE_THROUGH) then
    Fail(Format('Cannot save %s.', [FName]));
  FTmp := '';
end;

function GateOpenRead(const AFileName: string; out AReadOnly: Boolean): TFileStream;
var
  h: THandle;
begin
  AReadOnly := True;
  FileGate(fuRead, AFileName);
  h := FileOpen(AFileName, fmOpenRead or fmShareDenyNone);
  if h = INVALID_HANDLE_VALUE then
    raise EFOpenError.CreateFmt(ERR_FILE_OPEN_FAILED, [AFileName,
      SysErrorMessage(GetLastError)]);
  FileClose(h);
  h := FileOpen(AFileName, fmOpenReadWrite);
  if h <> INVALID_HANDLE_VALUE then
  begin
    FileClose(h);
    AReadOnly := False;
  end;
  Result := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
end;

// a handle to ask windows about it, without a box for an empty drive
function Probe(const AFileName: string): THandle;
var
  Mode, Err: DWORD;
begin
  Mode := SetErrorMode(SEM_FAILCRITICALERRORS);
  Result := CreateFileW(PWideChar(W(AFileName)), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
  Err := GetLastError;
  SetErrorMode(Mode);
  SetLastError(Err);
end;

function GateExists(const AFileName: string): Boolean;
var
  R: TSearchRec;
  h: THandle;
begin
  FileGate(fuProbe, AFileName);
  Result := False;
  if FindFirst(AFileName, faAnyFile, R) = 0 then
  begin
    Result := R.Attr and faDirectory = 0;
    SysUtils.FindClose(R);
  end;
  if not Result then
  begin
    h := Probe(AFileName);
    Result := h <> INVALID_HANDLE_VALUE;
    if Result then
      CloseHandle(h);
  end;
end;

function GateFileExists(const AFileName: string): Boolean;
begin
  FileGate(fuProbe, AFileName);
  Result := FileExists(AFileName);
end;

function GateSize(const AFileName: string): Int64;
begin
  FileGate(fuProbe, AFileName);
  Result := OwnSize(AFileName);
end;

function OwnSize(const AFileName: string): Int64;
var
  R: TSearchRec;
  h: THandle;
begin
  Result := -1;
  if FindFirst(AFileName, faAnyFile, R) = 0 then
  begin
    Result := Int64(R.FindData.nFileSizeHigh) shl 32 or R.FindData.nFileSizeLow;
    SysUtils.FindClose(R);
  end
  else
  begin
    h := Probe(AFileName);
    if h <> INVALID_HANDLE_VALUE then
    try
      if not GetFileSizeEx(h, Result) then
        Result := -1;
    finally
      CloseHandle(h);
    end;
  end;
end;

function GateInfo(const AFileName: string; out AInfo: TByHandleFileInformation): Boolean;
var
  h: THandle;
begin
  AInfo := Default(TByHandleFileInformation);
  FileGate(fuProbe, AFileName);
  h := Probe(AFileName);
  Result := h <> INVALID_HANDLE_VALUE;
  if Result then
  begin
    Result := GetFileInformationByHandle(h, AInfo);
    CloseHandle(h);
  end;
end;

function GateReadNote(const AFileName, AStream: string; AMax: Integer;
  out S: RawByteString): Boolean;
var
  h: THandle;
  n: LongInt;
begin
  S := '';
  FileGate(fuProbe, AFileName);
  h := FileOpen(AFileName + ':' + AStream, fmOpenRead or fmShareDenyNone);
  Result := h <> INVALID_HANDLE_VALUE;
  if not Result then
    Exit;
  SetLength(S, AMax);
  n := FileRead(h, S[1], AMax);
  FileClose(h);
  Result := n >= 0;
  if n < 0 then
    n := 0;
  SetLength(S, n);
end;

function GateDelete(const AFileName: string): Boolean;
begin
  FileGate(fuDelete, AFileName);
  Result := DeleteFileW(PWideChar(W(AFileName)));
end;

// a stream of a file cannot be renamed
function CopyStream(const AFrom, ATo: string): Boolean;
var
  Src, Dst: TFileStream;
begin
  try
    Src := TFileStream.Create(AFrom, fmOpenRead or fmShareDenyWrite);
    try
      // an empty one is not worth a backup
      if Src.Size = 0 then
        Exit(True);
      Dst := TFileStream.Create(ATo, fmCreate);
      try
        Dst.CopyFrom(Src, Src.Size);
        Result := True;
      finally
        Dst.Free;
      end;
    finally
      Src.Free;
    end;
  except
    Result := False;
  end;
end;

function GateStreams(const AFileName: string): TDataStreams;
const
  DATA = ':$DATA';
var
  h: THandle;
  D: TStreamData;
  S: string;
begin
  Result := nil;
  FileGate(fuProbe, AFileName);
  h := FindFirstStreamW(PWideChar(W(AFileName)), STREAM_INFO_STANDARD, D, 0);
  if h = INVALID_HANDLE_VALUE then
    Exit;
  try
    repeat
      // ":name:$DATA", the contents of the file itself have no name
      S := UTF8Encode(UnicodeString(PWideChar(@D.Name)));
      if (Length(S) <= Length(DATA) + 1) or
        not SameText(Copy(S, Length(S) - Length(DATA) + 1, MaxInt), DATA) then
        Continue;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Name := Copy(S, 2, Length(S) - Length(DATA) - 1);
      Result[High(Result)].Size := D.Size;
    until not FindNextStreamW(h, D);
  finally
    Windows.FindClose(h);
  end;
end;

function GateRename(const AOld, ANew: string): Boolean;
begin
  FileGate(fuWrite, AOld);
  FileGate(fuWrite, ANew);
  Result := MoveFileW(PWideChar(W(AOld)), PWideChar(W(ANew)));
end;

// closes it and keeps the reason of a failure
function Done(h: THandle; Ok: Boolean): Boolean;
var
  Err: DWORD;
begin
  Err := GetLastError;
  CloseHandle(h);
  SetLastError(Err);
  Result := Ok;
end;

function GateResize(const AFileName: string; ASize: Int64): Boolean;
var
  h: THandle;
begin
  FileGate(fuWrite, AFileName);
  h := CreateFileW(PWideChar(W(AFileName)), GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
  Result := (h <> INVALID_HANDLE_VALUE) and
    Done(h, SetFilePointerEx(h, ASize, nil, FILE_BEGIN) and SetEndOfFile(h));
end;

function GateSetTimes(const AFileName: string;
  ACreated, AAccessed, AWritten: PFileTime): Boolean;
var
  h: THandle;
begin
  FileGate(fuWrite, AFileName);
  h := CreateFileW(PWideChar(W(AFileName)), FILE_WRITE_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
  Result := (h <> INVALID_HANDLE_VALUE) and
    Done(h, SetFileTime(h, ACreated, AAccessed, AWritten));
end;

function GateSetAttributes(const AFileName: string; AAttributes: DWORD): Boolean;
begin
  FileGate(fuWrite, AFileName);
  Result := SetFileAttributesW(PWideChar(W(AFileName)), AAttributes);
end;

function GateMoveToBackup(const AFileName, ABackup: string): Boolean;
begin
  FileGate(fuWrite, AFileName);
  if IsItsOwnBackup(AFileName, ABackup) then
  begin
    SetLastError(ERROR_ALREADY_EXISTS);
    Exit(False);
  end;
  if not WrittenInPlace(AFileName) then
    Result := MoveFileW(PWideChar(W(AFileName)), PWideChar(W(ABackup)))
  else
    Result := CopyStream(AFileName, ABackup) and
      DeleteFileW(PWideChar(W(AFileName)));
end;

function OwnDelete(const AFileName: string): Boolean;
begin
  Result := DeleteFileW(PWideChar(W(AFileName)));
end;

function OwnRename(const AOld, ANew: string): Boolean;
begin
  Result := MoveFileW(PWideChar(W(AOld)), PWideChar(W(ANew)));
end;

function GateList(const AMask: string): TStringList;
begin
  FileGate(fuRead, ExtractFilePath(ExpandFileName(AMask)));
  Result := OwnList(AMask);
end;

function OwnList(const AMask: string): TStringList;
var
  R: TSearchRec;
begin
  Result := TStringList.Create;
  if FindFirst(AMask, faAnyFile, R) = 0 then
  try
    repeat
      if R.Attr and faDirectory = 0 then
        Result.Add(R.Name);
    until FindNext(R) <> 0;
  finally
    SysUtils.FindClose(R);
  end;
  Result.Sort;
end;

function GateFolder(const AFolder: string): Boolean;
begin
  FileGate(fuWrite, IncludeTrailingPathDelimiter(AFolder));
  Result := ForceDirectories(ExpandFileName(AFolder));
end;

function OwnFolder(const AFolder: string): Boolean;
begin
  Result := ForceDirectories(AFolder);
end;

function OwnCopy(const AFrom, ATo: string): Boolean;
begin
  Result := CopyFileW(PWideChar(W(AFrom)), PWideChar(W(ATo)), False);
end;

function OwnReserve(const AFileName: string): Boolean;
var
  h: THandle;
begin
  h := CreateFileW(PWideChar(W(AFileName)), GENERIC_WRITE, 0, nil,
    CREATE_NEW, FILE_ATTRIBUTE_TEMPORARY, 0);
  Result := h <> INVALID_HANDLE_VALUE;
  if Result then
    CloseHandle(h)
  else if GetLastError <> ERROR_FILE_EXISTS then
    RaiseLastOSError;
end;

procedure WriteFileAtomic(const AFileName: string; const AData: RawByteString;
  const ATmpName: string);
var
  Tmp: string;
  F: TFileStream;
  Err: DWORD;
begin
  Tmp := ATmpName;
  if Tmp = '' then
    Tmp := AFileName + '.tmp';
  F := TFileStream.Create(Tmp, fmCreate);
  try
    try
      if AData <> '' then
        F.WriteBuffer(AData[1], Length(AData));
      FlushFileBuffers(F.Handle);
    finally
      F.Free;
    end;
  except
    // disk full or similar: no half written temp file stays behind
    OwnDelete(Tmp);
    raise;
  end;
  if not MoveFileExW(PWideChar(W(Tmp)), PWideChar(W(AFileName)),
    MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
  begin
    Err := GetLastError; // the deletion would overwrite it
    OwnDelete(Tmp);
    RaiseLastOSError(Err);
  end;
end;

finalization
  FreeAndNil(BufStreams);

end.
