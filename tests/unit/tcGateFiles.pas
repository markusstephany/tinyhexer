(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ what THFileGate does with files: names, sizes, times, attributes, streams }
unit tcGateFiles;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, fpcunit, testregistry, THFileGate;

type
  TTestGateFiles = class(TTestCase)
  private
    FName: string;
    FGate: procedure(AUse: TFileUse; const AFileName: string);
    procedure Put(const Name, Data: string);
    function Get(const Name: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ScriptFileIsCollected;
    procedure ReadAheadSeesWrites;
    procedure ReadAheadLeavesHandle;
    procedure ReadAheadLikeMemory;
    procedure SaveOnVolume;
    procedure Rename;
    procedure Resize;
    procedure Times;
    procedure Attributes;
    procedure Streams;
    procedure ListAndFolder;
    procedure SaveStream;
    procedure DeniedChangesNothing;
  end;

implementation

function GetVolumeNameForVolumeMountPointW(MountPoint, VolumeName: PWideChar; Len: DWORD): BOOL; stdcall;
  external 'kernel32.dll';

procedure Deny(AUse: TFileUse; const AFileName: string);
begin
  raise EFileGate.Create(AFileName);
end;

procedure TTestGateFiles.Put(const Name, Data: string);
begin
  with TFileStream.Create(Name, fmCreate) do
  try
    WriteBuffer(PChar(Data)^, Length(Data));
  finally
    Free;
  end;
end;

function TTestGateFiles.Get(const Name: string): string;
begin
  with TFileStream.Create(Name, fmOpenRead) do
  try
    SetLength(Result, Size);
    ReadBuffer(PChar(Result)^, Size);
  finally
    Free;
  end;
end;

// small writes are collected, but nobody sees less than was written
procedure TTestGateFiles.ScriptFileIsCollected;
var
  F: TGateBufStream;
  i: Integer;
  c: Char;

  // the directory of windows may still have the old size
  function OnDisk: Int64;
  begin
    with TFileStream.Create(FName, fmOpenRead or fmShareDenyNone) do
    try
      Result := Size;
    finally
      Free;
    end;
  end;

begin
  F := TGateBufStream.Create(FName, fmCreate or fmShareDenyNone);
  try
    for i := 0 to 9 do
    begin
      c := Chr(Ord('0') + i);
      AssertEquals(1, F.Write(c, 1));
    end;
    AssertEquals('position', 10, F.Position);
    AssertEquals('collected', 1, OnDisk);
    FileGate(fuProbe, FName);
    AssertEquals('asked by name', 10, OnDisk);
    F.Position := 3;
    c := 'x';
    F.Write(c, 1);
    F.Read(c, 1);
    AssertEquals('read behind it', '4', c);
    F.Write(c, 1);
    AssertEquals('size', 10, F.Size);
    F.Position := 10;
    F.Write('ab'[1], 2);
    F.Size := 11;
    for i := 1 to 70000 do
      F.Write(c, 1);
    F.Flush;
  finally
    F.Free;
  end;
  AssertEquals(70011, Length(Get(FName)));
  AssertEquals('012x446789a44', Copy(Get(FName), 1, 13));
  F := TGateBufStream.Create(FName, fmOpenRead);
  try
    AssertTrue('fails at once', F.Write(c, 1) <> 1);
  finally
    F.Free;
  end;
end;

procedure TTestGateFiles.ReadAheadSeesWrites;
var
  F, G: TGateBufStream;
  Other: TFileStream;
  c: Char;

  function At(P: Int64): Char;
  begin
    F.Position := P;
    Result := '-';
    F.Read(Result, 1);
  end;

begin
  Put(FName, 'abcdefgh');
  F := TGateBufStream.Create(FName, fmOpenRead or fmShareDenyNone);
  G := nil;
  Other := nil;
  try
    AssertEquals('a', At(0));
    // another file of the script
    G := TGateBufStream.Create(FName, fmOpenReadWrite or fmShareDenyNone);
    AssertEquals('b', At(1));
    c := 'X';
    G.Position := 2;
    G.Write(c, 1);
    AssertEquals('at once', 'X', At(2));
    AssertEquals('d', At(3));
    G.Write(c, 1);
    G.Flush;
    AssertEquals('collected before', 'X', At(3));
    G.Size := 9;
    AssertEquals('grown', 9, F.Size);
    // another program
    Other := TFileStream.Create(FName, fmOpenReadWrite or fmShareDenyNone);
    AssertEquals('e', At(4));
    Other.Position := 5;
    Other.Write(c, 1);
    Other.Size := 20;
    Sleep(40);
    AssertEquals('a moment later', 'X', At(5));
    AssertEquals(20, F.Size);
  finally
    Other.Free;
    G.Free;
    F.Free;
  end;
end;

// a dll may get the handle
procedure TTestGateFiles.ReadAheadLeavesHandle;
var
  F: TGateBufStream;
  c: Char;
begin
  Put(FName, 'abcdefgh');
  F := TGateBufStream.Create(FName, fmOpenRead);
  try
    F.Read(c, 1);
    F.Read(c, 1);
    F.Flush;
    AssertEquals(2, FileSeek(F.Handle, Int64(0), fsFromCurrent));
    F.Read(c, 1);
    AssertEquals('c', c);
    FlushGateFiles;
    AssertEquals(3, FileSeek(F.Handle, Int64(0), fsFromCurrent));
    FileSeek(F.Handle, Int64(6), fsFromBeginning);
    F.Read(c, 1);
    AssertEquals('moved from outside', 'g', c);
    // the end
    AssertEquals(1, F.Read(c, 1));
    AssertEquals(0, F.Read(c, 1));
    AssertEquals(8, F.Position);
  finally
    F.Free;
  end;
end;

// anything in any order gives the same as with a stream in memory
procedure TTestGateFiles.ReadAheadLikeMemory;
const
  SIZES: array[0..7] of Integer = (1, 2, 3, 8, 100, 4095, 4096, 9000);
var
  F: TGateBufStream;
  M: TMemoryStream;
  A, B: array[0..8999] of Byte;
  i, n, x: Integer;
  P: Int64;
begin
  RandSeed := 4711;
  M := TMemoryStream.Create;
  F := TGateBufStream.Create(FName, fmCreate);
  try
    for i := 1 to 20000 do
    begin
      n := SIZES[Random(Length(SIZES))];
      case Random(20) of
        0..10:
          begin
            FillChar(A, SizeOf(A), 0);
            FillChar(B, SizeOf(B), 0);
            x := M.Read(A, n);
            AssertEquals(x, F.Read(B, n));
            AssertTrue('data', CompareByte(A, B, n) = 0);
          end;
        11..13:
          begin
            for x := 0 to n - 1 do
              A[x] := Random(256);
            M.Write(A, n);
            AssertEquals(n, F.Write(A, n));
          end;
        14:
          begin
            P := Random(M.Size + 1);
            M.Position := P;
            F.Position := P;
          end;
        15:
          begin
            P := -Random(M.Size + 1);
            AssertEquals(M.Seek(P, soEnd), F.Seek(P, soEnd));
          end;
        16:
          if M.Position > 10 then
            AssertEquals(M.Seek(Int64(-7), soCurrent), F.Seek(Int64(-7), soCurrent));
        17:
          AssertEquals('size', M.Size, F.Size);
        18:
          if Random(20) = 0 then
          begin
            P := M.Size div 2;
            M.Size := P;
            F.Size := P;
            M.Position := P;
            F.Position := P;
          end;
        19:
          FlushGateFiles;
      end;
      AssertEquals('position', M.Position, F.Position);
    end;
  finally
    F.Free;
    M.Free;
  end;
end;

procedure TTestGateFiles.SetUp;
begin
  FGate := OnFileGate;
  OnFileGate := nil;
  FName := GetTempDir + 'th_gate_file.bin';
  Put(FName, 'old');
end;

procedure TTestGateFiles.TearDown;
begin
  OnFileGate := FGate;
  FileSetAttr(FName, 0);
  DeleteFile(FName);
  DeleteFile(FName + '2');
end;

procedure TTestGateFiles.Rename;
begin
  AssertTrue(GateRename(FName, FName + '2'));
  AssertFalse(FileExists(FName));
  AssertEquals('old', Get(FName + '2'));
  AssertFalse('missing', GateRename(FName, FName + '3'));
  // never over another one
  Put(FName, 'new');
  AssertFalse('taken', GateRename(FName, FName + '2'));
  AssertEquals('old', Get(FName + '2'));
end;

procedure TTestGateFiles.Resize;
begin
  AssertTrue(GateResize(FName, 5));
  AssertEquals('old'#0#0, Get(FName));
  AssertTrue(GateResize(FName, 2));
  AssertEquals('ol', Get(FName));
  AssertFalse('missing', GateResize(FName + '3', 2));
  AssertEquals(ERROR_FILE_NOT_FOUND, Integer(GetLastError));
end;

procedure TTestGateFiles.Times;
var
  A, B: TByHandleFileInformation;
  T: TFileTime;
begin
  AssertTrue(GateInfo(FName, A));
  T := A.ftLastWriteTime;
  T.dwHighDateTime := T.dwHighDateTime - 1000;
  AssertTrue(GateSetTimes(FName, nil, nil, @T));
  AssertTrue(GateInfo(FName, B));
  AssertEquals('written', 0, CompareFileTime(@T, @B.ftLastWriteTime));
  AssertEquals('created stays', 0, CompareFileTime(@A.ftCreationTime, @B.ftCreationTime));
end;

procedure TTestGateFiles.ListAndFolder;
var
  D: string;
  L: TStringList;
begin
  D := FName + '.dir' + PathDelim + 'Größe' + PathDelim;
  AssertTrue(GateFolder(D));
  AssertTrue('is there', GateFolder(D));
  try
    AssertTrue('a folder is no file', GateFolder(D + 'c.bin'));
    Put(D + 'b.bin', 'x');
    Put(D + 'ä.bin', 'x');
    Put(D + 'a.txt', 'x');
    L := GateList(D + '*.bin');
    try
      AssertEquals('ä.bin,b.bin', L.CommaText);
    finally
      L.Free;
    end;
    L := GateList(D + 'none' + PathDelim + '*');
    try
      AssertEquals('missing folder', 0, L.Count);
    finally
      L.Free;
    end;
  finally
    SysUtils.DeleteFile(D + 'b.bin');
    SysUtils.DeleteFile(D + 'ä.bin');
    SysUtils.DeleteFile(D + 'a.txt');
    RemoveDir(D + 'c.bin');
    RemoveDir(D);
    RemoveDir(FName + '.dir');
  end;
end;

procedure TTestGateFiles.Attributes;
var
  I: TByHandleFileInformation;
begin
  AssertTrue(GateSetAttributes(FName, FILE_ATTRIBUTE_HIDDEN));
  AssertTrue(GateInfo(FName, I));
  AssertEquals(FILE_ATTRIBUTE_HIDDEN, Integer(I.dwFileAttributes));
  AssertFalse('missing', GateSetAttributes(FName + '3', FILE_ATTRIBUTE_HIDDEN));
end;

procedure TTestGateFiles.Streams;
var
  L: TDataStreams;
  Long: string;
begin
  AssertEquals('none', 0, Length(GateStreams(FName)));
  Put(FName + ':one', '12345');
  // the longest name of ntfs
  Long := 'ä' + StringOfChar('x', 254);
  // longer than MAX_PATH in all
  Put('\\?\' + FName + ':' + Long, '');
  L := GateStreams(FName);
  AssertEquals(2, Length(L));
  if L[0].Name <> 'one' then
  begin
    AssertEquals(Long, L[0].Name);
    L[0] := L[1];
  end
  else
    AssertEquals(Long, L[1].Name);
  AssertEquals('one', L[0].Name);
  AssertEquals(5, L[0].Size);
  AssertTrue(GateDelete(FName + ':one'));
  AssertEquals(1, Length(GateStreams(FName)));
  AssertEquals('the file stays', 'old', Get(FName));
  AssertEquals('missing', 0, Length(GateStreams(FName + '3')));
end;

// the same folder by the name of its volume
procedure TTestGateFiles.SaveOnVolume;
const
  PREFIXES: array[0..1] of string = ('\\?\', '\\.\');
var
  Vol: array[0..99] of WideChar;
  S, N: string;
  i: Integer;
begin
  AssertTrue('volume', GetVolumeNameForVolumeMountPointW(PWideChar(UTF8Decode(
    ExtractFileDrive(FName) + '\')), Vol, Length(Vol)));
  S := UTF8Encode(UnicodeString(PWideChar(@Vol)));
  for i := 0 to 1 do
  begin
    N := PREFIXES[i] + Copy(S, 5, MaxInt) + Copy(FName, Length(ExtractFileDrive(FName)) + 2, MaxInt);
    with TGateSave.Create(N) do
    try
      Stream.Write('ab'[1 + i], 1);
      Commit('');
    finally
      Free;
    end;
    AssertEquals(N, 'ab'[1 + i], Get(FName));
  end;
end;

// a stream of a file cannot be replaced, it is written in place
procedure TTestGateFiles.SaveStream;
var
  Save: TGateSave;
begin
  AssertTrue('stream', WrittenInPlace('c:\x.bin:s'));
  AssertTrue('long name', WrittenInPlace('\\?\c:\x.bin:s'));
  AssertFalse('long name', WrittenInPlace('\\?\c:\x.bin') or WrittenInPlace('\\?\UNC\server\x\y'));
  AssertTrue('device', IsDeviceName('\\.\c:') and IsDeviceName('//./c:') and
    IsDeviceName('\\?\c:') and IsDeviceName('\\?\GLOBALROOT\Device\x'));
  AssertFalse('no device', IsDeviceName('\\?\c:\x.bin') or IsDeviceName('c:\x.bin') or
    IsDeviceName('\\?\UNC\server\x\y') or IsDeviceName('\\server\x\y') or IsDeviceName('x.bin'));
  AssertTrue('volume', IsDeviceName('\\?\Volume{1-2}') and IsDeviceName('\\.\volume{1-2}\') and
    IsDeviceName('//./Volume{1-2}/'));
  AssertFalse('file on a volume', IsDeviceName('\\?\Volume{1-2}\x.bin') or
    IsDeviceName('\\.\volume{1-2}\a\x.bin') or WrittenInPlace('\\?\Volume{1-2}\x.bin'));
  AssertTrue('stream on a volume', WrittenInPlace('\\?\Volume{1-2}\x.bin:s'));
  AssertFalse('file', WrittenInPlace('c:\x.bin') or WrittenInPlace('\\server\x\y') or
    WrittenInPlace('x.bin'));
  try
    TGateSave.Create('\\.\NUL').Free;
    Fail('device');
  except
    on EFileGate do ;
  end;
  Put(FName, 'file');
  Put(FName + ':s', 'old and long');
  Save := TGateSave.Create(FName + ':s');
  try
    Save.Stream.WriteBuffer('new', 3);
    Save.Commit('');
  finally
    Save.Free;
  end;
  AssertEquals('new', Get(FName + ':s'));
  AssertEquals('file', Get(FName));
  AssertEquals('no other stream', 1, Length(GateStreams(FName)));
  // replaced, not written in place: without Commit it stays
  TGateSave.Create('\\?\' + FName).Free;
  AssertEquals('file', Get(FName));
  Save := TGateSave.Create('\\?\' + FName);
  try
    Save.Stream.WriteBuffer('next', 4);
    Save.Commit('');
  finally
    Save.Free;
  end;
  AssertEquals('next', Get(FName));
end;

procedure TTestGateFiles.DeniedChangesNothing;
var
  i: Integer;
  Denied: Boolean;
begin
  OnFileGate := Deny;
  for i := 1 to 5 do
  begin
    Denied := False;
    try
      case i of
        1: GateRename(FName, FName + '2');
        2: GateResize(FName, 1);
        3: GateSetTimes(FName, nil, nil, nil);
        4: GateSetAttributes(FName, FILE_ATTRIBUTE_HIDDEN);
        5: GateStreams(FName);
      end;
    except
      on EFileGate do
        Denied := True;
    end;
    AssertTrue(IntToStr(i), Denied);
  end;
  AssertEquals('old', Get(FName));
  AssertEquals(0, FileGetAttr(FName) and faHidden);
end;

initialization
  RegisterTests([TTestGateFiles]);

end.
