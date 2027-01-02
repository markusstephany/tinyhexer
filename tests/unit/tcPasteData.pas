(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the formats of other programs, also damaged ones, pasted from a data object of
  the test; the clipboard itself is not used (see tcClipboard) }
unit tcPasteData;

{$mode delphi}

interface

uses
  SysUtils, Classes, Math, Forms, Windows, ActiveX, ShlObj, fpcunit, testregistry, THHexEditor, THCharsets, THHexEditorEx;

type
  TTestPasteData = class(TTestCase)
  private
    // the drop effect after Drop
    FEffect: Longint;
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    FNoDialog: Boolean;
    function Content: string;
    procedure Load(const S: string);
    function Paste(Format: TClipFormat; const Data: RawByteString; Second: TClipFormat = 0): Boolean;
    // dropped at the position; Move: with the shift key
    function Drop(Format: TClipFormat; const Data: RawByteString; APos: Integer;
      Move: Boolean): Boolean;
    // the selection moved like MouseMove and Drop do it
    procedure MoveTo(APos: Integer);
    // pasted into an empty editor; '-': refused
    function Pasted(Format: TClipFormat; const Data: RawByteString): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure HexText;
    procedure ChosenFormat;
    procedure Texts;
    procedure ShortRecords;
    procedure Bitmaps;
    procedure FixedSize;
    procedure WholeUnits;
    procedure OwnDataStayComplete;
    procedure DropData;
    procedure DropFixedSize;
    procedure FileContents;
    procedure FileRefused;
    procedure FileNames;
    procedure MoveInside;
    procedure MoveOddEnd;
    procedure MoveSmallUndo;
    procedure MoveTakesBookmarks;
    procedure DragRefused;
    procedure TargetOutlivesEditor;
  end;

implementation

type
  TEditorAccess = class(TTHHexEditorEx);

  { one format in global memory, or two with the same data }
  TOneFormat = class(TInterfacedObject, IDataObject)
  private
    // the second one only if given
    FFormats: array[0..1] of TFormatEtc;
    FCount: Integer;
    FData: RawByteString;
  public
    constructor Create(Format: TClipFormat; const Data: RawByteString; Second: TClipFormat = 0);
    function GetData(const formatetcIn: TFormatEtc; out medium: TStgMedium): HResult; stdcall;
    function GetDataHere(const formatetc: TFormatEtc; out medium: TStgMedium): HResult; stdcall;
    function QueryGetData(const formatetc: TFormatEtc): HResult; stdcall;
    function GetCanonicalFormatEtc(const formatetc: TFormatEtc;
      out formatetcOut: TFormatEtc): HResult; stdcall;
    function SetData(const formatetc: TFormatEtc; var medium: TStgMedium;
      fRelease: BOOL): HResult; stdcall;
    function EnumFormatEtc(dwDirection: longword;
      out enumFormatEtc: IEnumFormatEtc): HResult; stdcall;
    function DAdvise(const formatetc: TFormatEtc; advf: longword;
      const advSink: IAdviseSink; out dwConnection: longword): HResult; stdcall;
    function DUnadvise(dwConnection: longword): HResult; stdcall;
    function EnumDAdvise(out enumAdvise: IEnumStatData): HResult; stdcall;
  end;

// the declaration of the rtl passes an open array
function NewFormatEnum(Count: UINT; Formats: PFormatEtc; out Enum: IEnumFormatEtc): HResult;
  stdcall; external 'shell32.dll' name 'SHCreateStdEnumFmtEtc';

constructor TOneFormat.Create(Format: TClipFormat; const Data: RawByteString;
  Second: TClipFormat);
begin
  inherited Create;
  FFormats[0].cfFormat := Format;
  FFormats[0].dwAspect := DVASPECT_CONTENT;
  FFormats[0].lindex := -1;
  FFormats[0].tymed := TYMED_HGLOBAL;
  FFormats[1] := FFormats[0];
  FFormats[1].cfFormat := Second;
  FCount := 1 + Ord(Second <> 0);
  FData := Data;
end;

function TOneFormat.GetData(const formatetcIn: TFormatEtc; out medium: TStgMedium): HResult;
  stdcall;
begin
  FillChar(medium, SizeOf(medium), 0);
  medium.tymed := TYMED_HGLOBAL;
  medium.hGlobal := GlobalAlloc(GMEM_MOVEABLE or GMEM_ZEROINIT, Length(FData));
  if FData <> '' then
  begin
    Move(FData[1], GlobalLock(medium.hGlobal)^, Length(FData));
    GlobalUnlock(medium.hGlobal);
  end;
  Result := S_OK;
end;

