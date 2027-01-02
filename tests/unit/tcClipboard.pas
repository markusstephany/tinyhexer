(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the clipboard formats of the hex editor: the own format in its two
  versions and RegEdit_HexData, read and written, and records with sizes that do
  not fit their memory; the wait for a clipboard that is open elsewhere.
  Uses the real clipboard; other programs (history, remote sessions) may hold it
  for a moment, so OpenClipboard is retried. The test records are kept out of the clipboard history, the user's text is put back at the end }
unit tcClipboard;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, Windows, ActiveX, ShlObj, fpcunit, testregistry,
  THHexEditorEx, THCharsets, THClipGate;

type
  TTestClipboard = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    FNoDialog: Boolean;
    function Content: string;
    procedure Load(const S: string);
    procedure PasteOver(Start, Count: Integer; const Expected: string;
      const Msg: string);
    procedure Refused(Format: UINT; const Rec: TBytes; const Msg: string);
    function Copied(const AData: RawByteString; ACharset: TTHCharset; AFormat: TClipFormat;
      AHex: Boolean = False): RawByteString;
    function CopiedText(const AData: RawByteString; ACharset: TTHCharset; AHex: Boolean = False): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure CopyWritesOwnFormat;
    procedure CopyWritesRegEditAndText;
    procedure CutAndPasteBinary;
    procedure PasteVersion1;
    procedure PasteVersion2;
    procedure PasteRegEdit;
    procedure DamagedOwnFormat;
    procedure DamagedRegEdit;
    procedure HexClipboardFunctions;
    procedure FileFormats;
    procedure WaitsWhileBusy;
    procedure BusyIsAnError;
    procedure NoQuestionForNothing;
    procedure CanPasteWhileBusy;
    procedure PasteNewDataWhileBusy;
    procedure RawTextStays;
    procedure TextAsShown;
    procedure TextAsHexDigits;
    procedure TextInParts;
    procedure TextFormatOrder;
    procedure LargeTextAtEnd;
  end;

implementation

const
  DATA = '0123456789ABCDEF';
  CLIP_SIG = $4854504D;
  CLIP_V1 = $00010001;
  CLIP_V2 = $00020001;

var
  CfOwn, CfRegEdit: UINT;
  // formats that keep the test records out of the clipboard history (Win+V)
  CfExcludeMonitor, CfInHistory: UINT;
  // the user's text before the tests, put back in finalization
  SavedText: UnicodeString;
  HadText: Boolean;

function OpenClipboardRetry: Boolean;
var
  i: Integer;
begin
  for i := 1 to 40 do
  begin
    if OpenClipboard(0) then
      Exit(True);
    Sleep(25);
  end;
  Result := False;
end;

procedure EmptyTheClipboard;
begin
  if OpenClipboardRetry then
  begin
    EmptyClipboard;
    CloseClipboard;
  end;
end;

// a zeroed DWORD under a format (clipboard must be open)
procedure SetZeroDWord(Format: UINT);
var
  h: HGLOBAL;
begin
  if Format = 0 then
    Exit;
  h := GlobalAlloc(GMEM_MOVEABLE or GMEM_ZEROINIT, SizeOf(DWORD));
  if (h <> 0) and (SetClipboardData(Format, h) = 0) then
    GlobalFree(h);
end;

// keep what is on the open clipboard out of the history and the cloud sync
procedure HideFromHistory;
begin
  SetZeroDWord(CfExcludeMonitor);
  SetZeroDWord(CfInHistory);
end;

// the user's text, if there is one
procedure SaveUserText;
var
  h: HGLOBAL;
  p: PWideChar;
begin
  HadText := False;
  SavedText := '';
  if not OpenClipboardRetry then
    Exit;
  try
    h := GetClipboardData(CF_UNICODETEXT);
    if h = 0 then
      Exit;
    p := GlobalLock(h);
    if p = nil then
      Exit;
    SavedText := p;
    GlobalUnlock(h);
    HadText := True;
  finally
    CloseClipboard;
  end;
end;

procedure RestoreUserText;
var
  h: HGLOBAL;
  Size: PtrUInt;
begin
  if not HadText then
    Exit;
  Size := (Length(SavedText) + 1) * SizeOf(WideChar);
  h := GlobalAlloc(GMEM_MOVEABLE or GMEM_ZEROINIT, Size);
  if h = 0 then
    Exit;
  if SavedText <> '' then
  begin
    Move(SavedText[1], GlobalLock(h)^, Length(SavedText) * SizeOf(WideChar));
    GlobalUnlock(h);
  end;
  if OpenClipboardRetry then
  try
    EmptyClipboard;
    if SetClipboardData(CF_UNICODETEXT, h) <> 0 then
      h := 0;
  finally
    CloseClipboard;
  end;
  if h <> 0 then
    GlobalFree(h);
end;

// one format with exactly these bytes (the memory may be rounded up, zeroed)
function PutClipboard(Format: UINT; const Rec: TBytes): Boolean;
var
  h: HGLOBAL;
begin
  Result := False;
  h := GlobalAlloc(GMEM_MOVEABLE or GMEM_ZEROINIT, Length(Rec));
  if h = 0 then
    Exit;
  Move(Rec[0], GlobalLock(h)^, Length(Rec));
  GlobalUnlock(h);
  if OpenClipboardRetry then
  try
    EmptyClipboard;
    Result := SetClipboardData(Format, h) <> 0;
    if Result then
      HideFromHistory;
  finally
    CloseClipboard;
  end;
  if not Result then
    GlobalFree(h);
end;

// the memory of a format as it is on the clipboard (renders delayed data)
function GetClipboard(Format: UINT): TBytes;
var
  h: HGLOBAL;
  p: Pointer;
begin
  Result := nil;
  if not OpenClipboardRetry then
    Exit;
  try
    h := GetClipboardData(Format);
    if h = 0 then
      Exit;
    p := GlobalLock(h);
    if p = nil then
      Exit;
    SetLength(Result, GlobalSize(h));
    Move(p^, Result[0], Length(Result));
    GlobalUnlock(h);
  finally
    CloseClipboard;
  end;
end;

// own format, version 1: signature, version, 32 bit size, data
function OwnV1(Signature, Version: DWORD; Size: Integer; const S: AnsiString): TBytes;
begin
  SetLength(Result, 12 + Length(S));
  Move(Signature, Result[0], 4);
  Move(Version, Result[4], 4);
  Move(Size, Result[8], 4);
  if S <> '' then
    Move(S[1], Result[12], Length(S));
end;

// version 2: the same with a 64 bit size
function OwnV2(Size: Int64; const S: AnsiString): TBytes;
var
  Signature, Version: DWORD;
begin
  Signature := CLIP_SIG;
  Version := CLIP_V2;
  SetLength(Result, 16 + Length(S));
  Move(Signature, Result[0], 4);
  Move(Version, Result[4], 4);
  Move(Size, Result[8], 8);
  if S <> '' then
    Move(S[1], Result[16], Length(S));
end;

// RegEdit_HexData: 32 bit size, data
function RegEditRec(Size: Integer; const S: AnsiString): TBytes;
begin
  SetLength(Result, 4 + Length(S));
  Move(Size, Result[0], 4);
  if S <> '' then
    Move(S[1], Result[4], Length(S));
end;

function BytesAt(const B: TBytes; Offset, Count: Integer): string;
begin
  Result := '';
  if (Count > 0) and (Offset + Count <= Length(B)) then
    SetString(Result, PAnsiChar(@B[Offset]), Count);
end;

function DWordAt(const B: TBytes; Offset: Integer): DWORD;
begin
  Result := 0;
  if Offset + 4 <= Length(B) then
    Move(B[Offset], Result, 4);
end;

{ TTestClipboard }

procedure TTestClipboard.SetUp;
begin
  FNoDialog := ClipFormatNoDialog;
  ClipFormatNoDialog := True;
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
  Load(DATA);
end;

procedure TTestClipboard.TearDown;
begin
  // releases the data object of a copy before the editor goes
  OleSetClipboard(nil);
  FEditor := nil;
  FreeAndNil(FForm);
  EmptyTheClipboard;
  ClipFormatNoDialog := FNoDialog;
end;

function TTestClipboard.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestClipboard.Load(const S: string);
var
  m: TMemoryStream;
begin
  m := TMemoryStream.Create;
  try
    m.WriteBuffer(S[1], Length(S));
    m.Position := 0;
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
end;

procedure TTestClipboard.PasteOver(Start, Count: Integer; const Expected: string;
  const Msg: string);
begin
  FEditor.SelStart := Start;
  FEditor.SelCount := Count;
  AssertTrue(Msg + ': pasted', FEditor.CBPaste);
  AssertEquals(Msg, Expected, Content);
end;

procedure TTestClipboard.Refused(Format: UINT; const Rec: TBytes; const Msg: string);
var
  Before: string;
begin
  Before := Content;
  AssertTrue(Msg + ': set', PutClipboard(Format, Rec));
  FEditor.SelStart := 4;
  FEditor.SelCount := 4;
  AssertFalse(Msg + ': refused', FEditor.CBPaste);
  AssertEquals(Msg + ': unchanged', Before, Content);
  AssertFalse(Msg + ': no undo', FEditor.CanUndo);
end;

procedure TTestClipboard.CopyWritesOwnFormat;
var
  B: TBytes;
  i: Integer;
begin
  FEditor.SelStart := 4;
  FEditor.SelCount := 4;
  AssertTrue('copied', FEditor.CBCopy);
  B := nil;
  for i := 1 to 10 do
  begin
    B := GetClipboard(CfOwn);
    if B <> nil then
      Break;
    Sleep(50);
  end;
  AssertTrue('own format there', Length(B) >= 16);
  AssertEquals('signature', Int64(CLIP_SIG), Int64(DWordAt(B, 0)));
  // small data keep version 1, older versions can paste them
  AssertEquals('version', Int64(CLIP_V1), Int64(DWordAt(B, 4)));
  AssertEquals('size', Int64(4), Int64(DWordAt(B, 8)));
  AssertEquals('data', '4567', BytesAt(B, 12, 4));
end;

procedure TTestClipboard.CopyWritesRegEditAndText;
var
  R, T: TBytes;
  i: Integer;
begin
  // a zero byte: the binary formats keep all, the text ends there
  Load('ab'#0'cd');
  FEditor.SelStart := 0;
  FEditor.SelCount := 5;
  AssertTrue('copied', FEditor.CBCopy);
  R := nil;
  T := nil;
  for i := 1 to 10 do
  begin
    R := GetClipboard(CfRegEdit);
    T := GetClipboard(CF_TEXT);
    if (R <> nil) and (T <> nil) then
      Break;
    Sleep(50);
  end;
  AssertTrue('regedit there', Length(R) >= 9);
  AssertEquals('regedit size', Int64(5), Int64(DWordAt(R, 0)));
  AssertEquals('regedit data', 'ab'#0'cd', BytesAt(R, 4, 5));
  AssertTrue('text there', Length(T) >= 3);
  AssertEquals('text up to the zero', 'ab'#0, BytesAt(T, 0, 3));
end;

procedure TTestClipboard.CutAndPasteBinary;
var
  S: string;
begin
  S := 'ab'#0#255'cdef';
  Load(S);
  FEditor.SelStart := 1;
  FEditor.SelCount := 3;
  AssertTrue('cut', FEditor.CBCut);
  AssertEquals('cut away', 'acdef', Content);
  PasteOver(1, 1, 'ab'#0#255'def', 'paste the cut bytes');
end;

procedure TTestClipboard.PasteVersion1;
begin
  AssertTrue('set', PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'wxyz')));
  PasteOver(4, 4, '0123wxyz89ABCDEF', 'version 1');
  // the size counts, not the memory
  AssertTrue('set', PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 2, 'klmn')));
  PasteOver(0, 2, 'kl23wxyz89ABCDEF', 'version 1, shorter than the memory');
end;

procedure TTestClipboard.PasteVersion2;
begin
  AssertTrue('set', PutClipboard(CfOwn, OwnV2(4, 'wxyz')));
  PasteOver(4, 4, '0123wxyz89ABCDEF', 'version 2');
end;

procedure TTestClipboard.PasteRegEdit;
begin
  AssertTrue('set', PutClipboard(CfRegEdit, RegEditRec(5, 'w'#0'xyz')));
  PasteOver(4, 4, '0123w'#0'xyz89ABCDEF', 'regedit');
end;

procedure TTestClipboard.DamagedOwnFormat;
begin
  Refused(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, -1, 'abcd'), 'v1 negative size');
  Refused(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, High(Integer), 'abcd'), 'v1 2 GB');
  Refused(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 1000, 'abcd'), 'v1 size past the memory');
  Refused(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 0, 'abcd'), 'v1 nothing');
  Refused(CfOwn, OwnV1($11111111, CLIP_V1, 4, 'abcd'), 'wrong signature');
  Refused(CfOwn, OwnV1(CLIP_SIG, $00030001, 4, 'abcd'), 'unknown version');
  Refused(CfOwn, OwnV2(-1, 'abcd'), 'v2 negative size');
  Refused(CfOwn, OwnV2(High(Int64), 'abcd'), 'v2 huge size');
  Refused(CfOwn, OwnV2(Int64($100000004), 'abcd'), 'v2 size over 32 bit');
  Refused(CfOwn, OwnV2(1000, 'abcd'), 'v2 size past the memory');
  Refused(CfOwn, Copy(OwnV1(CLIP_SIG, CLIP_V1, 4, ''), 0, 6), 'header cut off');
  Refused(CfOwn, Copy(OwnV2(4, ''), 0, 12), 'v2 header cut off');
  // the editor still pastes a sound record
  AssertTrue('set', PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'wxyz')));
  PasteOver(4, 4, '0123wxyz89ABCDEF', 'afterwards');
