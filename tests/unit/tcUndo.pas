(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the limits of the undo storage: MaxUndo drops the oldest steps,
  0 keeps all, a single step larger than the limit stays undoable; with
  TH_UndoAfterSave the steps survive saving and undo marks the data as
  modified again. big steps go through the same paths as steps
  over 2 GB: the records are copied with Move and sized with Int64, here with
  some MB instead of GB. the editor is not shown }
unit tcUndo;

{$mode delphi}

interface

uses
  Windows, LMessages, SysUtils, Classes, Math, Forms, fpcunit, testregistry, THHexEditor, THCharsets, THHexEditorEx;

type
  { the undo storage is protected: the test reads its count and size. TypeByte
    changes a byte as the keyboard does }
  TUndoTestEditor = class(TTHHexEditorEx)
  public
    procedure TypeByte(APos: Int64; AValue: Byte);
    procedure TypeLetter(AChar: WideChar);
    property UndoStorage;
  end;

  TTestUndo = class(TTestCase)
  private
    // the bookmarks 0 to 9, not set: -
    function Marks: string;
    procedure SetMarks(const Positions: array of Integer);
  private
    FForm: TForm;
    FEditor: TUndoTestEditor;
    function Content: string;
    procedure LoadText(const S: string);
    function UndoAll: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure MaxUndoDropsOldest;
    procedure MaxUndoZeroKeepsAll;
    procedure SingleStepLargerThanMaxUndo;
    procedure UndoResetOnSave;
    procedure UndoAfterSave;
    procedure RecordFieldsInt64;
    procedure BigDeleteUndoRedoUndo;
    procedure BigReplaceUndoRedoUndo;
    procedure RedoAllSteps;
    procedure RedoCombined;
    procedure RedoEndsWithNewStep;
    procedure RedoMemoryLimit;
    procedure RedoAfterSave;
    procedure RefusedSizeLeavesNoStep;
    procedure UnicodeViewOfOddSize;
    procedure TypedAtOddEnd;
    procedure TypedAtOddEndWithLimit;
    procedure FailedStepLeavesNothing;
    procedure ViewsBackAndForth;
    procedure ShorterDataEndSelection;
    procedure BookmarksFollowTheData;
    procedure BookmarksBackAndForth;
    procedure RedoAfterOutOfMemory;
    procedure OutOfMemoryInCombined;
    procedure RandomStepsBackAndForth;
  end;

  { UndoBeginUpdate and UndoEndUpdate are the bracket of a script: one step for
    what it changed, made before the first change }
  TTestUndoBracket = class(TTestCase)
  private
    FForm: TForm;
    FEditor: TUndoTestEditor;
    function Content: string;
    procedure Load(const S: string);
    // one step back and forth again
    procedure OneStep(const AName, AWant: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure NoChangeNoStep;
    procedure ReadingKeepsRedo;
    procedure Writes;
    procedure OtherSize;
    procedure Commands;
    procedure LoadedData;
    procedure SingleByte;
    procedure Nested;
    procedure Selection;
    procedure StepsBefore;
    procedure ReadOnlyView;
    procedure RefusedStep;
    procedure SaveInNested;
    procedure ReadingMakesNoCopy;
    procedure Bookmarks;
  end;

implementation

procedure TUndoTestEditor.TypeByte(APos: Int64; AValue: Byte);
begin
  IntChangeByte(Data[APos], AValue, APos, Col, Row);
end;

procedure TUndoTestEditor.TypeLetter(AChar: WideChar);
var
  Msg: TWMChar;
begin
  FillChar(Msg, SizeOf(Msg), 0);
  Msg.Msg := WM_CHAR;
  Msg.CharCode := Ord(AChar);
  TypeChar(Msg);
end;

function Pattern(ALen: Integer): string;
var
  i: Integer;
begin
  // a period that is no power of two, so shifted data do not compare equal
  SetLength(Result, ALen);
  for i := 1 to ALen do
    Result[i] := Char(i mod 251);
end;

function TTestUndo.Content: string;
begin
  SetLength(Result, FEditor.DataSize);
  if Result <> '' then
    FEditor.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure TTestUndo.LoadText(const S: string);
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

function TTestUndo.UndoAll: Integer;
begin
  Result := 0;
  while FEditor.CanUndo and (Result < 100000) do
  begin
    FEditor.Undo;
    Inc(Result);
  end;
end;

procedure TTestUndo.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FEditor := TUndoTestEditor.Create(FForm);
  FEditor.Parent := FForm;
end;

procedure TTestUndo.TearDown;
begin
  FEditor := nil;
  FreeAndNil(FForm);
end;

const
  STEPS = 100;

procedure TTestUndo.MaxUndoDropsOldest;
var
  States: array[0..STEPS] of string;
  i, n: Integer;
  c: Char;
begin
  LoadText(Pattern(256));
  FEditor.MaxUndo := 2000;
  States[0] := Content;
  for i := 1 to STEPS do
  begin
    c := Char(i);
    FEditor.Replace(@c, (i * 7) mod 256, 1, 1);
    States[i] := Content;
  end;
  // the limit is checked before a step is added: at most one step more
  AssertTrue('storage near the limit: ' + IntToStr(FEditor.UndoStorage.Size),
    FEditor.UndoStorage.Size <= FEditor.MaxUndo + 512);
  n := FEditor.UndoStorage.Count;
  AssertTrue('old steps dropped: ' + IntToStr(n), n < STEPS);
  AssertTrue('recent steps kept', n > 1);
  AssertEquals('undo steps', n, UndoAll);
  // the remaining steps lead back to the state after the dropped ones
  AssertTrue('state after the dropped steps', Content = States[STEPS - n]);
end;

procedure TTestUndo.MaxUndoZeroKeepsAll;
var
  i: Integer;
  c: Char;
  Start: string;
begin
  LoadText(Pattern(256));
  FEditor.MaxUndo := 0;
  Start := Content;
  for i := 1 to STEPS do
  begin
    c := Char(i);
    FEditor.Replace(@c, (i * 7) mod 256, 1, 1);
  end;
  AssertEquals('all steps kept', STEPS, FEditor.UndoStorage.Count);
  AssertEquals('undo steps', STEPS, UndoAll);
  AssertTrue('back at the start', Content = Start);
end;

procedure TTestUndo.SingleStepLargerThanMaxUndo;
var
  Start, Deleted: string;
  c: Char;
begin
  Start := Pattern(8000);
  LoadText(Start);
  FEditor.MaxUndo := 1000;
  FEditor.SelStart := 100;
  FEditor.SelCount := 5000;
  FEditor.DeleteSelection;
  Deleted := Content;
  AssertEquals('deleted', 3000, Length(Deleted));
  // the only step stays, though it is larger than the limit
  AssertTrue('big step undoable', FEditor.CanUndo);
  AssertEquals('one step', 1, FEditor.UndoStorage.Count);
  // the next step drops it
  c := 'x';
  FEditor.Replace(@c, 0, 1, 1);
  AssertEquals('big step dropped', 1, FEditor.UndoStorage.Count);
  AssertEquals('one undo', 1, UndoAll);
  AssertTrue('state after the big step', Content = Deleted);
  AssertFalse('nothing more', FEditor.CanUndo);
end;

function TempFileName(const ATag: string): string;
var
  G: TGUID;
begin
  CreateGUID(G);
  Result := IncludeTrailingPathDelimiter(GetTempDir) + 'th_x5_' + ATag + '_' +
    Copy(GUIDToString(G), 2, 36) + '.bin';
end;

procedure TTestUndo.UndoResetOnSave;
var
  F: string;
  Old: Boolean;
begin
  Old := TH_UndoAfterSave;
  F := TempFileName('reset');
  try
    TH_UndoAfterSave := False;
    LoadText(Pattern(64));
    FEditor.CreateBackup := False;
    FEditor.SelStart := 0;
    FEditor.SelCount := 4;
    FEditor.DeleteSelection;
    AssertTrue('can undo', FEditor.CanUndo);
    FEditor.SaveToFile(F);
    AssertFalse('not modified', FEditor.Modified);
    AssertFalse('undo gone after saving', FEditor.CanUndo);
  finally
    TH_UndoAfterSave := Old;
    SysUtils.DeleteFile(F);
  end;
end;

procedure TTestUndo.UndoAfterSave;
const
  INS = 'xyz';
  REP = 'AB';
var
  F: string;
  Old: Boolean;
  S0, S1, S2: string;
begin
  Old := TH_UndoAfterSave;
  F := TempFileName('after');
  try
    TH_UndoAfterSave := True;
    LoadText(Pattern(64));
    FEditor.CreateBackup := False;
    S0 := Content;
    // a step with selection, one with a description, one with both
    FEditor.SelStart := 2;
    FEditor.SelCount := 4;
    FEditor.DeleteSelection;
    S1 := Content;
    FEditor.InsertBuffer(PChar(INS), 3, 10, 'insert xyz', False);
    S2 := Content;
    FEditor.SelStart := 20;
    FEditor.SelCount := 3;
    FEditor.Replace(PChar(REP), 20, 3, 2, 'replace');
    FEditor.SaveToFile(F);
    AssertFalse('not modified after saving', FEditor.Modified);
    AssertTrue('undo kept', FEditor.CanUndo);
    AssertEquals('three steps', 3, FEditor.UndoStorage.Count);
    // every step is marked: the data differ from the saved file again
    FEditor.Undo;
    AssertTrue('replace undone', Content = S2);
    AssertTrue('modified after undo 1', FEditor.Modified);
    FEditor.Undo;
    AssertTrue('insert undone', Content = S1);
    AssertTrue('modified after undo 2', FEditor.Modified);
    FEditor.Undo;
    AssertTrue('delete undone', Content = S0);
    // the first step was made on unmodified data
    AssertTrue('modified after undo 3', FEditor.Modified);
    AssertFalse('nothing more', FEditor.CanUndo);
  finally
    TH_UndoAfterSave := Old;
    SysUtils.DeleteFile(F);
  end;
end;

procedure TTestUndo.RecordFieldsInt64;
var
  P: PTHUndoRec;
begin
  // the sizes and positions of a step are 64 bit (a step over 2 GB)
  P := nil;
  AssertEquals('DataLen', 8, SizeOf(P^.DataLen));
  AssertEquals('Pos', 8, SizeOf(P^.Pos));
  AssertEquals('Count', 8, SizeOf(P^.Count));
  AssertEquals('ReplCount', 8, SizeOf(P^.ReplCount));
  AssertEquals('CurPos', 8, SizeOf(P^.CurPos));
end;

const
  BIG = 9 * 1024 * 1024 + 13;

procedure TTestUndo.BigDeleteUndoRedoUndo;
var
  Start, Deleted: string;
begin
  // 8 MB: delete, undo, redo, undo
  Start := Pattern(BIG);
  LoadText(Start);
  FEditor.MaxUndo := 0;
  FEditor.SelStart := 1000;
  FEditor.SelCount := 8 * 1024 * 1024;
  FEditor.DeleteSelection;
  Deleted := Content;
  AssertEquals('deleted size', BIG - 8 * 1024 * 1024, Length(Deleted));
  AssertTrue('undo', FEditor.Undo);
  AssertTrue('undone', Content = Start);
  AssertTrue('can redo', FEditor.CanRedo);
  AssertTrue('redo', FEditor.Redo);
  AssertTrue('redone', Content = Deleted);
  // the step was put back into the storage by the redo
  AssertTrue('can undo again', FEditor.CanUndo);
  AssertTrue('undo again', FEditor.Undo);
  AssertTrue('undone again', Content = Start);
end;

procedure TTestUndo.BigReplaceUndoRedoUndo;
var
  Start, Replaced, R: string;
begin
  // 6 MB replaced by 3 bytes and the way back
  Start := Pattern(BIG);
  LoadText(Start);
  FEditor.MaxUndo := 0;
  R := 'new';
  FEditor.Replace(PChar(R), 500, 6 * 1024 * 1024, 3);
  Replaced := Content;
  AssertEquals('replaced size', BIG - 6 * 1024 * 1024 + 3, Length(Replaced));
  AssertTrue('replaced data', Replaced = Copy(Start, 1, 500) + R +
    Copy(Start, 501 + 6 * 1024 * 1024, MaxInt));
  AssertTrue('undo', FEditor.Undo);
  AssertTrue('undone', Content = Start);
  AssertTrue('redo', FEditor.Redo);
  AssertTrue('redone', Content = Replaced);
  AssertTrue('undo again', FEditor.Undo);
  AssertTrue('undone again', Content = Start);
end;

// a random step of every kind, False if it was none
function RandomStep(E: TUndoTestEditor): Boolean;
var
  S: string;
  P, C, i: Integer;
begin
  S := '';
  for i := 1 to 1 + Random(6) do
    S := S + Char(Random(256));
  P := Random(E.DataSize - 20);
  C := 1 + Random(12);
  Result := True;
  case Random(9) of
    0: E.Replace(PChar(S), P, C, Length(S));
    1: E.Replace(PChar(S), P, Length(S), Length(S));
    2: E.InsertBuffer(PChar(S), Length(S), P, 'insert', False);
    3: E.AppendBuffer(PChar(S), Length(S), 'append', False);
    4: Result := E.InsertNibble(P, Random(2) = 0);
    5: Result := E.DeleteNibble(P, Random(2) = 0);
    6:
      begin
        E.SelStart := P;
        E.SelCount := C;
        E.DeleteSelection;
      end;
    7: E.ConvertRange(P, P + C, csAnsi, csDos);
    8:
      begin
        E.Replace(PChar(S), P, C, Length(S));
        E.InsertBuffer(PChar(S), Length(S), P + 1, '', False);
        E.CombineUndo(2, 'both');
      end;
  end;
end;

procedure TTestUndo.RedoAllSteps;
const
  N = 60;
var
  States: array[0..N] of string;
  Round, i: Integer;
begin
  RandSeed := 4711;
  FEditor.MaxUndo := 0;
  for Round := 1 to 20 do
  begin
    LoadText(Pattern(300));
    States[0] := Content;
    i := 1;
    while i <= N do
      if RandomStep(FEditor) then
      begin
        States[i] := Content;
        Inc(i);
      end;
    // all the way back, forward, half back, forward, back
    for i := N - 1 downto 0 do
    begin
      AssertTrue('undo', FEditor.Undo);
      AssertTrue(Format('undone %d/%d', [Round, i]), Content = States[i]);
    end;
    AssertFalse('nothing to undo', FEditor.CanUndo);
    for i := 1 to N do
    begin
      AssertTrue('redo', FEditor.Redo);
      AssertTrue(Format('redone %d/%d', [Round, i]), Content = States[i]);
    end;
    AssertFalse('nothing to redo', FEditor.CanRedo);
    for i := N - 1 downto N div 2 do
      FEditor.Undo;
    AssertTrue('half back', Content = States[N div 2]);
    for i := N div 2 + 1 to N do
      FEditor.Redo;
    AssertTrue('forward again', Content = States[N]);
    for i := N - 1 downto 0 do
    begin
      FEditor.Undo;
      AssertTrue(Format('undone again %d/%d', [Round, i]), Content = States[i]);
    end;
  end;
end;

procedure TTestUndo.RedoCombined;
const
  X = 'xyz';
var
  S0, S1: string;
begin
  LoadText(Pattern(64));
  S0 := Content;
  FEditor.Replace(PChar(X), 5, 1, 3);
  FEditor.Replace(PChar(X), 20, 1, 3);
  FEditor.CombineUndo(2, 'two');
  S1 := Content;
  AssertEquals('description', 'two', FEditor.UndoDescription);
  AssertTrue('undo', FEditor.Undo);
  AssertTrue('both undone', Content = S0);
  AssertTrue('redo', FEditor.Redo);
  AssertTrue('both redone', Content = S1);
  AssertFalse('one step', FEditor.CanRedo);
  AssertEquals('description again', 'two', FEditor.UndoDescription);
  AssertTrue('undo again', FEditor.Undo);
  AssertTrue('both undone again', Content = S0);
  AssertFalse('nothing more', FEditor.CanUndo);
end;

procedure TTestUndo.RedoEndsWithNewStep;
const
  X = 'xyz';
begin
  LoadText(Pattern(64));
  FEditor.Replace(PChar(X), 5, 1, 3);
  FEditor.Replace(PChar(X), 20, 1, 3);
  FEditor.Undo;
  FEditor.Undo;
  FEditor.Redo;
  AssertTrue('one left', FEditor.CanRedo);
  FEditor.Replace(PChar(X), 30, 1, 3);
  AssertFalse('dropped', FEditor.CanRedo);
end;

procedure TTestUndo.RedoMemoryLimit;
var
  i, n: Integer;
begin
  // a nibble step keeps all data for the redo: 10 steps of 100 KB, 250 KB allowed
  LoadText(Pattern(100000));
  FEditor.MaxUndo := 250000;
  for i := 1 to 10 do
    FEditor.InsertNibble(i * 10, False);
  for i := 1 to 10 do
    AssertTrue('undo', FEditor.Undo);
  AssertTrue('all undone', Content = Pattern(100000));
  n := 0;
  while FEditor.CanRedo do
  begin
    FEditor.Redo;
    Inc(n);
  end;
  AssertEquals('steps kept', 2, n);
end;

procedure TTestUndo.RedoAfterSave;
const
  X = 'xyz';
var
  F: string;
  Old: Boolean;
begin
  // steps to do again lead away from the file saved in between
  F := GetTempDir + 'th_redo_test.bin';
  Old := TH_UndoAfterSave;
  try
    TH_UndoAfterSave := True;
    LoadText(Pattern(64));
    FEditor.CreateBackup := False;
    FEditor.Replace(PChar(X), 5, 1, 3);
    FEditor.Replace(PChar(X), 20, 1, 3);
    FEditor.SaveToFile(F);
    FEditor.Undo;
    FEditor.Undo;
    FEditor.SaveToFile(F);
    AssertFalse('saved', FEditor.Modified);
    FEditor.Redo;
    AssertTrue('modified 1', FEditor.Modified);
    FEditor.Redo;
    AssertTrue('modified 2, saved there before', FEditor.Modified);
    FEditor.Undo;
    AssertTrue('modified after undo', FEditor.Modified);
  finally
    TH_UndoAfterSave := Old;
    SysUtils.DeleteFile(F);
  end;
end;

procedure TTestUndo.RefusedSizeLeavesNoStep;
var
  n: Integer;

  procedure Refused(const ASize: Int64);
  begin
    try
      FEditor.DataSize := ASize;
      n := -1;
    except
      on E: Exception do
        Inc(n);
    end;
  end;

begin
  LoadText('abcdef');
  n := 0;
  Refused(-1);
  Refused(High(Int64) div 2);
  AssertEquals('both refused', 2, n);
  AssertEquals('no step', 0, FEditor.UndoStorage.Count);
  AssertEquals('data', 'abcdef', Content);
  FEditor.DataSize := 0;
  n := 0;
  Refused(-1);
  AssertEquals('empty data', 1, n);
  FEditor.Undo;
  AssertEquals('undone', 'abcdef', Content);
end;

procedure TTestUndo.UnicodeViewOfOddSize;
begin
  LoadText('abcdef');
  FEditor.Charset := csUtf16LE;
  FEditor.AppendBuffer('xyz', 3);
  FEditor.AppendBuffer('123', 3);
  FEditor.Charset := csAnsi;
  // back to 9 bytes: no unicode view, but the step is undone completely
  FEditor.Undo;
  AssertEquals('odd', 'abcdefxyz', Content);
  AssertFalse('odd size not as unicode', FEditor.Charset.Wide);
  FEditor.Undo;
  AssertEquals('even', 'abcdef', Content);
  AssertTrue('even size as unicode', FEditor.Charset.Wide);
  AssertFalse('nothing left', FEditor.CanUndo);
  FEditor.Redo;
  FEditor.Redo;
  AssertEquals('all again', 'abcdefxyz123', Content);
end;

{ half a character at the end of utf-16 data. typing over it has no
  place for two bytes }
procedure TTestUndo.TypedAtOddEnd;
var
  i: Integer;
begin
  for i := 0 to 1 do
  begin
    LoadText('abcdef');
    if i = 0 then
      FEditor.Charset := csUtf16LE
    else
      FEditor.Charset := csUtf16BE;
    FEditor.InCharField := True;
    FEditor.InsertMode := False;
    FEditor.Seek(0, soFromBeginning);
    FEditor.TypeLetter('x');
    AssertEquals('one step', 1, FEditor.UndoStorage.Count);
    FEditor.DataSize := 5;
    FEditor.Seek(4, soFromBeginning);
    AssertEquals('at the half character', 4, FEditor.GetCursorPos);
    AssertTrue('still utf-16', FEditor.Charset.Wide);
    FEditor.TypeLetter('y');
    AssertEquals('data', 5, FEditor.DataSize);
    AssertEquals('last byte', Ord('e'), FEditor.Data[4]);
    AssertEquals('no step for it', 2, FEditor.UndoStorage.Count);
    FEditor.Undo;
    FEditor.Undo;
    AssertFalse('nothing left', FEditor.CanUndo);
    AssertEquals('undone', 'abcdef', Content);
    FEditor.Redo;
    FEditor.Redo;
    AssertEquals('redone', 5, FEditor.DataSize);
  end;
end;

procedure TTestUndo.TypedAtOddEndWithLimit;
var
  i: Integer;
begin
  // the storage must not hang when it drops the oldest steps
  LoadText('abcdef');
  FEditor.MaxUndo := 1000;
  FEditor.Charset := csUtf16LE;
  FEditor.InCharField := True;
  FEditor.InsertMode := False;
  FEditor.DataSize := 5;
  FEditor.Seek(4, soFromBeginning);
  FEditor.TypeLetter('y');
  for i := 1 to 50 do
    FEditor.TypeByte(0, i);
  AssertEquals('last', 50, FEditor.Data[0]);
  FEditor.Undo;
  AssertEquals('undone', 49, FEditor.Data[0]);
end;

procedure TTestUndo.FailedStepLeavesNothing;
var
  Redo: Boolean;

  procedure Refused(AKind: TTHUndoFlag; const APos, ACount, AReplCount: Int64);
  var
    n: Integer;
    Size: Int64;
    What: string;
  begin
    What := Format('kind %d at %d', [Ord(AKind), APos]);
    n := FEditor.UndoStorage.Count;
    Size := FEditor.UndoStorage.Size;
    try
      FEditor.CreateUndo(AKind, APos, ACount, AReplCount);
      n := -1;
    except
      on E: ETHHexEditor do;
    end;
    AssertEquals(What + ': count', n, FEditor.UndoStorage.Count);
    AssertEquals(What + ': size', Size, FEditor.UndoStorage.Size);
    AssertEquals(What + ': redo kept', Redo, FEditor.CanRedo);
  end;

begin
  LoadText('abcdef');
  Redo := False;
  Refused(ufKindBytesChanged, 5, 2, 0);
  AssertFalse('not modified', FEditor.Modified);
  FEditor.TypeByte(0, Ord('x'));
  FEditor.TypeByte(1, Ord('y'));
  FEditor.Undo;
  Redo := True;
  Refused(ufKindBytesChanged, 5, 2, 0);
  Refused(ufKindBytesChanged, -1, 2, 0);
  Refused(ufKindByteRemoved, 6, 1, 0);
  Refused(ufKindReplace, 4, 1, 3);
  Refused(ufKindConvert, 0, 7, 0);
  Refused(ufKindNibbleInsert, 6, 0, 0);
  Refused(ufKindNibbleDelete, 6, 0, 0);
  FEditor.Redo;
  AssertEquals('redone', 'xycdef', Content);
  FEditor.Undo;
  FEditor.Undo;
  AssertEquals('undone', 'abcdef', Content);
end;

procedure TTestUndo.ViewsBackAndForth;
begin
  LoadText('abcdef');
  FEditor.Charset := csUtf16LE;
  FEditor.AppendBuffer('wxyz', 4);
  FEditor.Charset := csAnsi;
  FEditor.Charset := csDos;
  FEditor.Undo;
  AssertTrue('unicode again', FEditor.Charset.Wide);
  // the view of the redo has a translation, which unicode does not allow
  FEditor.Redo;
  AssertEquals('redone', 'abcdefwxyz', Content);
  AssertFalse('no unicode', FEditor.Charset.Wide);
  AssertTrue('translation', FEditor.Charset = csDos);
end;

procedure TTestUndo.ShorterDataEndSelection;

  procedure Select;
  begin
    LoadText('abcdefghij');
    // the cursor is at the start: it stays inside the shorter data
    FEditor.SelStart := 9;
    FEditor.SelEnd := 1;
    AssertTrue('selected', FEditor.SelCount > 0);
  end;

begin
  Select;
  FEditor.DataSize := 5;
  AssertEquals('size', 0, FEditor.SelCount);
  Select;
  FEditor.DataSize := 0;
  AssertEquals('empty', 0, FEditor.SelCount);
  Select;
  LoadText('abc');
  AssertEquals('other data', 0, FEditor.SelCount);
  Select;
  FEditor.DataSize := 10;
  AssertTrue('same size', FEditor.SelCount > 0);
end;

function TTestUndo.Marks: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to 9 do
    if FEditor.Bookmark[i].mPosition < 0 then
      Result := Result + ' -'
    else
      Result := Result + ' ' + IntToStr(FEditor.Bookmark[i].mPosition);
  Result := StringReplace(Trim(Result), ' -', '', [rfReplaceAll]);
end;

procedure TTestUndo.SetMarks(const Positions: array of Integer);
var
  i: Integer;
  M: TTHBookmark;
begin
  for i := 0 to High(Positions) do
  begin
    M.mPosition := Positions[i];
    M.mInCharField := False;
    // the same position again would remove it
    if FEditor.Bookmark[i].mPosition <> M.mPosition then
      FEditor.Bookmark[i] := M;
  end;
end;

const
  LARGE = 1000000;

var
  OldManager: TMemoryManager;
  Refuse: Boolean = False;

// like a full memory: nothing large any more
function SmallOnly(Size: PtrUInt): Pointer;
begin
  if Refuse and (Size >= LARGE) then
    raise EOutOfMemory.Create('test');
  Result := OldManager.GetMem(Size);
end;

{ no memory for the redo step: undo is reported, redo afterwards is no access
  violation }
procedure TTestUndo.RedoAfterOutOfMemory;
var
  New: TMemoryManager;
  Failed: Boolean;
  Old: string;
begin
  LoadText(StringOfChar('A', 2 * LARGE));
  FEditor.SelectAll;
  // the redo step of a replace keeps the data there are now
  Old := StringOfChar('B', 2 * LARGE - 1);
  FEditor.Replace(PChar(Old), 0, 2 * LARGE, Length(Old), 'replace');
  AssertTrue('undo', FEditor.CanUndo);
  Failed := False;
  GetMemoryManager(OldManager);
  New := OldManager;
  New.GetMem := SmallOnly;
  SetMemoryManager(New);
  Refuse := True;
  try
    try
      FEditor.Undo;
    except
      on EOutOfMemory do
        Failed := True;
    end;
  finally
    Refuse := False;
    SetMemoryManager(OldManager);
  end;
  AssertTrue('undo ran out of memory', Failed);
  if FEditor.CanRedo then
    FEditor.Redo;
  AssertTrue('data as before the undo', Content = Old);
end;

{ a step of two, and the second one finds no memory: what could be redone fits no
  more, the rest can still be undone }
procedure TTestUndo.OutOfMemoryInCombined;
var
  New: TMemoryManager;
  Failed: Boolean;
  Small, Old: string;
begin
  Old := StringOfChar('A', 2 * LARGE);
  LoadText(Old);
  FEditor.MaxUndo := 0;
  Small := StringOfChar('B', 2 * LARGE - 1);
  FEditor.Replace(PChar(Small), 0, 2 * LARGE, Length(Small));
  FEditor.InsertBuffer('xy', 2, 0);
  FEditor.CombineUndo(2, 'both');
  Failed := False;
  GetMemoryManager(OldManager);
  New := OldManager;
  New.GetMem := SmallOnly;
  SetMemoryManager(New);
  Refuse := True;
  try
    try
      FEditor.Undo;
    except
      on EOutOfMemory do
        Failed := True;
    end;
  finally
    Refuse := False;
    SetMemoryManager(OldManager);
  end;
  AssertTrue('undo ran out of memory', Failed);
  AssertTrue('the first part is undone', Content = Small);
  AssertFalse('nothing to redo', FEditor.CanRedo);
  AssertTrue('undo goes on', FEditor.Undo);
  AssertTrue('as at the start', Content = Old);
end;

{ a bookmark stays at its byte; one at a removed byte goes to the first byte
  behind it, and undo brings it back }
procedure TTestUndo.BookmarksFollowTheData;
begin
  LoadText('0123456789');
  SetMarks([0, 4, 5, 9]);
  FEditor.InsertBuffer('abc', 3, 5);
  AssertEquals('insert', '0 4 8 12', Marks);
  FEditor.Undo;
  AssertEquals('insert undone', '0 4 5 9', Marks);
  FEditor.Redo;
  AssertEquals('insert again', '0 4 8 12', Marks);
  FEditor.Undo;
  FEditor.Replace('abc', 4, 1, 3);
  AssertEquals('longer', '0 4 7 11', Marks);
  FEditor.Undo;
  AssertEquals('longer undone', '0 4 5 9', Marks);
  FEditor.Replace('x', 3, 3, 1);
  AssertEquals('shorter', '0 4 4 7', Marks);
  FEditor.Undo;
  AssertEquals('shorter undone', '0 4 5 9', Marks);
  FEditor.SelStart := 4;
  FEditor.SelEnd := 6;
  FEditor.DeleteSelection;
  AssertEquals('delete', '0 4 4 6', Marks);
  // set after the change: it moves with the data
  SetMarks([5]);
  FEditor.Undo;
  AssertEquals('delete undone', '8 4 5 9', Marks);
  FEditor.AppendBuffer('abc', 3);
  SetMarks([11]);
  FEditor.Undo;
  AssertEquals('append undone', '10 4 5 9', Marks);
  // the last byte removed: the bookmark is reached at the new last one
  FEditor.InsertMode := False;
  FEditor.SelStart := 9;
  FEditor.SelEnd := 9;
  FEditor.DeleteSelection;
  AssertTrue('last byte', FEditor.GotoBookmark(3));
  AssertEquals('at the new last byte', 8, FEditor.GetCursorPos);
  FEditor.Undo;
  AssertEquals('last byte undone', '10 4 5 9', Marks);
end;

procedure TTestUndo.BookmarksBackAndForth;
var
  Run, i, k, p: Integer;
  Before: array[0..20] of string;
begin
  RandSeed := 815;
  for Run := 1 to 500 do
  begin
    LoadText(Pattern(40));
    SetMarks([0, 5, 10, 15, 20, 25, 30, 35, 38, 39]);
    for i := 0 to High(Before) do
    begin
      Before[i] := Marks;
      k := FEditor.DataSize;
      p := Random(k + 1);
      if Random(3) = 0 then
        FEditor.InsertBuffer('abcde', 1 + Random(5), p)
      else
        FEditor.Replace('abcde', p, Random(Min(9, k - p + 1)), Random(6));
      for k := 0 to 9 do
        AssertTrue('inside the data', FEditor.Bookmark[k].mPosition <= FEditor.DataSize);
    end;
    for i := High(Before) downto 0 do
    begin
      FEditor.Undo;
      AssertEquals(Format('run %d, step %d', [Run, i]), Before[i], Marks);
    end;
  end;
end;

procedure TTestUndo.RandomStepsBackAndForth;
const
  RUNS = 300;
  CHANGES = 25;
  NAMES: array[0..11] of string = ('insert', 'append', 'replace', 'replace selection',
    'delete selection', 'insert nibble', 'delete nibble', 'convert', 'size', 'byte',
    'combine', 'undo');
var
  // Steps[i]: the data after i steps
  Steps: array of string;
  Log: string;
  Run, i, Op, Count, Combined: Integer;

  function Pos: Integer;
  begin
    Result := Random(FEditor.DataSize + 1);
  end;

  procedure SelectSome;
  var
    a, b: Integer;
  begin
    if FEditor.DataSize = 0 then
      Exit;
    a := Random(FEditor.DataSize);
    b := a + Random(FEditor.DataSize - a);
    FEditor.SelStart := a;
    FEditor.SelEnd := b;
  end;

  procedure Change;
  var
    s: string;
    a, n: Integer;
  begin
    s := Copy('0123456789', 1, 1 + Random(10));
    case Op of
      0: FEditor.InsertBuffer(PChar(s), Length(s), Pos);
      1: FEditor.AppendBuffer(PChar(s), Length(s));
      2:
        begin
          a := Pos;
          n := Random(FEditor.DataSize - a + 1);
          FEditor.Replace(PChar(s), a, n, Length(s));
        end;
      3:
        begin
          SelectSome;
          FEditor.ReplaceSelection(PChar(s), Length(s));
        end;
      4:
        begin
          SelectSome;
          if FEditor.SelCount > 0 then
            FEditor.DeleteSelection;
        end;
      5: FEditor.InsertNibble(Pos, Random(2) = 0);
      6: FEditor.DeleteNibble(Pos, Random(2) = 0);
      7:
        if FEditor.DataSize > 0 then
        begin
          a := Random(FEditor.DataSize);
          FEditor.ConvertRange(a, a + Random(FEditor.DataSize - a), csAnsi, csEbcdic);
        end;
      8: FEditor.DataSize := Random(40);
      9:
        if FEditor.DataSize > 0 then
          FEditor.TypeByte(Random(FEditor.DataSize), Random(256));
      10:
        if High(Steps) > 1 then
        begin
          Combined := 2 + Random(High(Steps) - 1);
          FEditor.CombineUndo(Combined);
        end;
      11:
        if FEditor.CanUndo then
          FEditor.Undo;
    end;
  end;

begin
  RandSeed := 4711;
  for Run := 1 to RUNS do
  begin
    LoadText(Copy(Pattern(40), 1, Random(41)));
    Steps := nil;
    SetLength(Steps, 1);
    Steps[0] := Content;
    Log := 'run ' + IntToStr(Run) + ':';
    for i := 1 to CHANGES do
    begin
      Op := Random(Length(NAMES));
      Log := Log + ' ' + NAMES[Op];
      Count := FEditor.UndoStorage.Count;
      Combined := 0;
      try
        Change;
      except
        on E: Exception do
          Fail(Log + ': ' + E.Message);
      end;
      if Op = 11 then
        SetLength(Steps, Max(1, High(Steps)))
      else if Combined > 0 then
      begin
        SetLength(Steps, Length(Steps) - Combined + 1);
        Steps[High(Steps)] := Content;
      end
      else if FEditor.UndoStorage.Count > Count then
      begin
        SetLength(Steps, Length(Steps) + 1);
        Steps[High(Steps)] := Content;
      end;
      AssertTrue(Log + ': changed without a step', Content = Steps[High(Steps)]);
    end;
    for i := High(Steps) - 1 downto 0 do
    begin
      FEditor.Undo;
      AssertTrue(Log + ', back to ' + IntToStr(i), Content = Steps[i]);
    end;
    AssertFalse(Log + ', all undone', FEditor.CanUndo);
    for i := 1 to High(Steps) do
    begin
      FEditor.Redo;
      AssertTrue(Log + ', again ' + IntToStr(i), Content = Steps[i]);
    end;
  end;
end;

function TextOf(E: TTHHexEditorEx): string;
begin
  SetLength(Result, E.DataSize);
  if Result <> '' then
    E.ReadBuffer(Result[1], 0, Length(Result));
end;

procedure LoadInto(E: TTHHexEditorEx; const S: string);
var
  m: TStringStream;
begin
  m := TStringStream.Create(S);
  try
    E.LoadFromStream(m);
  finally
    m.Free;
  end;
end;

const
  DATA = '0123456789';

{ TTestUndoBracket }

procedure TTestUndoBracket.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 900, 500);
  FEditor := TUndoTestEditor.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.SetBounds(0, 0, 900, 500);
  FEditor.HandleNeeded;
  FEditor.InsertMode := True;
  FEditor.CreateUndoOnUndoUpdate := True;
  Load(DATA);
