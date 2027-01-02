(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ large data on the real clipboard. only if TH_BIGCLIP is set, to the megabytes
  of the data: they need up to seven times as much memory. each test writes its
  time and the memory that all programs together have got meanwhile }
unit tcClipBig;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, Windows, ActiveX, fpcunit, testregistry,
  THHexEditor, THHexEditorEx, THClipGate;

type
  TTestClipBig = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    procedure EndWithCopy(const AWhat: string; AFill: Char; AHex: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EndWithText;
    procedure EndWithZeros;
    procedure EndWithHexText;
    procedure PasteHexText;
    procedure ConvertHexText;
  end;

implementation

type
  TPerformanceInfo = record
    cb: DWORD;
    CommitTotal, CommitLimit, CommitPeak, PhysicalTotal, PhysicalAvailable, SystemCache,
      KernelTotal, KernelPaged, KernelNonpaged, PageSize: SIZE_T;
    HandleCount, ProcessCount, ThreadCount: DWORD;
  end;

  // the most memory in use since it was created
  TWatch = class(TThread)
  private
    FBefore, FMost: Int64;
    FStart: QWord;
  protected
    procedure Execute; override;
  public
    constructor Create;
    procedure Say(const AWhat: string);
  end;

function K32GetPerformanceInfo(out Info: TPerformanceInfo; cb: DWORD): LongBool; stdcall; external 'kernel32';

function BigSize: Int64;
begin
  Result := StrToInt64Def(SysUtils.GetEnvironmentVariable('TH_BIGCLIP'), 0) * 1024 * 1024;
end;

function InUse: Int64;
var
  Info: TPerformanceInfo;
begin
  Info := Default(TPerformanceInfo);
  Info.cb := SizeOf(Info);
  K32GetPerformanceInfo(Info, SizeOf(Info));
  Result := Int64(Info.CommitTotal) * Info.PageSize;
end;

// with the size of their data
function FormatsThere: string;
var
  f: UINT;
  h: HGLOBAL;
  Name: array[0..99] of Char;
begin
  Result := '';
  if not OpenClipboard(0) then
    Exit('not open, ' + IntToStr(GetLastError));
  f := EnumClipboardFormats(0);
  while f <> 0 do
  begin
    Name[0] := #0;
    if GetClipboardFormatNameA(f, Name, 100) = 0 then
      StrPCopy(Name, IntToStr(f));
    Result := Result + Name;
    // what windows makes of another format would only be made by asking for it
    if f > 15 then
    begin
      h := GetClipboardData(f);
      Result := Result + '=' + IntToStr(Int64(GlobalSize(h)) div (1024 * 1024));
    end;
    Result := Result + ' ';
    f := EnumClipboardFormats(f);
  end;
  CloseClipboard;
end;

{ TWatch }

constructor TWatch.Create;
begin
  FBefore := InUse;
  FMost := FBefore;
  FStart := GetTickCount64;
  inherited Create(False);
end;

procedure TWatch.Execute;
var
  n: Int64;
begin
  while not Terminated do
  begin
    n := InUse;
    if n > FMost then
      FMost := n;
    Sleep(5);
  end;
end;

procedure TWatch.Say(const AWhat: string);
var
  T: QWord;
begin
  T := GetTickCount64 - FStart;
  Terminate;
  WaitFor;
  WriteLn(Format('%s: %d ms, at most %d MB more, %d MB more at the end', [AWhat, T,
    (FMost - FBefore) div (1024 * 1024), (InUse - FBefore) div (1024 * 1024)]));
  Flush(Output);
end;

{ TTestClipBig }

procedure TTestClipBig.SetUp;
begin
  ClipFormatNoDialog := True;
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
end;

procedure TTestClipBig.TearDown;
begin
  ClipRelease(False);
  FEditor := nil;
  FreeAndNil(FForm);
  if OpenClipboard(0) then
  begin
    EmptyClipboard;
    CloseClipboard;
  end;
end;

// the last window is closed, its copy stays on the clipboard
procedure TTestClipBig.EndWithCopy(const AWhat: string; AFill: Char; AHex: Boolean);
var
  M: TMemoryStream;
  W: TWatch;
begin
  M := TMemoryStream.Create;
  try
    M.Size := BigSize;
    FillChar(M.Memory^, M.Size, AFill);
    FEditor.LoadFromStream(M);
  finally
    M.Free;
  end;
  FEditor.ClipboardAsHexText := AHex;
  FEditor.FlushClipboardAtShutDown := True;
  FEditor.SelectAll;
  W := TWatch.Create;
  try
    AssertTrue('copied', FEditor.CBCopy);
    // who watches the clipboard may read it at once
    Application.ProcessMessages;
    Sleep(500);
    Application.ProcessMessages;
    W.Say(AWhat + ', copied');
  finally
    W.Free;
  end;
  W := TWatch.Create;
  try
    FEditor := nil;
    FreeAndNil(FForm);
    W.Say(AWhat + ', ended');
  finally
    W.Free;
  end;
  WriteLn('formats: ' + FormatsThere);
  AssertTrue('own format there', IsClipboardFormatAvailable(RegisterClipboardFormat('TMPHexeditorEx Clipboard Format')));
end;

procedure TTestClipBig.EndWithText;
begin
  EndWithCopy('text', 'a', False);
end;

procedure TTestClipBig.EndWithZeros;
begin
  EndWithCopy('zeros', #0, False);
end;

procedure TTestClipBig.EndWithHexText;
begin
  EndWithCopy('hex text', 'a', True);
end;

function AsHexText(Names: TStrings; var Index: Integer; var HexText: Boolean): Boolean;
var
  i: Integer;
begin
  // the raw text
  for i := 0 to Names.Count - 1 do
    if Names[i] = 'Text' then
      Index := i;
  HexText := True;
  Result := True;
end;

{ hex digits for the data: twice as many bytes }
procedure TTestClipBig.PasteHexText;
const
  LINE = '0123456789ABCDEF';
var
  h: HGLOBAL;
  p: PChar;
  i: Int64;
  W: TWatch;
  M: TMemoryStream;
  B: array[0..7] of Byte;
  Info: TPerformanceInfo;
begin
  if 2 * BigSize >= Int64(1) shl 32 then
    Ignore('the clipboard of windows takes less than 4 GB');
  Info := Default(TPerformanceInfo);
  Info.cb := SizeOf(Info);
  K32GetPerformanceInfo(Info, SizeOf(Info));
  WriteLn(Format('free: %d MB, up to the limit: %d MB', [Int64(Info.PhysicalAvailable) * Info.PageSize div (1024 * 1024),
    Int64(Info.CommitLimit - Info.CommitTotal) * Info.PageSize div (1024 * 1024)]));
  h := GlobalAlloc(GMEM_MOVEABLE, 2 * BigSize + 1);
  AssertTrue('memory', h <> 0);
  p := GlobalLock(h);
  for i := 0 to 2 * BigSize div Length(LINE) - 1 do
    Move(LINE[1], p[i * Length(LINE)], Length(LINE));
  p[2 * BigSize] := #0;
  GlobalUnlock(h);
  AssertTrue(OpenClipboard(0));
  EmptyClipboard;
  AssertTrue('on the clipboard', SetClipboardData(CF_TEXT, h) <> 0);
  CloseClipboard;
  ClipFormatNoDialog := False;
  SelectClipFormatDialog := AsHexText;
  // over a byte: the window of an editor without data would still be made
  M := TMemoryStream.Create;
  try
    M.WriteByte(1);
    M.Position := 0;
    FEditor.LoadFromStream(M);
  finally
    M.Free;
  end;
  FEditor.SelectAll;
  FEditor.ClipboardAsHexText := True;
  W := TWatch.Create;
  try
    AssertTrue('pasted', FEditor.CBPaste);
    W.Say('hex text pasted');
  finally
    W.Free;
    SelectClipFormatDialog := nil;
  end;
  AssertEquals('size', BigSize, FEditor.DataSize);
  FEditor.ReadBuffer(B, BigSize - 8, 8);
  AssertTrue('last bytes', (B[0] = $01) and (B[1] = $23) and (B[7] = $EF));
  FEditor.ReadBuffer(B, BigSize div 16 * 8, 8);
  AssertTrue('bytes in the middle', (B[0] = $01) and (B[1] = $23) and (B[7] = $EF));
end;

{ the same without the clipboard, in place }
procedure TTestClipBig.ConvertHexText;
var
  S: string;
  n, i: Int64;
  T: QWord;
begin
  SetLength(S, 2 * BigSize);
  FillChar(S[1], Length(S), '0');
  S[Length(S) - 1] := '7';
  S[Length(S)] := 'F';
  S[BigSize + 1] := 'A';
  n := 0;
  T := GetTickCount64;
  AssertFalse('whole bytes', HasHalfByte(S));
  ConvertHexToBin(PChar(S), PChar(S), Length(S), False, n);
  WriteLn(Format('%d MB converted in %d ms', [Length(S) div (1024 * 1024), GetTickCount64 - T]));
  AssertEquals('count', BigSize, n);
  AssertEquals('last byte', $7F, Ord(S[n]));
  i := BigSize div 2;
  AssertEquals('in the middle', $A0, Ord(S[i + 1]));
end;

initialization
  if BigSize > 0 then
    RegisterTest(TTestClipBig);

end.