end;

procedure TTestClipboard.DamagedRegEdit;
begin
  Refused(CfRegEdit, RegEditRec(-1, 'abcd'), 'negative size');
  Refused(CfRegEdit, RegEditRec(High(Integer), 'abcd'), '2 GB');
  Refused(CfRegEdit, RegEditRec(1000, 'abcd'), 'size past the memory');
  Refused(CfRegEdit, RegEditRec(0, 'abcd'), 'nothing');
  Refused(CfRegEdit, Copy(RegEditRec(4, ''), 0, 2), 'header cut off');
  AssertTrue('set', PutClipboard(CfRegEdit, RegEditRec(4, 'wxyz')));
  PasteOver(4, 4, '0123wxyz89ABCDEF', 'afterwards');
end;

procedure TTestClipboard.HexClipboardFunctions;
var
  S: string;
  Src: AnsiString;

  // GetTHHexEditorClipboardData with a record set before
  procedure NotRead(const Rec: TBytes; const Msg: string);
  begin
    AssertTrue(Msg + ': set', PutClipboard(CfOwn, Rec));
    AssertFalse(Msg, GetTHHexEditorClipboardData(S));
    AssertEquals(Msg + ': empty', '', S);
  end;

begin
  Src := 'a'#0'bc';
  THSetHexClipboardData(@Src[1], Length(Src), 'x.bin', False, False);
  AssertTrue('read back', GetTHHexEditorClipboardData(S));
  AssertEquals('same bytes', 'a'#0'bc', S);
  OleSetClipboard(nil);
  NotRead(OwnV1(CLIP_SIG, CLIP_V1, -1, 'abcd'), 'negative size');
  NotRead(OwnV1(CLIP_SIG, CLIP_V1, 1000, 'abcd'), 'size past the memory');
  NotRead(OwnV1($11111111, CLIP_V1, 4, 'abcd'), 'wrong signature');
  // data over 2 GB (version 2) are not searched
  NotRead(OwnV2(4, 'abcd'), 'version 2');
  EmptyTheClipboard;
  AssertFalse('empty clipboard', GetTHHexEditorClipboardData(S));
end;

// a selection dropped as a file, for example into the explorer
procedure TTestClipboard.FileFormats;
const
  NAME = 'Dump of ä-€.bin';
var
  B: TBytes;
  A: AnsiString;
begin
  THSetHexClipboardData(PChar(DATA), Length(DATA), 'C:\x\ä-€.dat', False, False);
  B := GetClipboard(RegisterClipboardFormat('FileContents'));
  AssertEquals('contents', DATA, BytesAt(B, 0, Length(DATA)));
  B := GetClipboard(RegisterClipboardFormat('FileGroupDescriptorW'));
  AssertTrue('unicode', Length(B) >= SizeOf(TFileGroupDescriptorW));
  with PFileGroupDescriptorW(@B[0])^ do
  begin
    AssertEquals('count', 1, Integer(cItems));
    AssertEquals('size', Length(DATA), Integer(fgd[0].nFileSizeLow));
    AssertEquals('name', NAME, UTF8Encode(UnicodeString(PWideChar(@fgd[0].cFileName))));
  end;
  B := GetClipboard(RegisterClipboardFormat('FileGroupDescriptor'));
  AssertTrue('ansi', Length(B) >= SizeOf(TFileGroupDescriptorA));
  A := PAnsiChar(@PFileGroupDescriptorA(@B[0])^.fgd[0].cFileName);
  AssertEquals('ansi name', 'Dump of '#$E4'-'#$80'.bin', A);
end;

type
  // has the clipboard open for a while, as another program: with a window of its own
  THolder = class(TThread)
  private
    FTime: Cardinal;
  protected
    procedure Execute; override;
  public
    Opened: THandle;
    constructor Create(ATime: Cardinal);
    procedure AfterConstruction; override;
    destructor Destroy; override;
  end;

constructor THolder.Create(ATime: Cardinal);
begin
  FTime := ATime;
  Opened := CreateEvent(nil, True, False, nil);
  inherited Create(False);
end;

procedure THolder.AfterConstruction;
begin
  // starts it
  inherited AfterConstruction;
  WaitForSingleObject(Opened, 5000);
end;

destructor THolder.Destroy;
begin
  inherited Destroy;
  CloseHandle(Opened);
end;

procedure THolder.Execute;
var
  h: HWND;
  i: Integer;
begin
  h := CreateWindowW('Static', nil, 0, 0, 0, 0, 0, 0, 0, HInstance, nil);
  i := 0;
  while not OpenClipboard(h) and (i < 40) do
  begin
    Inc(i);
    Sleep(25);
  end;
  SetEvent(Opened);
  Sleep(FTime);
  if i < 40 then
    CloseClipboard;
  DestroyWindow(h);
end;

procedure TTestClipboard.WaitsWhileBusy;
var
  H: THolder;
  S: RawByteString;
  T: string;

  procedure Hold;
  begin
    H.Free;
    H := THolder.Create(200);
    AssertFalse('it is open elsewhere', OpenClipboard(0));
  end;

begin
  H := nil;
  try
    Hold;
    SetClipText('one ä');
    // by the other program: the lcl reads its own text without the clipboard
    AssertEquals('text written', 'o'#0'n'#0'e'#0, BytesAt(GetClipboard(CF_UNICODETEXT), 0, 6));
    AssertTrue(PutClipboard(CF_UNICODETEXT, TBytes.Create(Ord('x'), 0, 0, 0)));
    Hold;
    AssertEquals('text read', 'x', ClipText);
    AssertTrue(PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'wxyz')));
    Hold;
    AssertTrue('data read', ClipData(CfOwn, S) and (Length(S) >= 16));
    Hold;
    PasteOver(4, 4, '0123wxyz89ABCDEF', 'pasted');
    Hold;
    FEditor.SelStart := 4;
    FEditor.SelCount := 2;
    AssertTrue('copied', FEditor.CBCopy);
    T := '';
    AssertTrue(GetTHHexEditorClipboardData(T));
    AssertEquals('wx', T);
  finally
    H.Free;
  end;
end;

procedure TTestClipboard.BusyIsAnError;
var
  H: THolder;
  S: RawByteString;
  T: string;
  What: Integer;
  Raised: Boolean;
begin
  AssertTrue(PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'wxyz')));
  FEditor.SelStart := 4;
  FEditor.SelCount := 4;
  H := THolder.Create(8000);
  try
    for What := 0 to 4 do
    begin
      Raised := False;
      try
        case What of
          0: SetClipText('new');
          1: ClipData(CfOwn, S);
          2: FEditor.CBPaste;
          3: FEditor.CBCut;
          4: T := ClipText;
        end;
      except
        on EClipboardBusy do
          Raised := True;
      end;
      AssertTrue('said so: ' + IntToStr(What), Raised);
    end;
    AssertEquals('nothing cut or pasted', DATA, Content);
  finally
    H.Free;
  end;
  AssertTrue('the old contents are there', GetTHHexEditorClipboardData(T));
  AssertEquals('wxyz', T);
