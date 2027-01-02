(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the hex editor without a window: data, selection, delete, undo and redo }
unit tcEditor;

{$mode delphi}

interface

uses
  SysUtils, Classes, Math, Controls, Forms, Windows, Messages, LMessages, fpcunit, testregistry,
  THHexEditor, THHexEditorEx, THCharsets;

type
  TTestEditor = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    function Content: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure BookmarksAsText;
    procedure TopPosition;
    procedure Load;
    procedure DeleteAndUndo;
    procedure InsertAndUndo;
    procedure ReplaceAndRedo;
    procedure SaveReplacesSafely;
    procedure SelectOneByte;
    procedure LongUndoDescription;
    procedure PasteDamagedClipboard;
    procedure TabSwitchesTheColumn;
    procedure CursorMovesAlone;
    procedure TabInEmptyFile;
    procedure Nibbles;
    procedure DragBelowTheLastRow;
    procedure DragRightOfTheLastColumn;
    procedure DragBeyondTheEdge;
  end;

  // typing and clicking; the form is wide enough for 128 bytes in a row
  TInputEditor = class(TTHHexEditorEx)
  public
    // the form is not shown: a click must not set the focus
    function CanFocus: Boolean; override;
    procedure TypeLetter(AChar: WideChar);
    procedure SendMouse(AMsg: Cardinal; AKeys: WPARAM; X, Y: Integer);
    property MouseUpCanResetSel;
    property RulerString;
    property RulerCharString;
  end;

  TTestEditorInput = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TInputEditor;
    function Content: string;
    procedure LoadText(const S: string);
    procedure ClickInSelection(AMove: Integer);
    procedure ClickRightHalf(ABytesPerRow: Integer; AChars: Boolean);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure RowLengthKeepsTheEnd;
    procedure RowLengthNoData;
    procedure ShorterDataOverwrite;
    procedure ClickInSelectionWithoutMove;
    procedure ClickInSelectionWithSmallMove;
    procedure ClickBehindLastCharNarrow;
    procedure ClickBehindLastCharWide;
    procedure ClickBehindLastHexWide;
    procedure WheelUtf16;
    procedure RulerCoversTheRow;
  end;

implementation

const
  DATA = '0123456789ABCDEF';

function TTestEditor.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestEditor.SetUp;
var
  m: TStringStream;
begin
  // the editor needs a parent window; the form is never shown
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
  m := TStringStream.Create(DATA);
  try
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
end;

procedure TTestEditor.TearDown;
begin
  FEditor := nil;
  FreeAndNil(FForm);
end;

procedure TTestEditor.Load;
begin
  AssertEquals('size', 16, FEditor.DataSize);
  AssertEquals('content', DATA, Content);
  AssertFalse('nothing to undo', FEditor.CanUndo);
end;

procedure TTestEditor.DeleteAndUndo;
begin
  FEditor.SelStart := 4;
  FEditor.SelCount := 4;
  AssertEquals('selection', 4, FEditor.SelCount);
  FEditor.DeleteSelection;
  AssertEquals('deleted', '012389ABCDEF', Content);
  AssertTrue('can undo', FEditor.CanUndo);
  FEditor.Undo;
  AssertEquals('undone', DATA, Content);
end;

procedure TTestEditor.InsertAndUndo;
const
  INS = 'xyz';
begin
  FEditor.InsertBuffer(PChar(INS), 3, 2, '', False);
  AssertEquals('inserted', '01xyz23456789ABCDEF', Content);
  FEditor.Undo;
  AssertEquals('undone', DATA, Content);
end;

procedure TTestEditor.ReplaceAndRedo;
const
  W = 'ab';
begin
  // WriteBuffer writes raw without undo
  FEditor.WriteBuffer(PChar(W)^, 0, 2);
  AssertEquals('raw write', 'ab23456789ABCDEF', Content);
  AssertFalse('raw write: no undo', FEditor.CanUndo);
  // ReplaceSelection is the way with undo
  FEditor.SelStart := 14;
  FEditor.SelCount := 2;
  FEditor.ReplaceSelection(PChar(W), 2);
  AssertEquals('replaced', 'ab23456789ABCDab', Content);
  FEditor.Undo;
  AssertEquals('undone', 'ab23456789ABCDEF', Content);
  FEditor.Redo;
  AssertEquals('redone', 'ab23456789ABCDab', Content);