end;

procedure TTestUndoBracket.TearDown;
begin
  FEditor := nil;
  FreeAndNil(FForm);
end;

function TTestUndoBracket.Content: string;
begin
  Result := TextOf(FEditor);
end;

procedure TTestUndoBracket.Load(const S: string);
begin
  LoadInto(FEditor, S);
end;

procedure TTestUndoBracket.OneStep(const AName, AWant: string);
begin
  AssertEquals(AName, AWant, Content);
  AssertTrue(AName + ': step', FEditor.CanUndo);
  FEditor.Undo;
  AssertEquals(AName + ': undone', DATA, Content);
  AssertFalse(AName + ': one step', FEditor.CanUndo);
  FEditor.Redo;
  AssertEquals(AName + ': redone', AWant, Content);
end;

procedure TTestUndoBracket.NoChangeNoStep;
var
  S: string;
begin
  FEditor.UndoBeginUpdate('script');
  SetLength(S, 4);
  FEditor.ReadBuffer(S[1], 2, 4);
  FEditor.SelStart := 3;
  FEditor.UndoEndUpdate;
  AssertEquals('2345', S);
  AssertFalse('no step', FEditor.CanUndo);
  AssertFalse('not modified', FEditor.Modified);
end;

procedure TTestUndoBracket.ReadingKeepsRedo;
begin
  FEditor.InsertBuffer(PChar('XY'), 2, 0, 'before', False);
  FEditor.Undo;
  AssertTrue('redo before', FEditor.CanRedo);
  FEditor.UndoBeginUpdate('script');
  FEditor.UndoEndUpdate;
  AssertTrue('redo after', FEditor.CanRedo);
  FEditor.Redo;
  AssertEquals('XY' + DATA, Content);