function TOneFormat.GetDataHere(const formatetc: TFormatEtc; out medium: TStgMedium): HResult;
  stdcall;
begin
  Result := E_NOTIMPL;
end;

function TOneFormat.QueryGetData(const formatetc: TFormatEtc): HResult; stdcall;
begin
  if (formatetc.cfFormat = FFormats[0].cfFormat) or
    ((FCount = 2) and (formatetc.cfFormat = FFormats[1].cfFormat)) then
    Result := S_OK
  else
    Result := DV_E_FORMATETC;
end;

function TOneFormat.GetCanonicalFormatEtc(const formatetc: TFormatEtc;
  out formatetcOut: TFormatEtc): HResult; stdcall;
begin
  Result := E_NOTIMPL;
end;

function TOneFormat.SetData(const formatetc: TFormatEtc; var medium: TStgMedium;
  fRelease: BOOL): HResult; stdcall;
begin
  Result := E_NOTIMPL;
end;

function TOneFormat.EnumFormatEtc(dwDirection: longword;
  out enumFormatEtc: IEnumFormatEtc): HResult; stdcall;
begin
  Result := NewFormatEnum(FCount, @FFormats[0], enumFormatEtc);
end;

function TOneFormat.DAdvise(const formatetc: TFormatEtc; advf: longword;
  const advSink: IAdviseSink; out dwConnection: longword): HResult; stdcall;
begin
  Result := OLE_E_ADVISENOTSUPPORTED;
end;

function TOneFormat.DUnadvise(dwConnection: longword): HResult; stdcall;
begin
  Result := OLE_E_ADVISENOTSUPPORTED;
end;

function TOneFormat.EnumDAdvise(out enumAdvise: IEnumStatData): HResult; stdcall;
begin
  Result := OLE_E_ADVISENOTSUPPORTED;
end;

{ TTestPasteData }

procedure TTestPasteData.SetUp;
begin
  FNoDialog := ClipFormatNoDialog;
  ClipFormatNoDialog := True;
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
  FForm.SetBounds(0, 0, 900, 500);
  FEditor.SetBounds(0, 0, 900, 500);
  FEditor.HandleNeeded;
  FEditor.InsertMode := True;
end;

procedure TTestPasteData.TearDown;
begin
  FEditor := nil;
  FreeAndNil(FForm);
  ClipFormatNoDialog := FNoDialog;
end;

function TTestPasteData.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestPasteData.Load(const S: string);
var
  m: TStringStream;
begin
  m := TStringStream.Create(S);
  try
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
end;

function TTestPasteData.Paste(Format: TClipFormat; const Data: RawByteString;
  Second: TClipFormat): Boolean;
var
  Obj: IDataObject;
  Effect: Longint;
begin
  Obj := TOneFormat.Create(Format, Data, Second);
  Effect := DROPEFFECT_COPY;
  Result := (TEditorAccess(FEditor).SupportsOLEData(Obj, 0, Classes.Point(0, 0), Effect,
    oleClipboard) = S_OK) and
    Succeeded(TEditorAccess(FEditor).InsertOLEData(Obj, 0, Classes.Point(0, 0), Effect, oleClipboard));
end;

function TTestPasteData.Drop(Format: TClipFormat; const Data: RawByteString; APos: Integer;
  Move: Boolean): Boolean;
var
  Obj: IDataObject;
  Keys: Longint;
  E: TEditorAccess;
begin
  Obj := TOneFormat.Create(Format, Data);
  E := TEditorAccess(FEditor);
  FEffect := DROPEFFECT_COPY or DROPEFFECT_MOVE;
  Keys := 0;
  if Move then
    Keys := MK_SHIFT;
  Result := E.SupportsOLEData(Obj, Keys, Classes.Point(0, 0), FEffect, oleDrop) = S_OK;
  if not Result then
    Exit;
  E.ModifyOLEDropEffect(Keys, Classes.Point(0, 0), FEffect);
  with E.CellRect(E.GetCursorAtPos(APos, False).X, E.GetCursorAtPos(APos, False).Y) do
    E.ShowDragCell(Left + 1, Top + 1);
  AssertEquals('drop position', APos, E.DropPosition);
  try
    Result := Succeeded(E.InsertOLEData(Obj, Keys, Classes.Point(0, 0), FEffect, oleDrop));
  finally
    E.HideDragCell;
  end;
end;

procedure TTestPasteData.MoveTo(APos: Integer);
var
  S: string;
  E: TEditorAccess;
begin
  E := TEditorAccess(FEditor);
  if E.IsSelected(APos) then
    APos := Min(E.SelStart, E.SelEnd);
  S := Copy(Content, Min(E.SelStart, E.SelEnd) + 1, E.SelCount);
  E.MoveSelection(PChar(S), Length(S), APos);
