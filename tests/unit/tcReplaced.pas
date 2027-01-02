(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the sorted positions of the position
  list, editor properties from a text, memory in small steps, the size of text
  fields in script windows, metafiles }
unit tcReplaced;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Forms, Graphics, fpcunit, testregistry;

type
  TTestPositions = class(TTestCase)
  published
    procedure SortedWithoutDuplicates;
    procedure FindsPlace;
    procedure WrongIndex;
    procedure Million;
  end;

  TTestEditorProperties = class(TTestCase)
  published
    procedure WrittenAndRead;
    procedure NamesAndNumbers;
    procedure InvalidValues;
  end;

  TTestReplacedParts = class(TTestCase)
  published
    procedure MemoryInSmallSteps;
    procedure TextFieldSize;
    procedure MetafileSize;
  end;

implementation

uses
  StdCtrls, uTaggedPositions, THHexEditor, THHexEditorEx, LclMetafile, uScriptControls;

{ TTestPositions }

procedure TTestPositions.SortedWithoutDuplicates;
var
  L: TTaggedPositions;
begin
  L := TTaggedPositions.Create;
  try
    AssertEquals('first', 0, L.Add(5, 2));
    AssertEquals('smaller tag', 0, L.Add(5, 1));
    AssertEquals('largest', 2, L.Add(High(Int64)));
    AssertEquals('smallest', 0, L.Add(Low(Int64)));
    AssertEquals('there already', 2, L.Add(5, 2));
    AssertEquals('count', 4, L.Count);
    L.Delete(1);
    AssertEquals('deleted', 3, L.Count);
    AssertEquals('value', 5, L[1].Value);
    AssertEquals('tag', 2, L[1].Tag);
    L.Clear;
    AssertEquals('cleared', 0, L.Count);
  finally
    L.Free;
  end;
end;

procedure TTestPositions.FindsPlace;
var
  L: TTaggedPositions;
  E: TTaggedInt64;
  i: Integer;

  function Find(const Value, Tag: Int64): Boolean;
  begin
    E.Value := Value;
    E.Tag := Tag;
    Result := L.Find(E, i);
  end;

begin
  L := TTaggedPositions.Create;
  try
    AssertFalse('empty', Find(1, 0));
    AssertEquals('empty', 0, i);
    L.Add(30);
    L.Add(10);
    L.Add(20, 7);
    AssertTrue('there', Find(20, 7));
    AssertEquals('there', 1, i);
    AssertFalse('other tag', Find(20, 8));
    AssertEquals('other tag', 2, i);
    AssertFalse('behind', Find(31, 0));
    AssertEquals('behind', 3, i);
  finally
    L.Free;
  end;
end;

procedure TTestPositions.WrongIndex;
var
  L: TTaggedPositions;
  Raised: Integer;
begin
  Raised := 0;
  L := TTaggedPositions.Create;
  try
    L.Add(1);
    try
      L.Delete(1);
    except
      on ERangeError do
        Inc(Raised);
    end;
    try
      if L[-1].Value = 0 then
        Fail('read');
    except
      on ERangeError do
        Inc(Raised);
    end;
    AssertEquals(2, Raised);
    AssertEquals(1, L.Count);
  finally
    L.Free;
  end;
end;

{ in any order, as a search or a file may give them }
procedure TTestPositions.Million;
const
  COUNT = 1000000;
  PRIME = 1000003;
var
  L: TTaggedPositions;
  i: Integer;
  Time: QWord;
begin
  L := TTaggedPositions.Create;
  try
    Time := GetTickCount64;
    for i := 0 to COUNT - 1 do
      L.Add(Int64(i) * 7919 mod PRIME);
    for i := 0 to 999 do
      L.Add(Int64(i) * 7919 mod PRIME);
    AssertEquals(COUNT, L.Count);
    for i := 1 to L.Count - 1 do
      if L[i - 1].Value >= L[i].Value then
        Fail('order at ' + IntToStr(i));
    AssertTrue('time', GetTickCount64 - Time < 10000);
  finally
    L.Free;
  end;
end;

{ TTestEditorProperties }

function PropertyLine(const AName, AText: string): string;
var
  i: Integer;
begin
  for i := Low(TH_PUBLIC_PROPS) to High(TH_PUBLIC_PROPS) do
    if TH_PUBLIC_PROPS[i] = AName then
      Exit('#' + IntToStr(i) + '=' + AText);
  raise Exception.Create(AName);
end;

function NewEditor(AForm: TForm): TTHHexEditorEx;
begin
  Result := TTHHexEditorEx.Create(AForm);
  Result.Parent := AForm;
end;

procedure TTestEditorProperties.WrittenAndRead;
var
  F: TForm;
  A, B: TTHHexEditorEx;
  S: string;