end;

procedure TTestUndoBracket.Writes;
begin
  FEditor.UndoBeginUpdate('script');
  FEditor.WriteBuffer(PChar('XY')^, 3, 2);
  FEditor.WriteBuffer(PChar('Z')^, 9, 1);
  FEditor.UndoEndUpdate;
  OneStep('two writes', '012XY5678Z');
end;

procedure TTestUndoBracket.OtherSize;
begin
  FEditor.UndoBeginUpdate('script');
  FEditor.DataSize := 4;
  FEditor.UndoEndUpdate;
  OneStep('smaller', '0123');
  Load(DATA);
  FEditor.UndoBeginUpdate('script');
  FEditor.DataSize := 12;
  FEditor.WriteBuffer(PChar('XY')^, 10, 2);
  FEditor.UndoEndUpdate;
  OneStep('larger', DATA + 'XY');
end;

procedure TTestUndoBracket.Commands;
begin
  FEditor.UndoBeginUpdate('script');
  FEditor.InsertBuffer(PChar('XY'), 2, 0, 'insert', False);
  FEditor.UndoEndUpdate;
  OneStep('insert', 'XY' + DATA);
  Load(DATA);
  FEditor.SelStart := 2;
  FEditor.SelEnd := 4;
  FEditor.UndoBeginUpdate('script');
  FEditor.DeleteSelection;
  FEditor.UndoEndUpdate;
  OneStep('delete', '0156789');
  Load(DATA);
  FEditor.UndoBeginUpdate('script');
  FEditor.Replace(PChar('abc'), 2, 1, 3, 'replace');
  FEditor.InsertBuffer(PChar('XY'), 2, 0, 'insert', False);
  FEditor.UndoEndUpdate;
  OneStep('two commands', 'XY01abc3456789');
