(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ undo of steps over 2 GB and small changes before more than 4 GB of data with
  real sizes, not with some MB as in tcUndo. it needs about 5 GB of
  free memory and some minutes, so it is not part of --all: only
  with the environment variable TH_LONGTESTS set.

    set TH_LONGTESTS=1
    thunit --suite=TTestUndoLong --format=plain
    thunit --suite=TTestMoveLong --format=plain

  the data are made by a stream, not by a file, and are compared piece by piece,
  never as one string. the editor is not shown }
unit tcUndoLong;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, fpcunit, testregistry, THHexEditor, THHexEditorEx;

type
  TLongTestCase = class(TTestCase)
  protected
    FForm: TForm;
    FEditor: TTHHexEditorEx;
    // the data are the pattern, without the bytes from Gap for GapLen; below 0:
    // with that many other bytes put in at Gap, which are not compared
    procedure Check(const Msg: string; const ASize, Gap, GapLen: Int64);
    function LoadSize: Int64; virtual;
    procedure SetUp; override;
    procedure TearDown; override;
  end;

  TTestUndoLong = class(TLongTestCase)
  published
    procedure DeleteOver2GBUndoRedoUndo;
    procedure ReplaceOver2GBUndoRedoUndo;
  end;

  { the data behind the place are more than 4 GB: they are moved with their
    whole length. the changes stay within the rounding of the capacity, so the
    data are not copied for them }
  TTestMoveLong = class(TLongTestCase)
  protected
    function LoadSize: Int64; override;
  published
    procedure InsertAndDeleteBeforeOver4GB;
  end;

implementation

const
  MB = Int64(1024 * 1024);
  // larger than High(Longint) as data, as deleted and as replaced part
  DATA_SIZE = 2 * 1024 * MB + 300 * MB + 13;
  STEP_SIZE = 2 * 1024 * MB + 100 * MB + 7;
  STEP_POS = 1000;
  PIECE = 64 * MB;
  MOVE_SIZE = 4 * 1024 * MB + 64 * MB + 13;

// a period that is no power of two, so shifted data do not compare equal
function PatternByte(const APos: Int64): Byte; inline;
begin
  Result := APos mod 251;
end;

type
  { the pattern as a stream of a given size, without memory of its own }
  TPatternStream = class(TStream)
  private
    FSize, FPos: Int64;
  protected
    function GetSize: Int64; override;
  public
    constructor Create(const ASize: Int64);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TPatternStream.Create(const ASize: Int64);
begin
  inherited Create;
  FSize := ASize;
end;

function TPatternStream.GetSize: Int64;
begin
  Result := FSize;
end;

function TPatternStream.Read(var Buffer; Count: Longint): Longint;
var
  P: PByte;
  i: Longint;
begin
  if Int64(Count) > FSize - FPos then
    Count := FSize - FPos;
  if Count < 0 then
    Count := 0;
  P := @Buffer;
  for i := 0 to Count - 1 do
    P[i] := PatternByte(FPos + i);
  Inc(FPos, Count);
  Result := Count;
end;

function TPatternStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  case Origin of
    soBeginning: FPos := Offset;
    soCurrent: Inc(FPos, Offset);
    soEnd: FPos := FSize + Offset;
  end;
  Result := FPos;
end;

function TLongTestCase.LoadSize: Int64;
begin
  Result := DATA_SIZE;
end;

procedure TLongTestCase.SetUp;
var
  S: TPatternStream;
begin
  FForm := TForm.CreateNew(nil);
  FEditor := TTHHexEditorEx.Create(FForm);
  FEditor.Parent := FForm;
  FEditor.MaxUndo := 0;
  S := TPatternStream.Create(LoadSize);
  try
    FEditor.LoadFromStream(S);
  finally
    S.Free;
  end;
end;

procedure TLongTestCase.TearDown;
begin
  FEditor := nil;
  FreeAndNil(FForm);
end;

procedure TLongTestCase.Check(const Msg: string; const ASize, Gap, GapLen: Int64);
var
  Buf: array of Byte;
  Pos, Src: Int64;
  n, i: Integer;