begin
  F := TForm.CreateNew(nil);
  try
    A := NewEditor(F);
    B := NewEditor(F);
    A.BytesPerColumn := 4;
    A.InsertMode := not A.InsertMode;
    A.Colors.Offset := $123456;
    A.PrintFont.Style := [fsBold, fsUnderline];
    A.MaskChar := '#';
    A.BackupExtension := '.sicher'#$C3#$BC;
    S := A.PropertiesAsString;
    AssertTrue('different', S <> B.PropertiesAsString);
    B.PropertiesAsString := S;
    AssertEquals(S, B.PropertiesAsString);
  finally
    F.Free;
  end;
end;

procedure TTestEditorProperties.NamesAndNumbers;
var
  F: TForm;
  E: TTHHexEditorEx;
begin
  F := TForm.CreateNew(nil);
  try
    E := NewEditor(F);
    E.PropertiesAsString := PropertyLine('SwapNibbles', 'True');
    AssertTrue('True', E.SwapNibbles);
    E.PropertiesAsString := PropertyLine('SwapNibbles', '0');
    AssertFalse('0', E.SwapNibbles);
    E.PropertiesAsString := PropertyLine('PrintFont.Style', '[fsItalic]');
    AssertTrue('names', E.PrintFont.Style = [fsItalic]);
    E.PropertiesAsString := PropertyLine('PrintFont.Style', '1');
    AssertTrue('number', E.PrintFont.Style = [fsBold]);
  finally
    F.Free;
  end;
end;

procedure TTestEditorProperties.InvalidValues;
var
  F: TForm;
  E: TTHHexEditorEx;

  procedure Check(const AName, AText: string);
  var
    Raised: Boolean;
  begin
    Raised := False;
    try
      E.PropertiesAsString := PropertyLine(AName, AText);
    except
      Raised := True;
    end;
    AssertTrue(AName + ' ' + AText, Raised);
  end;

begin
  F := TForm.CreateNew(nil);
  try
    E := NewEditor(F);
    Check('PrintFont.Style', '4096');
    Check('PrintFont.Charset', '256');
    Check('SwapNibbles', 'perhaps');
    Check('SwapNibbles', '7');
  finally
    F.Free;
  end;
end;

{ TTestReplacedParts }

type
  TStreamAccess = class(TTHMemoryStream);

{ one byte more needs one step more, not a quarter of the data; the data stay }
procedure TTestReplacedParts.MemoryInSmallSteps;
const
  STEP = $8000;
var
  S: TTHMemoryStream;
begin
  S := TTHMemoryStream.Create;
  try
    S.Size := 100 * STEP;
    PByte(S.Memory)[100 * STEP - 1] := 77;
    AssertEquals('full', 100 * STEP, TStreamAccess(S).Capacity);
    S.Size := 100 * STEP + 1;
    AssertEquals('one step', 101 * STEP, TStreamAccess(S).Capacity);
    AssertEquals('kept', 77, PByte(S.Memory)[100 * STEP - 1]);
    S.Size := 1;
    AssertEquals('smaller', STEP, TStreamAccess(S).Capacity);
    S.Clear;
    AssertEquals('empty', 0, TStreamAccess(S).Capacity);
    AssertTrue('freed', S.Memory = nil);
  finally
    S.Free;
  end;
end;

procedure TTestReplacedParts.TextFieldSize;
var
  T: TScriptStatic;
  OneLine, Right: Integer;
begin
  // without a parent
  T := TScriptStatic.Create(nil);
  try
    T.Caption := 'text';
    OneLine := T.Height;
    AssertTrue('size', (T.Width > 0) and (OneLine > 0));
    T.Caption := 'text'#13#10'text';
    AssertEquals('two lines', 2 * OneLine, T.Height);
    T.Alignment := taRightJustify;
    Right := T.Left + T.Width;
    T.Caption := 'a much longer text';
    AssertEquals('right edge', Right, T.Left + T.Width);
    T.Caption := '';
    AssertEquals('empty', OneLine, T.Height);
  finally
    T.Free;
  end;
end;

procedure TTestReplacedParts.MetafileSize;
var
  M: TMetaFile;
  C: TMetaFileCanvas;
  H: TEnhMetaHeader;
  Want: Integer;
  DC: HDC;
begin
  M := TMetaFile.Create;
  try
    M.Width := 200;
    M.Height := 100;
    C := TMetaFileCanvas.Create(M, 0);
    try
      C.Rectangle(10, 10, 50, 50);
    finally
      C.Free;
    end;
    AssertTrue('made', M.Handle <> 0);
    AssertTrue('header', GetEnhMetaFileHeader(M.Handle, SizeOf(H), @H) <> 0);
    DC := GetDC(0);
    Want := MulDiv(200, GetDeviceCaps(DC, HORZSIZE) * 100, GetDeviceCaps(DC, HORZRES));
    ReleaseDC(0, DC);
    AssertEquals('frame', Want, H.rclFrame.Right - H.rclFrame.Left);
  finally
    M.Free;
  end;
end;

initialization
  RegisterTest(TTestPositions);
  RegisterTest(TTestEditorProperties);
  RegisterTest(TTestReplacedParts);
end.