end;

{ no command of the editor: goes past CreateUndo }
procedure TTestUndoBracket.LoadedData;
begin
  FEditor.UndoBeginUpdate('script');
  FEditor.WriteBuffer(PChar('X')^, 0, 1);
  Load('new data');
  FEditor.UndoEndUpdate;
  OneStep('loaded', 'new data');
end;

procedure TTestUndoBracket.SingleByte;
begin
  FEditor.UndoBeginUpdate('script');
  FEditor.WriteBuffer(PChar('X')^, 0, 1);
  FEditor.Data[5] := Ord('Y');
  FEditor.UndoEndUpdate;
  OneStep('Data[]', 'X1234Y6789');
end;

procedure TTestUndoBracket.Nested;
begin
  // the change in the inner one
  FEditor.UndoBeginUpdate('outer');
  FEditor.UndoBeginUpdate('inner');
  FEditor.WriteBuffer(PChar('X')^, 1, 1);
  FEditor.UndoEndUpdate;
  FEditor.UndoEndUpdate;
  OneStep('inner', '0X23456789');
  // behind the inner one, that changed nothing
  Load(DATA);
  FEditor.UndoBeginUpdate('outer');
  FEditor.UndoBeginUpdate('inner');
  FEditor.UndoEndUpdate;
  FEditor.WriteBuffer(PChar('X')^, 1, 1);
  FEditor.UndoEndUpdate;
  OneStep('behind', '0X23456789');
  // in both
  Load(DATA);
  FEditor.UndoBeginUpdate('outer');
  FEditor.WriteBuffer(PChar('X')^, 1, 1);
  FEditor.UndoBeginUpdate('inner');
  FEditor.InsertBuffer(PChar('Y'), 1, 0, 'insert', False);
  FEditor.UndoEndUpdate;
  FEditor.DataSize := 5;
  FEditor.UndoEndUpdate;
  OneStep('both', 'Y0X23');
  // none
  Load(DATA);
  FEditor.UndoBeginUpdate('outer');
  FEditor.UndoBeginUpdate('inner');
  FEditor.UndoEndUpdate;
  FEditor.UndoEndUpdate;
  AssertFalse('none', FEditor.CanUndo);