end;

function TTestPasteData.Pasted(Format: TClipFormat; const Data: RawByteString): string;
begin
  Load('');
  if Paste(Format, Data) then
    Result := Content
  else
  begin
    AssertEquals('refused, but changed', 0, FEditor.DataSize);
    Result := '-';
  end;
end;

procedure TTestPasteData.HexText;

  // reported, the selection stays
  procedure HalfByte(const Data: RawByteString);
  begin
    Load('xyz');
    FEditor.SelectAll;
    try
      Paste(CF_TEXT, Data);
    except
      on E: ETHHexEditor do
      begin
        AssertTrue(E.Message, Pos('odd number', E.Message) > 0);
        AssertEquals('xyz', Content);
        AssertEquals(3, FEditor.SelCount);
        AssertFalse('nothing to undo', FEditor.CanUndo);
        Exit;
      end;
    end;
    Fail('pasted: ' + Data);
  end;

begin
  FEditor.ClipboardAsHexText := True;
  AssertEquals('spaces and lines', 'ABC', Pasted(CF_TEXT, '41 42'#13#10'43'#0));
  AssertEquals('small letters', #$AB#$CD, Pasted(CF_TEXT, 'aB,Cd'#0));
  HalfByte('41 42 4'#0);
  HalfByte('4'#0);
  AssertEquals('digits in pairs or not', 'AB', Pasted(CF_TEXT, '4 14 2'#0));
  AssertEquals('no digit', '-', Pasted(CF_TEXT, 'xyz !'#0));
  AssertEquals('nothing', '-', Pasted(CF_TEXT, #0));
  AssertEquals('no zero at the end', 'AB', Copy(Pasted(CF_TEXT, '4142'), 1, 2));
  FEditor.SwapNibbles := True;
  AssertEquals('swapped', 'A', Pasted(CF_TEXT, '14'#0));
end;

var
  Asked: string;      // the names, the one offered in brackets
  AnswerIndex: Integer;
  AnswerHex, AnswerOK: Boolean;

function FakeSelect(Names: TStrings; var Index: Integer; var HexText: Boolean): Boolean;
var
  i: Integer;
begin
  Asked := '';
  for i := 0 to Names.Count - 1 do
  begin
    if i = Index then
      Asked := Asked + '[' + Names[i] + ']'
    else
      Asked := Asked + Names[i];
    if Names.Objects[i] <> nil then
      Asked := Asked + '*';
    Asked := Asked + ' ';
  end;
  Index := AnswerIndex;
  HexText := AnswerHex;
  Result := AnswerOK;
end;

// several formats fit: the user is asked
procedure TTestPasteData.ChosenFormat;
var
  Old: TSelectClipFormat;
  IndexOfText: Integer;

  function Choose(Index: Integer; Hex, OK: Boolean): string;
  begin
    AnswerIndex := Index;
    AnswerHex := Hex;
    AnswerOK := OK;
    Load('');
    Asked := '';
    Paste(CF_TEXT, '4142'#0#0, CF_UNICODETEXT);
    Result := Content;
  end;

begin
  Old := SelectClipFormatDialog;
  SelectClipFormatDialog := FakeSelect;
  ClipFormatNoDialog := False;
  try
    Choose(0, False, False);
    IndexOfText := Ord(Pos('Unicode', Asked) < Pos('Text*', Asked));
    AssertEquals('text', '4142', Choose(IndexOfText, False, True));
    AssertEquals('as hex text', 'AB', Choose(IndexOfText, True, True));
    AssertTrue('offered again: ' + Asked, Pos('[Text]*', Asked) > 0);
    AssertEquals('the other one', '4142', Choose(1 - IndexOfText, True, True));
    AssertEquals('cancelled', '', Choose(0, False, False));
    AssertTrue('the last one: ' + Asked, Pos('[Unicode Text] ', Asked) > 0);
    // nobody to ask
    SelectClipFormatDialog := nil;
    AssertEquals('no dialog', '4142', Choose(0, False, True));
    AssertEquals('not asked', '', Asked);
  finally
    SelectClipFormatDialog := Old;
  end;
end;

procedure TTestPasteData.Texts;
begin
  AssertEquals('up to the zero', 'ab', Pasted(CF_TEXT, 'ab'#0'cd'));
  AssertEquals('unicode', 'a'#0'b'#0, Pasted(CF_UNICODETEXT, 'a'#0'b'#0#0#0'c'#0));
  AssertEquals('half a character', 'a'#0, Pasted(CF_UNICODETEXT, 'a'#0'b'));
  AssertEquals('one byte', '-', Pasted(CF_UNICODETEXT, 'a'));
  FEditor.Charset := csUtf16BE;
  AssertEquals('big endian', #0'a'#0'b', Pasted(CF_UNICODETEXT, 'a'#0'b'#0#0#0));
end;

// memory too small for what the format promises, also none at all
procedure TTestPasteData.ShortRecords;
var
  Format: TClipFormat;
begin
  for Format in [CF_TEXT, CF_UNICODETEXT, CF_OEMTEXT, CF_DIB, CF_METAFILEPICT, CF_LOCALE,
    CF_TIFF, CF_RIFF, CF_WAVE] do
    AssertEquals(IntToStr(Format) + ' empty', '-', Pasted(Format, ''));
  AssertEquals('metafile', '-', Pasted(CF_METAFILEPICT, 'abcd'));
  AssertEquals('locale', '-', Pasted(CF_LOCALE, #7));
  AssertEquals('locale id', #7#4, Pasted(CF_LOCALE, #7#4#0#0));
end;

// the file header in front of the bitmap: its size and where the pixels begin
procedure TTestPasteData.Bitmaps;

  function Dib(HeadSize, Bits, Compression, Used, Extra: Integer): RawByteString;
  var
    H: TBitmapInfoHeader;
  begin
    FillChar(H, SizeOf(H), 0);
    H.biSize := HeadSize;
    H.biWidth := 1;
    H.biHeight := 1;
    H.biPlanes := 1;
    H.biBitCount := Bits;
    H.biCompression := Compression;
    H.biClrUsed := Used;
    SetString(Result, PChar(@H), SizeOf(H));
    Result := Result + StringOfChar(#0, Extra);
  end;

  procedure Check(const Msg, D: string; Offset: Integer);
  var
    R: string;
    H: TBitmapFileHeader;
  begin
    R := Pasted(CF_DIB, D);
    AssertEquals(Msg + ': data', D, Copy(R, SizeOf(H) + 1, Length(D)));
    Move(R[1], H, SizeOf(H));
    AssertEquals(Msg + ': size', Length(R), Integer(H.bfSize));
    AssertEquals(Msg + ': pixels', Offset, Integer(H.bfOffBits));
  end;

begin
  Check('24 bit', Dib(40, 24, BI_RGB, 0, 8), 54);
  Check('8 bit', Dib(40, 8, BI_RGB, 0, 1032), 54 + 1024);
  Check('4 bit, 3 colours', Dib(40, 4, BI_RGB, 3, 24), 54 + 12);
  Check('masks', Dib(40, 32, BI_BITFIELDS, 0, 16), 54 + 12);
  Check('version 5', Dib(124, 32, BI_BITFIELDS, 0, 88), 14 + 124);
  // size 12, 1 x 1, 1 plane, 1 bit: two colours of 3 bytes
  Check('os/2', #12#0#0#0#1#0#1#0#1#0#1#0 + StringOfChar(#0, 10), 14 + 12 + 6);
  AssertEquals('header cut off', '-', Pasted(CF_DIB, Copy(Dib(40, 24, BI_RGB, 0, 0), 1, 20)));
  AssertEquals('colours cut off', '-', Pasted(CF_DIB, Dib(40, 8, BI_RGB, 0, 8)));
  AssertEquals('too many colours', '-', Pasted(CF_DIB, Dib(40, 8, BI_RGB, -1, 8)));
end;

procedure TTestPasteData.FixedSize;

  procedure Check(const Msg: string; APos: Integer; const Data, Expected: string);
  begin
    FEditor.NoSizeChange := False;
    Load('01234567');
    FEditor.NoSizeChange := True;
    FEditor.Seek(APos, soFromBeginning);
    Paste(CF_TEXT, Data);
    AssertEquals(Msg, Expected, Content);
    if FEditor.CanUndo then
      FEditor.Undo;
    AssertEquals(Msg + ', undone', '01234567', Content);
  end;

begin
  Check('middle', 2, 'abc'#0, '01abc567');
  Check('past the end', 6, 'abc'#0, '012345ab');
  Check('last byte', 7, 'abc'#0, '0123456a');
  Check('longer than all', 0, '0123456789'#0, '01234567');
end;

procedure TTestPasteData.WholeUnits;
begin
  FEditor.BytesPerUnit := 2;
  AssertEquals('three', 'ab', Pasted(CF_TEXT, 'abc'#0));
  AssertEquals('one', '-', Pasted(CF_TEXT, 'a'#0));
end;

{ cut, copied and pasted inside this program nothing is lost: a selection at the
  end of the data need not be whole units }
procedure TTestPasteData.OwnDataStayComplete;

  // version 1 of the format, see OwnV1 in tcClipboard
  procedure PasteOwn(const S: string);
  var
    H: array[0..2] of DWORD;
    R: RawByteString;
  begin
    H[0] := $4854504D;
    H[1] := $00010001;
    H[2] := Length(S);
    SetLength(R, 12);
    Move(H, R[1], 12);
    Paste(RegisterClipboardFormat('TMPHexeditorEx Clipboard Format'), R + S);
  end;

  procedure Check(const Msg: string; AFrom, APos: Integer; const AWant: string);
  var
    S: string;
  begin
    FEditor.BytesPerUnit := 4;
    Load('0123456789');
    FEditor.SelStart := AFrom;
    FEditor.SelEnd := 9;
    AssertEquals(Msg + ', selected', 10 - AFrom, FEditor.SelCount);
    S := Copy(Content, AFrom + 1, FEditor.SelCount);
    FEditor.DeleteSelection;
    if FEditor.DataSize > 0 then
      FEditor.SelStart := APos;
    PasteOwn(S);
    AssertEquals(Msg, AWant, Content);
  end;

begin
  Check('all', 0, 0, '0123456789');
  Check('the end in front', 4, 0, '4567890123');
  // a fixed size stays: the bytes are written over others
  Load('0123456789ABCDEF');
  FEditor.NoSizeChange := True;
  FEditor.Seek(0, soFromBeginning);
  PasteOwn('uvwxyz');
  AssertEquals('fixed size', 'uvwxyz6789ABCDEF', Content);
  FEditor.Undo;
  AssertEquals('fixed size, undone', '0123456789ABCDEF', Content);
end;

procedure TTestPasteData.DropData;
begin
  Load('01234567');
  AssertTrue(Drop(CF_TEXT, 'ab'#0, 3, False));
  AssertEquals('012ab34567', Content);
  AssertEquals(DROPEFFECT_COPY, FEffect);
  Load('01234567');
  AssertTrue(Drop(CF_TEXT, 'ab'#0, 8, False));
  AssertEquals('at the end', '01234567ab', Content);
  Load('01234567');
  FEditor.SelStart := 2;
  FEditor.SelEnd := 4;
  AssertTrue(Drop(CF_TEXT, 'ab'#0, 2, False));
  AssertEquals('on the selection', '01ab567', Content);
  AssertFalse('nothing', Drop(CF_TEXT, #0, 1, True));
  AssertEquals('nothing: effect', DROPEFFECT_NONE, FEffect);
end;

// the source of a move deletes its data, unless the effect says otherwise
procedure TTestPasteData.DropFixedSize;
begin
  Load('01234567');
  FEditor.NoSizeChange := True;
  AssertTrue(Drop(CF_TEXT, 'ab'#0, 3, True));
  AssertEquals('012ab567', Content);
  AssertEquals('moved', DROPEFFECT_MOVE, FEffect);
  Drop(CF_TEXT, 'xyz'#0, 6, True);
  AssertEquals('only the first fit', '012ab5xy', Content);
  AssertFalse('not all moved', FEffect = DROPEFFECT_MOVE);
  FEditor.NoSizeChange := False;
  Load('01234567');
  FEditor.NoSizeChange := True;
  AssertFalse('behind the end', Drop(CF_TEXT, 'ab'#0, 8, True));
  AssertEquals('01234567', Content);
  AssertEquals('behind the end: effect', DROPEFFECT_NONE, FEffect);
  FEditor.NoSizeChange := False;
  FEditor.BytesPerUnit := 2;
  AssertTrue(Drop(CF_TEXT, 'abc'#0, 2, True));
  AssertEquals('whole units', '01ab234567', Content);
  AssertEquals('whole units: effect', DROPEFFECT_COPY, FEffect);
end;

// CF_HDROP: header, names, an empty name
function DropFiles(const Names: array of UnicodeString): RawByteString;
var
  H: TDropFiles;
  U: UnicodeString;
  i: Integer;
begin
  FillChar(H, SizeOf(H), 0);
  H.pFiles := SizeOf(H);
  H.fWide := True;
  U := '';
  for i := 0 to High(Names) do
    U := U + Names[i] + #0;
  U := U + #0;
  SetLength(Result, SizeOf(H) + Length(U) * 2);
  Move(H, Result[1], SizeOf(H));
  Move(U[1], Result[1 + SizeOf(H)], Length(U) * 2);
end;

procedure WriteText(const Name, S: string);
begin
  with TFileStream.Create(Name, fmCreate) do
  try
    if S <> '' then
      WriteBuffer(S[1], Length(S));
  finally
    Free;
  end;
end;

procedure TTestPasteData.FileContents;
var
  A, B: string;
begin
  A := GetTempDir + 'th_drop_ä€.bin';
  B := GetTempDir + 'th_drop_b.bin';
  WriteText(A, 'A'#0'A');
  WriteText(B, 'BB');
  try
    AssertEquals('first file', 'A'#0'A', Pasted(CF_HDROP, DropFiles([UTF8Decode(A), UTF8Decode(B)])));
    Load('0123');
    AssertTrue(Drop(CF_HDROP, DropFiles([UTF8Decode(B)]), 2, False));
    AssertEquals('01BB23', Content);
    WriteText(A, '');
    AssertEquals('empty file', '-', Pasted(CF_HDROP, DropFiles([UTF8Decode(A)])));
  finally
    SysUtils.DeleteFile(A);
    SysUtils.DeleteFile(B);
  end;
end;

procedure TTestPasteData.FileRefused;
var
  A: string;
  Lock: THandle;

  procedure Fails(const Msg, Name: string);
  begin
    Load('0123');
    try
      Paste(CF_HDROP, DropFiles([UTF8Decode(Name)]));
      Fail(Msg);
    except
      on E: EStreamError do
        AssertTrue(Msg + ': ' + E.Message, Pos(ExtractFileName(Name), E.Message) > 0);
    end;
    AssertEquals(Msg, '0123', Content);
    AssertFalse(Msg + ': undo', FEditor.CanUndo);
  end;

begin
  A := GetTempDir + 'th_drop_a.bin';
  SysUtils.DeleteFile(A);
  Fails('missing', A);
  Fails('folder', ExcludeTrailingPathDelimiter(GetTempDir));
  WriteText(A, 'abc');
  Lock := CreateFileW(PWideChar(UTF8Decode(A)), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);
  try
    AssertTrue(Lock <> INVALID_HANDLE_VALUE);
    Fails('locked', A);
  finally
    CloseHandle(Lock);
    SysUtils.DeleteFile(A);
  end;
  AssertEquals('no file', '-', Pasted(CF_HDROP, DropFiles([])));
  AssertEquals('no header', '-', Pasted(CF_HDROP, ''));
end;

// with the shift key the names are inserted, each with a zero byte
procedure TTestPasteData.FileNames;
var
  Long: string;
begin
  Load('0123');
  Long := 'C:\' + StringOfChar('x', 300) + '\ä.bin';
  AssertTrue(Drop(CF_HDROP, DropFiles(['C:\a.txt', UTF8Decode(Long)]), 1, True));
  AssertEquals('0C:\a.txt'#0 + Long + #0'123', Content);
  AssertEquals(DROPEFFECT_LINK, FEffect);
end;

// the last bytes are no whole unit, or half a character
procedure TTestPasteData.MoveOddEnd;

  procedure Check(const Msg, AData: string; AFrom, ACount: Integer; const AWant: string);
  begin
    Load(AData);
    FEditor.SelStart := AFrom;
    FEditor.SelEnd := AFrom + ACount - 1;
    AssertEquals(Msg + ', selected', ACount, FEditor.SelCount);
    MoveTo(0);
    AssertTrue(Msg, Content = AWant);
    FEditor.Undo;
    AssertTrue(Msg + ', undone', Content = AData);
  end;

begin
  FEditor.BytesPerUnit := 4;
  Check('units of 4', '0123456789', 4, 6, '4567890123');
  FEditor.Charset := csUtf16LE;
  Check('utf-16', 'a'#0'b'#0'c', 2, 3, 'b'#0'ca'#0);
end;

procedure TTestPasteData.MoveInside;
var
  Run, i, k, a, n, p, U: Integer;
  S, M: string;
  Steps: array[0..12] of string;
begin
  RandSeed := 99;
  for Run := 1 to 400 do
  begin
    FEditor.NoSizeChange := False;
    U := 1 + Ord(Run mod 4 = 0);
    FEditor.BytesPerUnit := U;
    FEditor.InsertMode := Run mod 3 <> 0;
    S := '';
    for i := 1 to U * (1 + Random(20)) do
      S := S + Chr(64 + i);
    Load(S);
    FEditor.NoSizeChange := Run mod 5 = 0;
    for i := 0 to High(Steps) - 1 do
    begin
      Steps[i] := S;
      a := Random(Length(S) div U) * U;
      n := (1 + Random((Length(S) - a) div U)) * U;
      p := Random(Length(S) div U + 1) * U;
      M := Format('run %d, step %d: %s, %d+%d to %d', [Run, i, S, a, n, p]);
      if Random(2) = 0 then
      begin
        FEditor.SelStart := a;
        FEditor.SelEnd := a + n - 1;
      end
      else
      begin
        FEditor.SelStart := a + n - 1;
        FEditor.SelEnd := a;
      end;
      MoveTo(p);
      if (p > a) and (p < a + n) then
        p := a;
      if p > a then
        Dec(p, n);
      M := M + ', got ' + Content;
      Insert(Copy(S, a + 1, n), S, Length(S) + 1);
      k := Length(S) - n;
      S := Copy(S, 1, a) + Copy(S, a + n + 1, k - a - n) + Copy(S, k + 1, n);
      S := Copy(S, 1, p) + Copy(S, k - n + 1, n) + Copy(S, p + 1, k - n - p);
      AssertEquals(M, S, Content);
      AssertEquals(M + ', selected', n, Integer(FEditor.SelCount));
      AssertEquals(M + ', selection', p, Integer(Min(FEditor.SelStart, FEditor.SelEnd)));
    end;
    Steps[High(Steps)] := S;
    for i := High(Steps) - 1 downto 0 do
    begin
      FEditor.Undo;
      AssertEquals(Format('run %d, undone to %d', [Run, i]), Steps[i], Content);
    end;
    AssertFalse('all undone', FEditor.CanUndo);
    for i := 1 to High(Steps) do
    begin
      FEditor.Redo;
      AssertEquals(Format('run %d, again %d', [Run, i]), Steps[i], Content);
    end;
  end;
end;

// a move can always be undone; later it leaves the undo storage as a whole
procedure TTestPasteData.MoveSmallUndo;
var
  S: string;
  Steps: array[0..30] of string;
  i, k, Limit: Integer;
  Partly: Boolean;
begin
  S := '';
  for i := 0 to 999 do
    S := S + Chr(48 + i mod 70);
  Partly := False;
  for Limit := 0 to 60 do
  begin
    FEditor.MaxUndo := 0;
    Load(S);
    FEditor.MaxUndo := 1 + Limit * 50;
    Steps[0] := S;
    for i := 1 to High(Steps) do
    begin
      if i mod 4 = 1 then
      begin
        FEditor.SelStart := 100;
        FEditor.SelEnd := 100 + 60 * (i mod 11);
        MoveTo(900);
        AssertEquals('one step', 'Data moved', TEditorAccess(FEditor).UndoStorage.Description);
        Steps[i] := Content;
        FEditor.Undo;
        AssertTrue(Format('limit %d, move %d undone', [Limit, i]), Content = Steps[i - 1]);
        FEditor.Redo;
      end
      else
        FEditor.InsertBuffer('abcdefgh', 1 + i mod 8, i * 3);
      Steps[i] := Content;
    end;
    k := High(Steps);
    while FEditor.CanUndo do
    begin
      FEditor.Undo;
      Dec(k);
      AssertTrue(Format('limit %d, back to %d', [Limit, k]), Content = Steps[k]);
    end;
    Partly := Partly or ((k > 0) and (k < High(Steps) - 1));
    AssertEquals('empty', 0, TEditorAccess(FEditor).UndoStorage.Count);
    while FEditor.CanRedo do
    begin
      FEditor.Redo;
      Inc(k);
      AssertTrue(Format('limit %d, again %d', [Limit, k]), Content = Steps[k]);
    end;
  end;
  AssertTrue('some steps dropped', Partly);
end;

{ "No editing": the answer is S_OK without an effect, else ole keeps the target }
// each bookmark stays at its byte, also when undone and done again
procedure TTestPasteData.MoveTakesBookmarks;
var
  Steps: array[0..8] of string;
  Marked: string;

  procedure SetMark(Index: Integer; APos: Int64);
  var
    M: TTHBookmark;
  begin
    M.mPosition := APos;
    M.mInCharField := False;
    if FEditor.Bookmark[Index].mPosition <> APos then
      FEditor.Bookmark[Index] := M;
  end;

  procedure Check(const Msg: string);
  var
    i: Integer;
    S: string;
  begin
    S := Content;
    for i := 0 to 9 do
      AssertEquals(Format('%s, bookmark %d in %s', [Msg, i, S]), Marked[i + 1],
        S[FEditor.Bookmark[i].mPosition + 1]);
  end;

var
  Run, i, a, b: Integer;
begin
  RandSeed := 4711;
  for Run := 1 to 400 do
  begin
    Load('0123456789ABCDEFGHIJ');
    SetLength(Marked, 10);
    for i := 0 to 9 do
    begin
      a := Random(20);
      SetMark(i, a);
      Marked[i + 1] := Content[a + 1];
    end;
    Steps[0] := Content;
    for i := 1 to High(Steps) do
    begin
      a := Random(20);
      b := a + Random(20 - a);
      if Random(2) = 0 then
      begin
        FEditor.SelStart := a;
        FEditor.SelEnd := b;
      end
      else
      begin
        FEditor.SelStart := b;
        FEditor.SelEnd := a;
      end;
      MoveTo(Random(21));
      Steps[i] := Content;
      Check(Format('run %d, step %d', [Run, i]));
    end;
    // set after the moves: goes back with its byte
    SetMark(3, 7);
    Marked[4] := Content[8];
    for i := High(Steps) - 1 downto 0 do
    begin
      FEditor.Undo;
      AssertEquals(Steps[i], Content);
      Check(Format('run %d, undone to %d', [Run, i]));
    end;
    for i := 1 to High(Steps) do
    begin
      FEditor.Redo;
      Check(Format('run %d, again %d', [Run, i]));
    end;
  end;
end;

function Always: Boolean;
begin
  Result := True;
end;

procedure TTestPasteData.DragRefused;
var
  T: TTHDropTarget;
  Target: IDropTarget;
  Data: IDataObject;
  Effect: DWORD;
  Old: function: Boolean;
begin
  Old := DataDragLocked;
  Load('0123456789');
  Data := TOneFormat.Create(CF_TEXT, 'ab'#0);
  T := TTHDropTarget.Create(FEditor);
  Target := T;
  try
    FEditor.ReadOnlyView := True;
    Effect := DROPEFFECT_COPY;
    AssertEquals('enter', S_OK, Target.DragEnter(Data, 0, Classes.Point(0, 0), Effect));
    AssertEquals('enter, effect', DROPEFFECT_NONE, Effect);
    Effect := DROPEFFECT_COPY;
    AssertEquals('over', S_OK, Target.DragOver(0, Classes.Point(0, 0), Effect));
    AssertEquals('over, effect', DROPEFFECT_NONE, Effect);
    Effect := DROPEFFECT_COPY;
    AssertEquals('drop', S_OK, Target.Drop(Data, 0, Classes.Point(0, 0), Effect));
    AssertEquals('drop, effect', DROPEFFECT_NONE, Effect);
    AssertEquals('data', '0123456789', Content);
    // editable again: the refusal is not kept
    FEditor.ReadOnlyView := False;
    Effect := DROPEFFECT_COPY;
    AssertEquals('enter again', S_OK, Target.DragEnter(Data, 0, Classes.Point(0, 0), Effect));
    AssertEquals('enter again, effect', DROPEFFECT_COPY, Effect);
    Effect := DROPEFFECT_COPY;
    AssertEquals('over again', S_OK, Target.DragOver(0, Classes.Point(0, 0), Effect));
    AssertEquals('over again, effect', DROPEFFECT_COPY, Effect);
    Target.DragLeave;
    // while a macro is recorded
    DataDragLocked := Always;
    Effect := DROPEFFECT_COPY;
    AssertEquals('locked, enter', S_OK, Target.DragEnter(Data, 0, Classes.Point(0, 0), Effect));
    AssertEquals('locked, enter, effect', DROPEFFECT_NONE, Effect);
    Effect := DROPEFFECT_COPY;
    AssertEquals('locked, over', S_OK, Target.DragOver(0, Classes.Point(0, 0), Effect));
    AssertEquals('locked, over, effect', DROPEFFECT_NONE, Effect);
    Effect := DROPEFFECT_COPY;
    AssertEquals('locked, drop', S_OK, Target.Drop(Data, 0, Classes.Point(0, 0), Effect));
    AssertEquals('locked, data', '0123456789', Content);
  finally
    DataDragLocked := Old;
    T.Detach;
  end;
end;

{ the target ole knows is still referenced when the editor goes }
procedure TTestPasteData.TargetOutlivesEditor;
var
  E: TTHHexEditorEx;
  Target: IDropTarget;
  Effect: DWORD;
begin
  E := TTHHexEditorEx.Create(nil);
  try
    E.Parent := FForm;
    E.HandleNeeded;
    E.OleDragDrop := True;
    // where RegisterDragDrop keeps it
    Target := IDropTarget(Pointer(GetPropW(E.Handle, 'OleDropTargetInterface')));
    AssertTrue('registered', Target <> nil);
  finally
    E.Free;
  end;
  Effect := DROPEFFECT_COPY;
  AssertEquals('enter', S_OK, Target.DragEnter(nil, 0, Classes.Point(0, 0), Effect));
  AssertEquals('effect', DROPEFFECT_NONE, Effect);
  AssertEquals('leave', S_OK, Target.DragLeave);
  Target := nil;
end;

initialization
  RegisterTest(TTestPasteData);
end.