end;

function FileText(const F: string): string;
begin
  with TStringList.Create do
  try
    LoadFromFile(F);
    Result := Text;
  finally
    Free;
  end;
end;

procedure TTestEditor.SaveReplacesSafely;
var
  Dir, F, F2: string;
  SR: TSearchRec;
  n: Integer;
begin
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'th_save_test\';
  ForceDirectories(Dir);
  F := Dir + 'Жук_äö.bin';
  SysUtils.DeleteFile(F);
  SysUtils.DeleteFile(F + '.bak');
  // a new file
  FEditor.SaveToFile(F);
  AssertEquals('new file', DATA, Trim(FileText(F)));
  // load it, change it, save over it: the old one becomes the backup
  FEditor.LoadFromFile(F);
  FEditor.CreateBackup := True;
  FEditor.BackupExtension := '.bak';
  FEditor.SelStart := 0;
  FEditor.SelCount := 4;
  FEditor.DeleteSelection;
  FEditor.Save;
  AssertEquals('saved', Copy(DATA, 5, MaxInt), Trim(FileText(F)));
  AssertEquals('backup', DATA, Trim(FileText(F + '.bak')));
  // save as over another existing file without changes: it gets a backup too
  // (menu and mcp the same way)
  F2 := Dir + 'other.bin';
  SysUtils.DeleteFile(F2 + '.bak');
  with TStringList.Create do
  try
    Text := 'other';
    SaveToFile(F2);
  finally
    Free;
  end;
  AssertFalse('unmodified', FEditor.Modified);
  FEditor.SaveToFile(F2);
  AssertEquals('other saved', Copy(DATA, 5, MaxInt), Trim(FileText(F2)));
  AssertEquals('other backup', 'other', Trim(FileText(F2 + '.bak')));
  SysUtils.DeleteFile(F2);
  SysUtils.DeleteFile(F2 + '.bak');
  // no temporary file is left
  n := 0;
  if FindFirst(Dir + '*.thtmp', faAnyFile, SR) = 0 then
  begin
    repeat
      Inc(n);
    until FindNext(SR) <> 0;
    SysUtils.FindClose(SR);
  end;
  AssertEquals('temporary files left', 0, n);
  SysUtils.DeleteFile(F);
  SysUtils.DeleteFile(F + '.bak');
  RemoveDir(Dir);
end;

procedure TTestEditor.LongUndoDescription;
var
  D, Got: string;
  i: Integer;
begin
  // a combined undo step keeps its description in 255 bytes: not cut within
  // an utf-8 character
  D := '';
  for i := 1 to 200 do
    D := D + #$C3#$A4; // ä, 400 bytes
  FEditor.InsertBuffer(PChar('x'), 1, 0, '', False);
  FEditor.InsertBuffer(PChar('y'), 1, 0, '', False);
  FEditor.CombineUndo(2, D);
  // a further step and its undo read the combined description back
  FEditor.InsertBuffer(PChar('z'), 1, 0, '', False);
  FEditor.Undo;
  Got := FEditor.UndoDescription;
  AssertTrue('not longer than 255 bytes', Length(Got) <= 255);
  AssertTrue('not empty', Length(Got) >= 254);
  AssertEquals('whole characters', 0, Length(Got) mod 2);
  AssertEquals('prefix', Copy(D, 1, Length(Got)), Got);
end;

procedure TTestEditor.SelectOneByte;
begin
  // as the mcp tool select does it
  FEditor.SelStart := 4;
  FEditor.SelCount := 1;
  AssertEquals('count', 1, FEditor.SelCount);
  AssertEquals('start', 4, FEditor.SelStart);
end;

procedure TTestEditor.PasteDamagedClipboard;
type
  TRec = packed record
    Signature, Version: DWORD;
    Size: Integer;
    Data: array[0..3] of Char;
  end;