end;

{ the selection of the begin comes back, not the one at the first change }
procedure TTestUndoBracket.Selection;
begin
  FEditor.SelStart := 2;
  FEditor.SelEnd := 4;
  FEditor.UndoBeginUpdate('script');
  FEditor.SelStart := 7;
  FEditor.SelEnd := 8;
  FEditor.WriteBuffer(PChar('X')^, 0, 1);
  FEditor.UndoEndUpdate;
  FEditor.Undo;
  AssertEquals(DATA, Content);
  AssertEquals('count', 3, FEditor.SelCount);
  AssertEquals('begin', 2, Min(FEditor.SelStart, FEditor.SelEnd));
end;

{ the steps in front of the script stay }
procedure TTestUndoBracket.StepsBefore;
begin
  FEditor.InsertBuffer(PChar('A'), 1, 0, 'before', False);
  FEditor.UndoBeginUpdate('script');
  FEditor.UndoEndUpdate;
  AssertTrue('step of the user', FEditor.CanUndo);
  AssertEquals('before', FEditor.UndoDescription);
  FEditor.UndoBeginUpdate('script');
  FEditor.WriteBuffer(PChar('X')^, 1, 1);
  FEditor.UndoEndUpdate;
  AssertEquals('script', FEditor.UndoDescription);
  FEditor.Undo;
  AssertEquals('A' + DATA, Content);
  FEditor.Undo;
  AssertEquals(DATA, Content);