end;

var
  Reads: Integer;

procedure CountReads(AUse: TClipUse);
begin
  if AUse = cuRead then
    Inc(Reads);
end;

procedure TTestClipboard.NoQuestionForNothing;
begin
  Reads := 0;
  OnClipGate := @CountReads;
  try
    EmptyTheClipboard;
    AssertFalse('empty', FEditor.CBPaste);
    AssertEquals('nothing to ask for', 0, Reads);
    AssertTrue(PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'wxyz')));
    FEditor.ReadOnlyView := True;
    AssertFalse('read only', FEditor.CBPaste);
    AssertEquals('not pasted', 0, Reads);
    FEditor.ReadOnlyView := False;
    PasteOver(4, 4, '0123wxyz89ABCDEF', 'pasted');
    AssertEquals('asked once', 1, Reads);
  finally
    OnClipGate := nil;
  end;
end;

type
  TEditorAccess = class(TTHHexEditorEx);

{ new data, then another program has the clipboard open for a moment }
procedure TTestClipboard.CanPasteWhileBusy;
var
  H: THolder;
  Before, Meanwhile, After: Boolean;
  T: QWord;
begin
  AssertTrue(PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'abcd')));
  Before := FEditor.CanPaste;
  // new again: what was asked before is answered without the clipboard
  AssertTrue(PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'wxyz')));
  H := THolder.Create(200);
  try
    AssertFalse('it is open elsewhere', OpenClipboard(0));
    T := GetTickCount64;
    Meanwhile := FEditor.CanPaste;
    T := GetTickCount64 - T;
  finally
    H.Free;
  end;
  After := FEditor.CanPaste;
  AssertTrue('free', Before);
  AssertTrue('free again', After);
  AssertTrue('does not wait: ' + IntToStr(T) + ' ms', T < 100);
  AssertTrue('busy', Meanwhile);