var
  h: HGLOBAL;
  p: ^TRec;
  cf: UINT;
  i: Integer;
begin
  // a record of another program that says 2 GB but holds 4 bytes
  cf := RegisterClipboardFormat('TMPHexeditorEx Clipboard Format');
  h := GlobalAlloc(GMEM_MOVEABLE, SizeOf(TRec));
  p := GlobalLock(h);
  p^.Signature := $4854504D;
  p^.Version := $00010001;
  p^.Size := $7FFFFFF0;
  p^.Data := 'abcd';
  GlobalUnlock(h);
  AssertTrue('open clipboard', OpenClipboard(0));
  try
    EmptyClipboard;
    SetClipboardData(cf, h);
  finally
    CloseClipboard;
  end;
  ClipFormatNoDialog := True;
  FEditor.SelStart := 0;
  try
    FEditor.CBPaste;
  except
    // refusing it is fine, reading past the memory is not
  end;
  AssertEquals('nothing pasted', DATA, Content);
  // the same record with the right size is pasted
  h := GlobalAlloc(GMEM_MOVEABLE, SizeOf(TRec));
  p := GlobalLock(h);
  p^.Signature := $4854504D;
  p^.Version := $00010001;
  p^.Size := 4;
  p^.Data := 'abcd';
  GlobalUnlock(h);
  AssertTrue('open clipboard', OpenClipboard(0));
  try
    EmptyClipboard;
    SetClipboardData(cf, h);
  finally
    CloseClipboard;
  end;
  // another program (clipboard history, a remote session) may hold the
  // clipboard for a moment after the change: try a few times
  for i := 1 to 10 do
  begin
    FEditor.SelStart := 0;
    FEditor.CBPaste;
    if Pos('abcd', Content) > 0 then
      Break;
    Sleep(50);
  end;
  AssertTrue('pasted: ' + Content, Pos('abcd', Content) > 0);
  if OpenClipboard(0) then
  begin
    EmptyClipboard;
    CloseClipboard;
  end;
end;

// as in the dialog of the highlighter: insert mode, behind the last byte
procedure TTestEditor.TabSwitchesTheColumn;
var
  N: Integer;
  InChars: Boolean;
begin
  FEditor.BytesPerRow := 8;
  FEditor.InsertMode := True;
  for N in [0, 1, 7, 8, 16] do
  begin
    FEditor.DataSize := 0;
    if N > 0 then
      FEditor.AppendBuffer(PChar(DATA), N);
    FEditor.SeekToEOF;
    InChars := FEditor.IsCharFieldCol[FEditor.Col];
    FEditor.Perform(CN_KEYDOWN, VK_TAB, 0);
    AssertEquals(Format('%d bytes', [N]), not InChars,
      FEditor.IsCharFieldCol[FEditor.Col]);
    FEditor.Perform(CN_KEYDOWN, VK_TAB, 0);
    AssertEquals(Format('%d bytes, back', [N]), InChars,
      FEditor.IsCharFieldCol[FEditor.Col]);
  end;
end;

// a nibble is one digit of the data
procedure TTestEditor.Nibbles;
const
  DIGITS = 'ABCDEF123456';
var
  Size, Pos: Integer;
  High: Boolean;
  Want: string;

  procedure Fill;
  var
    i: Integer;
  begin
    FEditor.DataSize := Size;
    for i := 0 to Size - 1 do
      FEditor.Data[i] := StrToInt('$' + Copy(DIGITS, i * 2 + 1, 2));
  end;

  function Hex: string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to FEditor.DataSize - 1 do
      Result := Result + IntToHex(FEditor.Data[i], 2);
  end;