end;

{ "replace all" writes without asking again }
procedure TTestUndoBracket.ReadOnlyView;
begin
  FEditor.ReadOnlyView := True;
  try
    FEditor.UndoBeginUpdate('script');
    FEditor.UndoEndUpdate;
  except
    on ETHHexEditor do
      Exit;
  end;
  Fail('bracket in a read-only view');
end;

type
  // as if there was no memory for the step
  TPoorEditor = class(TTHHexEditorEx)
  public
    Poor: Boolean;
    procedure CreateUndoOrFail;
  protected
    function CanCreateUndo(const aKind: TTHUndoFlag; const aCount, aReplCount: Int64): Boolean; override;
  end;

procedure TPoorEditor.CreateUndoOrFail;
begin
  UndoBeginUpdate('script');
end;

function TPoorEditor.CanCreateUndo(const aKind: TTHUndoFlag; const aCount, aReplCount: Int64): Boolean;
begin
  if Poor then
    OutOfMemoryError;
  Result := inherited CanCreateUndo(aKind, aCount, aReplCount);
end;

{ the change is refused, and the next one works }
procedure TTestUndoBracket.RefusedStep;
var
  E: TPoorEditor;
  Refused: Boolean;
begin
  E := TPoorEditor.Create(FForm);
  E.Parent := FForm;
  E.HandleNeeded;
  E.InsertMode := True;
  LoadInto(E, DATA);
  E.CreateUndoOrFail;
  E.Poor := True;
  Refused := False;
  try
    E.InsertBuffer(PChar('XY'), 2, 0, 'insert', False);
  except
    on EOutOfMemory do
      Refused := True;
  end;
  AssertTrue('refused', Refused);
  AssertEquals('data', DATA, TextOf(E));
  E.Poor := False;
  E.InsertBuffer(PChar('Z'), 1, 0, 'insert', False);
  E.UndoEndUpdate;
  AssertEquals('Z' + DATA, TextOf(E));
  E.Undo;
  AssertEquals('undone', DATA, TextOf(E));