end;

procedure TTestClipboard.PasteNewDataWhileBusy;
var
  H: THolder;
  T: QWord;
  Raised: Boolean;
begin
  AssertTrue(PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'wxyz')));
  H := THolder.Create(200);
  try
    AssertFalse('it is open elsewhere', OpenClipboard(0));
    PasteOver(4, 4, '0123wxyz89ABCDEF', 'pasted');
  finally
    H.Free;
  end;
  // all waits together take a second
  AssertTrue(PutClipboard(CfOwn, OwnV1(CLIP_SIG, CLIP_V1, 4, 'abcd')));
  H := THolder.Create(3000);
  try
    AssertFalse('it is open elsewhere again', OpenClipboard(0));
    Raised := False;
    T := GetTickCount64;
    try
      FEditor.CBPaste;
    except
      on EClipboardBusy do
        Raised := True;
    end;
    T := GetTickCount64 - T;
  finally
    H.Free;
  end;
  AssertTrue('a message', Raised);
  AssertTrue(IntToStr(T) + ' ms', T < 1800);
end;

// what another program gets
function TTestClipboard.Copied(const AData: RawByteString; ACharset: TTHCharset; AFormat: TClipFormat;
  AHex: Boolean): RawByteString;
var
  Form: TForm;
  E: TTHHexEditorEx;
  M: TMemoryStream;
  Obj: IDataObject;
  F: TFormatEtc;
  Medium: TStgMedium;