begin
  AssertEquals(Msg + ': size', ASize, FEditor.DataSize);
  SetLength(Buf, PIECE);
  Pos := 0;
  while Pos < ASize do
  begin
    n := PIECE;
    if Int64(n) > ASize - Pos then
      n := ASize - Pos;
    FEditor.ReadBuffer(Buf[0], Pos, n);
    for i := 0 to n - 1 do
    begin
      Src := Pos + i;
      if Src >= Gap then
      begin
        if Src < Gap - GapLen then
          Continue; // put in
        Inc(Src, GapLen);
      end;
      if Buf[i] <> PatternByte(Src) then
        Fail(Format('%s: byte at %d is %d, not %d', [Msg, Pos + i, Buf[i], PatternByte(Src)]));
    end;
    Inc(Pos, n);
  end;
end;

procedure TTestUndoLong.DeleteOver2GBUndoRedoUndo;
begin
  // delete, undo, redo, undo
  Check('loaded', DATA_SIZE, DATA_SIZE, 0);
  FEditor.SelStart := STEP_POS;
  FEditor.SelCount := STEP_SIZE;
  FEditor.DeleteSelection;
  Check('deleted', DATA_SIZE - STEP_SIZE, STEP_POS, STEP_SIZE);
  AssertTrue('undo', FEditor.Undo);
  Check('undone', DATA_SIZE, DATA_SIZE, 0);
  AssertTrue('can redo', FEditor.CanRedo);
  AssertTrue('redo', FEditor.Redo);
  Check('redone', DATA_SIZE - STEP_SIZE, STEP_POS, STEP_SIZE);
  AssertTrue('undo again', FEditor.Undo);
  Check('undone again', DATA_SIZE, DATA_SIZE, 0);
end;

procedure TTestUndoLong.ReplaceOver2GBUndoRedoUndo;
var
  R: string;
  Buf: array[0..2] of Char;
begin
  // more than 2 GB replaced by 3 bytes and the way back
  R := 'new';
  FEditor.Replace(PChar(R), STEP_POS, STEP_SIZE, 3);
  AssertEquals('replaced size', DATA_SIZE - STEP_SIZE + 3, FEditor.DataSize);
  FEditor.ReadBuffer(Buf[0], STEP_POS, 3);
  AssertTrue('replaced data', (Buf[0] = 'n') and (Buf[1] = 'e') and (Buf[2] = 'w'));
  AssertTrue('undo', FEditor.Undo);
  Check('undone', DATA_SIZE, DATA_SIZE, 0);
  AssertTrue('redo', FEditor.Redo);
  AssertEquals('redone size', DATA_SIZE - STEP_SIZE + 3, FEditor.DataSize);
  FEditor.ReadBuffer(Buf[0], STEP_POS, 3);
  AssertTrue('redone data', (Buf[0] = 'n') and (Buf[1] = 'e') and (Buf[2] = 'w'));
  AssertTrue('undo again', FEditor.Undo);
  Check('undone again', DATA_SIZE, DATA_SIZE, 0);
end;

function TTestMoveLong.LoadSize: Int64;
begin
  Result := MOVE_SIZE;
end;

procedure TTestMoveLong.InsertAndDeleteBeforeOver4GB;
var
  R: string;
  Buf: array[0..4] of Char;
begin
  R := 'fresh';
  FEditor.InsertBuffer(PChar(R), 5, STEP_POS);
  FEditor.ReadBuffer(Buf[0], STEP_POS, 5);
  AssertTrue('inserted data', CompareByte(Buf[0], R[1], 5) = 0);
  Check('inserted', MOVE_SIZE + 5, STEP_POS, -5);
  AssertTrue('undo', FEditor.Undo);
  Check('undone', MOVE_SIZE, MOVE_SIZE, 0);
  AssertTrue('redo', FEditor.Redo);
  Check('redone', MOVE_SIZE + 5, STEP_POS, -5);
  AssertTrue('undo again', FEditor.Undo);
  FEditor.SelStart := STEP_POS;
  FEditor.SelCount := 3;
  FEditor.DeleteSelection;
  Check('deleted', MOVE_SIZE - 3, STEP_POS, 3);
  AssertTrue('undo of deleting', FEditor.Undo);
  Check('deleting undone', MOVE_SIZE, MOVE_SIZE, 0);
  AssertTrue('redo of deleting', FEditor.Redo);
  Check('deleting redone', MOVE_SIZE - 3, STEP_POS, 3);
end;

initialization
  if GetEnvironmentVariable('TH_LONGTESTS') <> '' then
    RegisterTests([TTestUndoLong, TTestMoveLong]);
end.