begin
  for Size := 1 to 6 do
    for Pos := 0 to Size - 1 do
      for High := False to True do
      begin
        Fill;
        AssertTrue(FEditor.DeleteNibble(Pos, High));
        Want := Copy(DIGITS, 1, Size * 2);
        Delete(Want, Pos * 2 + 2 - Ord(High), 1);
        AssertEquals(Format('delete %d of %d, high %d', [Pos, Size, Ord(High)]),
          Want + '0', Hex);
        Fill;
        AssertTrue(FEditor.InsertNibble(Pos, High));
        Want := Copy(DIGITS, 1, Size * 2);
        Insert('0', Want, Pos * 2 + 2 - Ord(High));
        AssertEquals(Format('insert %d of %d, high %d', [Pos, Size, Ord(High)]),
          Want + '0', Hex);
      end;
end;

procedure TTestEditor.TabInEmptyFile;
var
  Msg: TWMChar;
begin
  FEditor.DataSize := 0;
  FEditor.InsertMode := True;
  FEditor.Perform(CN_KEYDOWN, VK_TAB, 0);
  AssertTrue('column', FEditor.IsCharFieldCol[FEditor.Col]);
  AssertTrue('InCharField', FEditor.InCharField);
  FillChar(Msg, SizeOf(Msg), 0);
  Msg.Msg := WM_CHAR;
  Msg.CharCode := Ord('x');
  FEditor.TypeChar(Msg);
  AssertEquals('x', Content);
  FEditor.DataSize := 0;
  FEditor.InCharField := False;
  AssertFalse('back', FEditor.InCharField);
  FEditor.InCharField := True;
  AssertTrue('set', FEditor.InCharField);
end;

procedure TTestEditor.CursorMovesAlone;

  procedure Check(const What: string; Cursor, Start, Count: Int64);
  begin
    AssertEquals(What + ': cursor', Cursor, FEditor.CursorPosOrEnd);
    AssertEquals(What + ': count', Count, FEditor.SelCount);
    if Count > 0 then
      AssertEquals(What + ': start', Start, Min(FEditor.SelStart, FEditor.SelEnd));
  end;

var
  Size: Int64;
begin
  FEditor.InsertMode := True;
  Size := FEditor.DataSize;
  FEditor.SelStart := 2;
  FEditor.SelEnd := 4;
  Check('selected', 2, 2, 3);
  FEditor.MoveCursorTo(5);
  Check('moved', 5, 2, 3);
  FEditor.MoveCursorTo(Size);
  Check('behind the end', Size, 2, 3);
  FEditor.SelStart := 1;
  FEditor.MoveCursorTo(3);
  Check('no selection', 3, 0, 0);
  FEditor.InsertMode := False;
  FEditor.MoveCursorTo(Size);
  Check('typing over: on the last byte', Size - 1, 0, 0);
  try
    FEditor.MoveCursorTo(Size + 1);
    Fail('outside');
  except
    on ETHHexEditor do ;
  end;
end;

procedure TTestEditor.BookmarksAsText;
var
  BM: TTHBookmark;
  S: string;