begin
  Form := TForm.CreateNew(nil);
  try
    E := TTHHexEditorEx.Create(Form);
    E.Parent := Form;
    M := TMemoryStream.Create;
    try
      M.WriteBuffer(AData[1], Length(AData));
      M.Position := 0;
      E.LoadFromStream(M);
    finally
      M.Free;
    end;
    E.Charset := ACharset;
    E.ClipboardAsHexText := AHex;
    E.SelectAll;
    AssertEquals('selected', Length(AData), E.SelCount);
    Obj := TEditorAccess(E).CopyObject;
  finally
    // the object outlives the editor
    Form.Free;
  end;
  F := Default(TFormatEtc);
  F.cfFormat := AFormat;
  F.dwAspect := DVASPECT_CONTENT;
  F.lindex := -1;
  F.tymed := TYMED_HGLOBAL;
  AssertTrue('format ' + IntToStr(AFormat) + ' is offered', Obj.QueryGetData(F) = S_OK);
  Medium := Default(TStgMedium);
  AssertTrue('format ' + IntToStr(AFormat) + ' comes', Obj.GetData(F, Medium) = S_OK);
  try
    SetLength(Result, GlobalSize(Medium.hGlobal));
    Move(GlobalLock(Medium.hGlobal)^, Result[1], Length(Result));
    GlobalUnlock(Medium.hGlobal);
  finally
    ReleaseStgMedium(Medium);
  end;