end;

{ saving in an inner bracket: undo leads to the saved data, in one step }
procedure TTestUndoBracket.SaveInNested;
begin
  FEditor.UndoBeginUpdate('outer');
  FEditor.WriteBuffer(PChar('S')^, 0, 1);
  FEditor.UndoBeginUpdate('inner');
  FEditor.Modified := False; // as saving does
  FEditor.WriteBuffer(PChar('X')^, 1, 1);
  FEditor.UndoEndUpdate;
  FEditor.WriteBuffer(PChar('Y')^, 2, 1);
  AssertFalse('open still', FEditor.CanUndo);
  FEditor.UndoEndUpdate;
  AssertEquals('SXY3456789', Content);
  AssertTrue('step', FEditor.CanUndo);
  AssertTrue('modified', FEditor.Modified);
  FEditor.Undo;
  AssertEquals('undone', 'S123456789', Content);
  AssertFalse('as saved', FEditor.Modified);
  AssertFalse('one step', FEditor.CanUndo);
end;

{ a script that only reads costs no memory }
procedure TTestUndoBracket.ReadingMakesNoCopy;
begin
  FEditor.UndoBeginUpdate('script');
  AssertEquals('nothing kept', 0, FEditor.UndoStorage.Size);
  FEditor.WriteBuffer(PChar('X')^, 0, 1);
  AssertTrue('kept before the change', FEditor.UndoStorage.Size >= Length(DATA));
  FEditor.UndoEndUpdate;
  OneStep('written', 'X123456789');
end;

// where bookmark 3 is
procedure TTestUndoBracket.Bookmarks;

  procedure Check(const AName: string; AWant: Int64);
  begin
    AssertEquals(AName, AWant, FEditor.Bookmark[3].mPosition);
  end;

  procedure SetMark(APos: Int64);
  var
    M: TTHBookmark;
  begin
    M.mPosition := APos;
    M.mInCharField := False;
    FEditor.Bookmark[3] := M;
  end;

  procedure Change;
  begin
    FEditor.UndoBeginUpdate('script');
    FEditor.Replace('abc', 0, 1, 3);
    FEditor.InsertBuffer('xy', 2, 0);
    FEditor.UndoEndUpdate;
    AssertEquals('xyabc123456789', Content);
  end;

begin
  SetMark(9);
  Change;
  Check('at its byte', 13);
  FEditor.Undo;
  Check('undone', 9);
  FEditor.Redo;
  Check('done again', 13);
  FEditor.Undo;
  // set by the user behind the change: it stays
  Change;
  SetMark(1);
  FEditor.Undo;
  Check('set later', 1);
end;

initialization
  RegisterTest(TTestUndo);
  RegisterTest(TTestUndoBracket);
end.