begin
  FEditor.DataSize := 100;
  AssertEquals('none', '', FEditor.BookMarksAsString);
  BM.mPosition := 10;
  BM.mInCharField := True;
  FEditor.Bookmark[3] := BM;
  S := FEditor.BookMarksAsString;
  AssertEquals('text', '3:10c', S);
  FEditor.BookMarksAsString := '';
  AssertEquals(-1, FEditor.Bookmark[3].mPosition);
  FEditor.BookMarksAsString := S;
  AssertEquals(10, FEditor.Bookmark[3].mPosition);
  AssertTrue(FEditor.Bookmark[3].mInCharField);
  AssertEquals(-1, FEditor.Bookmark[2].mPosition);
  // the form of older versions
  FEditor.BookMarksAsString := '$' + StringOfChar(#1, 80);
  AssertEquals('', FEditor.BookMarksAsString);
  AssertTrue('two', FEditor.TryBookmarks('7:99, 0:0C'));
  AssertEquals('two', '0:0c,7:99', FEditor.BookMarksAsString);
  // the same once more keeps them
  AssertTrue('again', FEditor.TryBookmarks('0:0c,7:99'));
  AssertEquals('again', '0:0c,7:99', FEditor.BookMarksAsString);
  for S in TStringArray.Create('x', '1', '10:5', '1:', '1:c', '1:-5', '1:5,', '1:5x', ':5') do
  begin
    AssertFalse(S, FEditor.TryBookmarks(S));
    AssertEquals(S + ' changes nothing', '0:0c,7:99', FEditor.BookMarksAsString);
  end;
end;

procedure TTestEditor.TopPosition;
var
  Bottom: Int64;
begin
  FForm.SetBounds(0, 0, 600, 300);
  FEditor.SetBounds(0, 0, 580, 260);
  FEditor.HandleNeeded;
  FEditor.BytesPerRow := 16;
  FEditor.DataSize := 16 * 1000;
  FEditor.Seek(5, soFromBeginning);
  FEditor.SetTopPosition(16 * 100 + 7);
  AssertEquals('row of the byte', 16 * 100, FEditor.GetTopPosition);
  AssertEquals('cursor stays', 5, FEditor.GetCursorPos);
  FEditor.SetTopPosition(MaxInt);
  Bottom := FEditor.GetTopPosition;
  AssertTrue('last rows', (Bottom > 16 * 900) and (Bottom < 16 * 1000));
  FEditor.SetTopPosition(High(Int64));
  AssertEquals('far behind', Bottom, FEditor.GetTopPosition);
  FEditor.SetTopPosition(-1);
  AssertEquals('start', 0, FEditor.GetTopPosition);
end;

type
  TDragEditor = class(TTHHexEditor)
  private
    FMouse: TPoint;
  protected
    // not the real mouse: it may move, and a hidden desktop has none
    function GetMouse(out P: TPoint): Boolean; override;
  public
    // the form is not shown: a click must not set the focus
    function CanFocus: Boolean; override;
    // drags from the second visible row to a point and lets the timer run there
    procedure DragTo(X, Y: Integer);
  end;

function TDragEditor.CanFocus: Boolean;
begin
  Result := False;
end;

function TDragEditor.GetMouse(out P: TPoint): Boolean;
begin
  P := FMouse;
  Result := True;
end;

procedure TDragEditor.DragTo(X, Y: Integer);
var
  LCell: TRect;
  i: Integer;
begin
  LCell := CellRect(8, TopRow + 1);
  FMouse := Classes.Point(X, Y);
  SendMessage(Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(LCell.Left + 1, LCell.Top + 1));
  SendMessage(Handle, WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(X, Y));
  for i := 1 to 100 do
    SendMessage(Handle, WM_TIMER, 1, 0);
  SendMessage(Handle, WM_LBUTTONUP, 0, MakeLParam(X, Y));
end;

function NewDragEditor(AForm: TForm; ASize: Integer): TDragEditor;
var
  m: TStringStream;
begin
  AForm.SetBounds(0, 0, 1700, 400);
  Result := TDragEditor.Create(AForm);
  Result.Parent := AForm;
  Result.SetBounds(0, 0, 1600, 200);
  m := TStringStream.Create(StringOfChar('A', ASize));
  try
    Result.LoadFromStream(m);
  finally
    m.Free;
  end;
  Result.HandleNeeded;
end;

procedure TTestEditor.DragBelowTheLastRow;
const
  SIZES: array[0..1] of Integer = (40, 1000);
var
  E: TDragEditor;
  i, LBelow: Integer;
begin
  for i := Low(SIZES) to High(SIZES) do
    for LBelow := 0 to 4 do
    begin
      E := NewDragEditor(FForm, SIZES[i]);
      try
        E.DragTo(E.CellRect(8, E.TopRow + 1).Left + 1, E.ClientHeight + 3 + LBelow * 20);
        AssertEquals(Format('last row, %d bytes, step %d', [SIZES[i], LBelow]), (SIZES[i] - 1) div 16,
          E.SelEnd div 16);
      finally
        E.Free;
      end;
    end;
end;

procedure TTestEditor.DragRightOfTheLastColumn;
var
  E: TDragEditor;
begin
  E := NewDragEditor(FForm, 1000);
  try
    E.DragTo(E.ClientWidth + 30, E.CellRect(8, E.TopRow + 1).Top + 1);
    AssertEquals('end of the row', 31, E.SelEnd);
  finally
    E.Free;
  end;
end;

{ the same, from a cell to a point, without the timer if it is a quick move }
function SelectedBy(E: TDragEditor; AFrom, X, Y: Integer; AChars, AShift, AQuick: Boolean): string;
var
  LKeys: WPARAM;
  LCell: TRect;
  i: Integer;
begin
  LKeys := MK_LBUTTON;
  if AShift then
    LKeys := LKeys or MK_SHIFT;
  with E.GetCursorAtPos(AFrom, AChars) do
    LCell := E.CellRect(X, Y);
  E.FMouse := Classes.Point(X, Y);
  SendMessage(E.Handle, WM_LBUTTONDOWN, LKeys, MakeLParam(LCell.Left + 1, LCell.Top + 1));
  SendMessage(E.Handle, WM_MOUSEMOVE, LKeys, MakeLParam(Word(X), Word(Y)));
  if not AQuick then
    for i := 1 to 100 do
      SendMessage(E.Handle, WM_TIMER, 1, 0);
  SendMessage(E.Handle, WM_LBUTTONUP, LKeys and not MK_LBUTTON, MakeLParam(Word(X), Word(Y)));
  Result := Format('%d-%d', [Min(E.SelStart, E.SelEnd), Max(E.SelStart, E.SelEnd)]);
end;

{ beyond the edge of the data: below and above to the end and the start, beside
  the columns to the end and the start of the row }
procedure TTestEditor.DragBeyondTheEdge;
var
  E: TDragEditor;
  LInsert, LChars, LShift, LQuick: Boolean;
  LWhat: string;

  procedure Drag(const AMsg: string; ASize, AUnit, AFrom, X, Y: Integer; const AWant: string);
  begin
    E := NewDragEditor(FForm, ASize);
    try
      E.InsertMode := LInsert;
      E.BytesPerUnit := AUnit;
      AssertEquals(AMsg + LWhat, AWant, SelectedBy(E, AFrom, X, Y, LChars, LShift, LQuick));
    finally
      E.Free;
    end;
  end;

var
  LRow2, LRight, LMid: Integer;
  LFromEnd: string;
begin
  E := NewDragEditor(FForm, 60);
  try
    LRow2 := E.CellRect(8, 3).Top + 1; // bytes 16 to 31
    AssertEquals('second row', 1, E.GetPosAtCursor(8, 3) div 16);
    LRight := E.CellRect(E.ColCount - 1, 2).Right + 20;
    LMid := E.CellRect(8, 2).Left + 1;
  finally
    E.Free;
  end;
  for LInsert := False to True do
    for LChars := False to True do
      for LShift := False to True do
        for LQuick := False to True do
        begin
          LWhat := Format(' (insert %d, characters %d, shift %d, quick %d)',
            [Ord(LInsert), Ord(LChars), Ord(LShift), Ord(LQuick)]);
          Drag('below, last row not full', 60, 1, 0, LMid, 180, '0-59');
          Drag('below, last row full', 64, 1, 0, LMid, 180, '0-63');
          Drag('below, part of a unit', 62, 4, 0, LMid, 180, '0-61');
          Drag('right of the row', 60, 1, 16, LRight, LRow2, '16-31');
          Drag('right, from the row above', 60, 1, 3, LRight, LRow2, '3-31');
          Drag('right, last row', 20, 1, 16, LRight, LRow2, '16-19');
          // without insert mode the byte below the cursor is selected, too
          if LInsert then
            LFromEnd := '39'
          else
            LFromEnd := '40';
          Drag('above', 60, 1, 40, LMid, -5, '0-' + LFromEnd);
          Drag('left of the row', 60, 1, 40, -3, LRow2, '16-' + LFromEnd);
        end;
end;

{ TTestEditorInput }

function TInputEditor.CanFocus: Boolean;
begin
  Result := False;
end;

procedure TInputEditor.TypeLetter(AChar: WideChar);
var
  Msg: TWMChar;
begin
  FillChar(Msg, SizeOf(Msg), 0);
  Msg.Msg := WM_CHAR;
  Msg.CharCode := Ord(AChar);
  TypeChar(Msg);
end;

procedure TInputEditor.SendMouse(AMsg: Cardinal; AKeys: WPARAM; X, Y: Integer);
var
  M, P: TPoint;
  R: TRect;
  F: HWND;
begin
  // the editor asks for the real mouse: the hidden form moves to it instead
  F := GetParentForm(Self).Handle;
  Windows.GetCursorPos(M);
  P := Classes.Point(X, Y);
  Windows.ClientToScreen(Handle, P);
  GetWindowRect(F, R);
  SetWindowPos(F, 0, R.Left + M.X - P.X, R.Top + M.Y - P.Y, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
  SendMessage(Handle, AMsg, AKeys, MakeLParam(X, Y));
end;

procedure TTestEditorInput.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 4700, 500);
  FEditor := TInputEditor.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.SetBounds(0, 0, 4600, 400);
  FEditor.InsertMode := True;
end;

procedure TTestEditorInput.TearDown;
begin
  FEditor := nil;
  FreeAndNil(FForm);
end;

function TTestEditorInput.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestEditorInput.LoadText(const S: string);
var
  m: TStringStream;
begin
  m := TStringStream.Create(S);
  try
    FEditor.LoadFromStream(m);
  finally
    m.Free;
  end;
  FEditor.HandleNeeded;
end;

procedure TTestEditorInput.RowLengthKeepsTheEnd;
begin
  LoadText('0123456789');
  FEditor.InCharField := True;
  FEditor.SeekToEOF;
  // GetCursorPos ends at the last byte: what is typed shows the place
  FEditor.TypeLetter('a');
  AssertEquals('typed behind the last byte', '0123456789a', Content);
  FEditor.BytesPerRow := 8;
  FEditor.TypeLetter('x');
  AssertEquals('still behind the last byte', '0123456789ax', Content);
end;

procedure TTestEditorInput.RowLengthNoData;
begin
  LoadText('');
  FEditor.BytesPerRow := 8;
  AssertEquals('cursor', 0, FEditor.GetCursorPos);
  AssertTrue('row', FEditor.Row >= 0);
  FEditor.InCharField := True;
  FEditor.TypeLetter('x');
  AssertEquals('x', Content);
end;

procedure TTestEditorInput.ShorterDataOverwrite;
begin
  LoadText('0123456789');
  FEditor.InsertMode := False;
  FEditor.InCharField := True;
  FEditor.SelStart := 9;
  AssertEquals('on the last byte', 9, FEditor.GetCursorPos);
  FEditor.DataSize := 9;
  FEditor.TypeLetter('x');
  AssertEquals('typed on the last byte', '01234567x', Content);
end;

procedure TTestEditorInput.ClickInSelection(AMove: Integer);
var
  R: TRect;
  C: TGridCoord;
begin
  LoadText(StringOfChar('A', 64));
  FEditor.InsertMode := False;
  FEditor.SelStart := 2;
  FEditor.SelEnd := 12;
  AssertEquals('selected', 11, FEditor.SelCount);
  C := FEditor.GetCursorAtPos(6, False);
  R := FEditor.CellRect(C.X, C.Y);
  // the editor asks for the place of the last mouse message
  FEditor.SendMouse(WM_MOUSEMOVE, 0, R.Left + 2, R.Top + 3);
  FEditor.SendMouse(WM_LBUTTONDOWN, MK_LBUTTON, R.Left + 2, R.Top + 3);
  AssertTrue('pressed inside the selection', FEditor.MouseUpCanResetSel);
  if AMove <> 0 then
    FEditor.SendMouse(WM_MOUSEMOVE, MK_LBUTTON, R.Left + 2 + AMove, R.Top + 3);
  FEditor.SendMouse(WM_LBUTTONUP, 0, R.Left + 2 + AMove, R.Top + 3);
  AssertEquals('selection gone', 0, FEditor.SelCount);
  AssertEquals('cursor at the click', 6, FEditor.GetCursorPos);
end;

// the same without a move works: what the test compares with
procedure TTestEditorInput.ClickInSelectionWithoutMove;
begin
  ClickInSelection(0);
end;

procedure TTestEditorInput.ClickInSelectionWithSmallMove;
begin
  ClickInSelection(1);
end;

{ a click on the right half of the last character of a row goes to the start of
  the next one }
procedure TTestEditorInput.ClickRightHalf(ABytesPerRow: Integer; AChars: Boolean);
var
  R: TRect;
  C, N, P: TGridCoord;
  X, Y: Integer;
begin
  LoadText(StringOfChar('A', ABytesPerRow * 4));
  FEditor.BytesPerRow := ABytesPerRow;
  AssertEquals('bytes per row', ABytesPerRow, FEditor.BytesPerRow);
  C := FEditor.GetCursorAtPos(ABytesPerRow - 1, AChars);
  if not AChars then
    Inc(C.X); // the second digit
  R := FEditor.CellRect(C.X, C.Y);
  AssertTrue('the cell is visible', (R.Right > R.Left) and (R.Right < FEditor.ClientWidth));
  // the place where a click there is taken
  X := R.Right - 2;
  Y := R.Top + 3;
  P := FEditor.CheckMouseCoord(X, Y);
  N := FEditor.GetCursorAtPos(ABytesPerRow, AChars);
  AssertEquals('next row', N.Y, P.Y);
  AssertEquals('first column of it', N.X, P.X);
end;

// 16 bytes work: what the test compares with
procedure TTestEditorInput.ClickBehindLastCharNarrow;
begin
  ClickRightHalf(16, True);
  ClickRightHalf(16, False);
end;

procedure TTestEditorInput.ClickBehindLastCharWide;
begin
  ClickRightHalf(128, True);
end;

procedure TTestEditorInput.ClickBehindLastHexWide;
begin
  ClickRightHalf(128, False);
end;

procedure TTestEditorInput.WheelUtf16;
begin
  LoadText(StringOfChar('A', 64));
  FEditor.BytesPerRow := 16;
  FEditor.ZoomOnWheel := True;
  FEditor.Charset := csUtf16LE;
  FEditor.DoMouseWheelUp([ssCtrl], Classes.Point(0, 0));
  AssertEquals('wider', 18, FEditor.BytesPerRow);
  FEditor.DoMouseWheelDown([ssCtrl], Classes.Point(0, 0));
  AssertEquals('as before', 16, FEditor.BytesPerRow);
end;

{ the ruler has a character for every column, whatever was set last }
procedure TTestEditorInput.RulerCoversTheRow;
const
  ROWS: array[0..4] of Integer = (4, 6, 10, 16, 2);
  UNITS: array[0..3] of Integer = (1, 2, 4, 8);

  procedure Look(const AWhat: string);
  var
    Chars: Integer;
  begin
    Chars := FEditor.BytesPerRow;
    if FEditor.Charset.Wide then
      Chars := Chars div 2;
    with FEditor do
      if (Length(RulerString) < 2 * BytesPerRow) or (Length(RulerCharString) < Chars) then
        Fail(Format('%s: %d bytes in a row, %d in a unit: %d and %d characters',
          [AWhat, BytesPerRow, BytesPerUnit, Length(RulerString), Length(RulerCharString)]));
  end;

var
  r, u: Integer;
  Wide: Boolean;
begin
  LoadText(DATA);
  for Wide := False to True do
  begin
    if Wide then
      FEditor.Charset := csUtf16LE
    else
      FEditor.Charset := csAnsi;
    Look('charset');
    for u in UNITS do
    begin
      if Wide and (u <> 2) then
        Continue;
      FEditor.BytesPerUnit := u;
      Look('unit');
      for r in ROWS do
      begin
        FEditor.BytesPerRow := r;
        Look('row');
        FEditor.RulerBytesPerUnit := 8;
        Look('ruler unit');
        FEditor.RulerBytesPerUnit := -1;
        Look('ruler unit as the unit');
      end;
    end;
  end;
end;

initialization
  RegisterTest(TTestEditor);
  RegisterTest(TTestEditorInput);
end.