end;

function TTestClipboard.CopiedText(const AData: RawByteString; ACharset: TTHCharset; AHex: Boolean): string;
var
  S: RawByteString;
  n: SizeInt;
begin
  S := Copied(AData, ACharset, CF_UNICODETEXT, AHex);
  n := IndexWord(S[1], Length(S) div 2, 0);
  AssertTrue('zero at the end', n >= 0);
  Result := UTF8Encode(Copy(UnicodeString(PWideChar(S)), 1, n));
end;

procedure TTestClipboard.RawTextStays;
begin
  AssertEquals('ansi', #$E4'bc', PChar(Copied(#$E4'bc', csAnsi, CF_TEXT)));
  AssertEquals('utf-8', #$C3#$A4, PChar(Copied(#$C3#$A4, csUtf8, CF_TEXT)));
  AssertEquals('up to the zero', 'ab', PChar(Copied('ab'#0'cd', csAnsi, CF_TEXT)));
  AssertEquals('hex', '6162', PChar(Copied('ab', csAnsi, CF_TEXT, True)));
end;

{ the characters of the set that the editor shows }
procedure TTestClipboard.TextAsShown;
begin
  AssertEquals('ansi', UTF8Encode(csAnsi.BytesToText(#$E4'bc')), CopiedText(#$E4'bc', csAnsi));
  AssertEquals('ansi, up to the zero', 'ab', CopiedText('ab'#0'cd', csAnsi));
  AssertEquals('utf-8', #$C3#$A4#$E2#$82#$AC#$F0#$9F#$98#$80, CopiedText(#$C3#$A4#$E2#$82#$AC#$F0#$9F#$98#$80, csUtf8));
  AssertEquals('utf-16', 'Hallo', CopiedText('H'#0'a'#0'l'#0'l'#0'o'#0, csUtf16LE));
  AssertEquals('big endian', 'Hallo', CopiedText(#0'H'#0'a'#0'l'#0'l'#0'o', csUtf16BE));
  AssertEquals('utf-16, up to the zero', 'H', CopiedText('H'#0#0#0'x'#0, csUtf16LE));
  AssertEquals('no text', '', CopiedText(#0'abc', csAnsi));
end;

procedure TTestClipboard.TextAsHexDigits;
var
  S, H: RawByteString;
  i: Integer;
begin
  AssertEquals('4800', CopiedText('H'#0, csUtf16LE, True));
  S := '';
  H := '';
  for i := 0 to 255 do
  begin
    S := S + Chr(i);
    H := H + IntToHex(i, 2);
  end;
  AssertEquals('all', H, CopiedText(S, csUtf8, True));
end;

{ longer than a part: no character is cut }
procedure TTestClipboard.TextInParts;

  procedure Check(const AText: string; ACharset: TTHCharset; const AMsg: string);
  var
    S: RawByteString;
    i, n: Integer;
  begin
    n := 2500000 div Length(AText);
    SetLength(S, n * Length(AText));
    for i := 0 to n - 1 do
      Move(AText[1], S[i * Length(AText) + 1], Length(AText));
    AssertTrue(AMsg, UTF8Encode(ACharset.BytesToText(S)) = CopiedText(S, ACharset));
  end;

begin
  Check(#$C3#$A4#$E2#$82#$AC#$F0#$9F#$98#$80, csUtf8, 'utf-8');
  Check(#$C3#$A4#$E2#$82#$AC' '#$F0#$9F#$98#$80, csUtf8, 'utf-8 with spaces');
  Check(#$E4'b'#13#10, csAnsi, 'ansi');
  Check('a'#0#$3D#$D8#0#$DE, csUtf16LE, 'utf-16');
end;

{ a program takes the first format that it knows: here the own one, elsewhere the
  text with its characters before the raw one }
procedure TTestClipboard.TextFormatOrder;
var
  Obj: IDataObject;
  Enum: IEnumFormatEtc;
  F: TFormatEtc;
  Names: string;
begin
  FEditor.SelectAll;
  Obj := TEditorAccess(FEditor).CopyObject;
  AssertTrue(Obj.EnumFormatEtc(DATADIR_GET, Enum) = S_OK);
  Names := '';
  while Enum.Next(1, F, nil) = S_OK do
    if F.cfFormat = CfOwn then
      Names := Names + 'own '
    else if F.cfFormat = CF_UNICODETEXT then
      Names := Names + 'unicode '
    else if F.cfFormat = CF_TEXT then
      Names := Names + 'text '
    else if F.cfFormat = CfRegEdit then
      Names := Names + 'regedit ';
  AssertEquals('own unicode text regedit ', Names);
end;

{ a large text is not left behind as unicode, windows makes it of the other one then }
procedure TTestClipboard.LargeTextAtEnd;
var
  S: RawByteString;
  B: TBytes;
begin
  S := StringOfChar('a', 17 * 1024 * 1024);
  Load(S);
  FEditor.FlushClipboardAtShutDown := True;
  FEditor.SelectAll;
  AssertTrue('copied', FEditor.CBCopy);
  FEditor := nil;
  FreeAndNil(FForm);
  B := GetClipboard(CF_UNICODETEXT);
  AssertTrue('text: ' + IntToStr(Length(B)), (Length(B) >= 2 * Length(S)) and (PWideChar(@B[0])[Length(S) - 1] = 'a'));
  B := GetClipboard(CfOwn);
  AssertTrue('own format', Length(B) >= Length(S));
end;

initialization
  // the registered names (the same as in THHexEditorEx)
  CfOwn := RegisterClipboardFormat('TMPHexeditorEx Clipboard Format');
  CfRegEdit := RegisterClipboardFormat('RegEdit_HexData');
  CfExcludeMonitor := RegisterClipboardFormat(
    'ExcludeClipboardContentFromMonitorProcessing');
  CfInHistory := RegisterClipboardFormat('CanIncludeInClipboardHistory');
  SaveUserText;
  RegisterTest(TTestClipboard);

finalization
  RestoreUserText;
end.
