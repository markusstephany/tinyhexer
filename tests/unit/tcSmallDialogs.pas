(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ smaller dialogs of the program, not modal: edit bookmarks, new file with
  options, file as drive; the file of the position list }
unit tcSmallDialogs;

{$mode delphi}

interface

uses
  SysUtils, Classes, Controls, Forms, fpcunit, testregistry, fdlgEditBookmarks,
  fdlgNewFileAdvanced, fdlgOpenDiskImage, fdlgChooseWindow, fdlgPasteFormat, fdlgSimilarityComparison, fdlgPasteOverFile, fdlgOpenDisk,
  THPanels,
  ffmPosList, uUtils;

type
  TTestEditBookmarks = class(TTestCase)
  private
    FList: TBookmarkList;
    FDialog: TdlgEditBookmarks;
    // the names in the list view and in the result, "a,b / a,b"
    function Names: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ShowsFirst;
    procedure EditsOnlySelected;
    procedure MovesUpAndDown;
    procedure DeletesSelected;
    procedure DeletesAll;
    procedure KeysOfTheList;
    procedure EmptyList;
  end;

  TTestNewFile = class(TTestCase)
  published
    procedure RemembersFields;
    procedure RefusesBadSize;
  end;

  TTestImageDialog = class(TTestCase)
  private
    FFile: string;
    FDialog: TdlgOpenDiskImage;
    FInfo: TOpenDiskInfo;
    // makes the file, with Mark at Offset
    procedure Make(Size: Integer; const Mark: string = ''; Offset: Integer = 0);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SectorsOfTheFile;
    procedure KnowsCdImages;
    procedure TypedSectorSize;
    procedure OnlyFilesWithData;
  end;

  // what is shown instead of an empty list keeps the distances of the list
  TTestEmptyLists = class(TTestCase)
  published
    procedure Drives;
  end;

  TTestPosListFile = class(TTestCase)
  private
    // the main window shows it, there is none
    procedure Progress(const Value: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SaveAndLoad;
    procedure DamagedFile;
    procedure SelectedNumber;
    procedure SelectionStaysAtEntries;
    procedure FindByTyping;
  end;

  TTestChooseWindow = class(TTestCase)
  private
    FDialog: TdlgChooseWindow;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure OneOfThem;
    procedure SomeOfThem;
  end;

  TTestPasteFormat = class(TTestCase)
  private
    FDialog: TdlgPasteFormat;
    procedure Fill(Index: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure OffersTheLastOne;
    procedure HexOnlyForText;
    procedure InsideTheMargins;
  end;

  TTestSimilarityDialog = class(TTestCase)
  private
    FDialog: TdlgSimilarityComparison;
    function Bias(const Id, Text: string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure KnowsAllNumbers;
    procedure NeedsTypeAndNumber;
    procedure ReadsTheBias;
  end;

  TTestPasteOverFile = class(TTestCase)
  published
    procedure NeedsAPosition;
  end;

implementation

uses
  ComCtrls, LCLType, uDataConv, uDataFile, tcSettings, THDataTypes, THFloat80;

{ TTestEditBookmarks }

procedure TTestEditBookmarks.SetUp;
begin
  FList := TBookmarkList.Create;
  FList.Add('one', 1, 10, False);
  FList.Add('two', 2, 20, True);
  FList.Add('three', 3, 30, False);
  FDialog := TdlgEditBookmarks.Create(nil);
  FDialog.Position := poDesigned;
  FDialog.SetBounds(-3000, -3000, FDialog.Width, FDialog.Height);
  FDialog.SetBookmarks(FList);
  FDialog.Show;
end;

procedure TTestEditBookmarks.TearDown;
begin
  FDialog.Free;
  FList.Free;
end;

function TTestEditBookmarks.Names: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FDialog.lvItems.Items.Count - 1 do
    Result := Result + FDialog.lvItems.Items[i].Caption + ' ';
  Result := Result + '/';
  FDialog.GetBookmarks(FList);
  for i := 0 to FList.Count - 1 do
    Result := Result + ' ' + FList[i].Name;
end;

procedure TTestEditBookmarks.ShowsFirst;
begin
  AssertEquals('one two three / one two three', Names);
  AssertEquals('one', FDialog.edName.Text);
  AssertEquals(1, Int64(FDialog.edCPosition.Value));
  AssertEquals(10, Int64(FDialog.edCSelection.Value));
  AssertTrue('hex field', FDialog.cbHex.Checked);
  AssertFalse('the first cannot go up', FDialog.sbUp.Enabled);
  AssertTrue(FDialog.sbDown.Enabled);
  FDialog.lvItems.ItemIndex := 1;
  AssertEquals('two', FDialog.edName.Text);
  AssertFalse('character field', FDialog.cbHex.Checked);
end;

procedure TTestEditBookmarks.EditsOnlySelected;
begin
  FDialog.lvItems.ItemIndex := 1;
  FDialog.edName.Text := 'zwei';
  FDialog.edCPosition.Value := 77;
  FDialog.edCSelection.Value := 5;
  FDialog.cbHex.Checked := True;
  AssertEquals('one zwei three / one zwei three', Names);
  AssertEquals(77, FList[1].Position);
  AssertEquals(5, FList[1].Selection);
  AssertFalse(FList[1].Chars);
  AssertEquals('the others stay', 1, FList[0].Position);
  AssertEquals(30, FList[2].Selection);
end;

procedure TTestEditBookmarks.MovesUpAndDown;
begin
  FDialog.sbDown.Click;
  AssertEquals('two one three / two one three', Names);
  AssertEquals('stays selected', 1, FDialog.lvItems.ItemIndex);
  AssertEquals('one', FDialog.edName.Text);
  FDialog.sbDown.Click;
  AssertEquals('two three one / two three one', Names);
  AssertFalse('at the end', FDialog.sbDown.Enabled);
  FDialog.sbUp.Click;
  AssertEquals('two one three / two one three', Names);
  AssertEquals('with its values', 1, FList[1].Position);
end;

procedure TTestEditBookmarks.DeletesSelected;
begin
  FDialog.lvItems.ItemIndex := 1;
  FDialog.sbDel.Click;
  AssertEquals('one three / one three', Names);
  AssertTrue('one is selected', FDialog.lvItems.ItemIndex >= 0);
  AssertEquals('its fields', FList[FDialog.lvItems.ItemIndex].Name, FDialog.edName.Text);
  AssertEquals(FList[FDialog.lvItems.ItemIndex].Position, Int64(FDialog.edCPosition.Value));
  AssertTrue(FDialog.btnOK.Enabled);
end;

procedure TTestEditBookmarks.DeletesAll;
begin
  FDialog.lvItems.ItemIndex := 2;
  FDialog.sbDel.Click;
  FDialog.sbDel.Click;
  FDialog.sbDel.Click;
  AssertEquals('/', Names);
  AssertFalse('nothing to edit', FDialog.edName.Enabled or FDialog.edCPosition.Enabled or
    FDialog.sbDel.Enabled or FDialog.sbUp.Enabled or FDialog.sbDown.Enabled);
  AssertTrue('the empty list can be taken', FDialog.btnOK.Enabled);
end;

procedure TTestEditBookmarks.KeysOfTheList;
var
  Key: Word;
begin
  Key := VK_DOWN;
  FDialog.lvItems.OnKeyDown(nil, Key, [ssCtrl]);
  AssertEquals('used up', 0, Key);
  AssertEquals('two one three / two one three', Names);
  Key := VK_UP;
  FDialog.lvItems.OnKeyDown(nil, Key, [ssCtrl]);
  AssertEquals('one two three / one two three', Names);
  Key := VK_UP;
  FDialog.lvItems.OnKeyDown(nil, Key, []);
  AssertEquals('the list moves its cursor itself', VK_UP, Key);
  Key := VK_DELETE;
  FDialog.lvItems.OnKeyDown(nil, Key, []);
  AssertEquals('two three / two three', Names);
end;

procedure TTestEditBookmarks.EmptyList;
var
  Key: Word;
begin
  FList.Clear;
  FDialog.SetBookmarks(FList);
  FDialog.lvItemsClick(nil);
  Key := VK_DELETE;
  FDialog.lvItems.OnKeyDown(nil, Key, []);
  FDialog.edName.Text := 'x';
  AssertEquals('/', Names);
end;

{ TTestNewFile }

procedure TTestNewFile.RemembersFields;
var
  Scope: TConfigScope;
  D: TdlgNewFileAdvanced;
  i: Integer;
begin
  UseSettings(GetTempDir + 'th_newfile_test.json', Scope);
  try
    for i := 1 to 2 do
    begin
      D := TdlgNewFileAdvanced.Create(nil);
      try
        D.Position := poDesigned;
        D.SetBounds(-3000, -3000, D.Width, D.Height);
        D.FormShow(nil);
        if i = 1 then
        begin
          AssertEquals('default size', 2048, Int64(D.edFileSize.Value));
          AssertEquals(0, D.cbMode.ItemIndex);
          D.edFileSize.Value := 5000000000;
          D.edFillByte.Value := 255;
          D.cbMode.ItemIndex := 2;
          D.cbFixedSize.Checked := True;
          D.cbSwapNibbles.Checked := True;
          D.btnOKClick(nil);
        end
        else
        begin
          AssertEquals(5000000000, Int64(D.edFileSize.Value));
          AssertEquals(255, Int64(D.edFillByte.Value));
          AssertEquals(2, D.cbMode.ItemIndex);
          AssertTrue(D.cbFixedSize.Checked and D.cbSwapNibbles.Checked);
        end;
      finally
        D.Free;
      end;
    end;
  finally
    EndSettings(Scope);
  end;
end;

procedure TTestNewFile.RefusesBadSize;
var
  Scope: TConfigScope;
  D: TdlgNewFileAdvanced;
  Error: string;
begin
  UseSettings(GetTempDir + 'th_newfile_test.json', Scope);
  D := TdlgNewFileAdvanced.Create(nil);
  try
    D.Position := poDesigned;
    D.SetBounds(-3000, -3000, D.Width, D.Height);
    D.Show;
    D.edFileSize.Value := -1;
    D.ModalResult := mrOK;
    Error := '';
    try
      D.btnOKClick(nil);
    except
      on E: Exception do
        Error := E.Message;
    end;
    AssertTrue('refused', Error <> '');
    AssertEquals('stays open', mrNone, D.ModalResult);
    D.Hide;
  finally
    D.Free;
    EndSettings(Scope);
  end;
end;

{ TTestImageDialog }

procedure TTestImageDialog.SetUp;
begin
  FFile := GetTempDir + 'th_image_test.img';
  FInfo := Default(TOpenDiskInfo);
  FDialog := TdlgOpenDiskImage.Create(nil);
end;

procedure TTestImageDialog.TearDown;
begin
  FDialog.Free;
  DeleteFile(FFile);
end;

procedure TTestImageDialog.Make(Size: Integer; const Mark: string; Offset: Integer);
var
  F: TFileStream;
begin
  F := TFileStream.Create(FFile, fmCreate);
  try
    F.Size := Size;
    F.Position := Offset;
    if Mark <> '' then
      F.WriteBuffer(Mark[1], Length(Mark));
  finally
    F.Free;
  end;
end;

function EmptyStateOf(Form: TForm): TTHEmptyState;
var
  i: Integer;
begin
  Result := nil;
  // not by parent: on a small screen the controls are in a scroll box
  for i := 0 to Form.ComponentCount - 1 do
    if Form.Components[i] is TTHEmptyState then
      Result := TTHEmptyState(Form.Components[i]);
end;

procedure TTestEmptyLists.Drives;
var
  D: TdlgOpenDisk;
  E: TTHEmptyState;
begin
  D := TdlgOpenDisk.Create(nil, False);
  try
    D.Position := poDesigned;
    D.SetBounds(-3000, -3000, D.Width, D.Height);
    D.Show;
    D.FormActivate(nil); // without a desktop nothing activates it
    E := EmptyStateOf(D);
    AssertTrue(E <> nil);
    // there may be drives in the list
    D.lvItems.Visible := False;
    E.Visible := True;
    Application.ProcessMessages;
    AssertEquals('right', E.Parent.ClientWidth - D.lbDrives.Left, E.BoundsRect.Right);
    AssertEquals('bottom', D.Label1.Top - 16, E.BoundsRect.Bottom);
  finally
    D.Free;
  end;
end;

procedure TTestImageDialog.SectorsOfTheFile;
begin
  Make(1024);
  AssertTrue(FDialog.CalcDiskImage(FFile, FInfo));
  AssertEquals(512, FInfo.BytesPerSector);
  AssertEquals('last sector', 1, FInfo.LastSector);
  AssertEquals(FFile, FInfo.Device);
  Make(1025);
  AssertTrue(FDialog.CalcDiskImage(FFile, FInfo));
  AssertEquals('the rest is a sector too', 2, FInfo.LastSector);
  FInfo.BytesPerSector := 256;
  FDialog.CalcLastSector(FInfo);
  AssertEquals(4, FInfo.LastSector);
end;

procedure TTestImageDialog.KnowsCdImages;
begin
  Make($9100, 'CD001', $8001);
  AssertTrue(FDialog.CalcDiskImage(FFile, FInfo));
  AssertEquals('iso', 2048, FInfo.BytesPerSector);
  Make($9100, 'CD001', $8000);
  AssertTrue(FDialog.CalcDiskImage(FFile, FInfo));
  AssertEquals('not at this place', 512, FInfo.BytesPerSector);
end;

procedure TTestImageDialog.TypedSectorSize;
var
  First: Int64;
begin
  Make(12288);
  FDialog.CalcDiskImage(FFile, FInfo);
  FDialog.cbSectorSize.ItemIndex := -1;
  FDialog.cbSectorSize.Text := '3 KByte';
  FDialog.cbSectorSizeClick(nil);
  FDialog.edFSec.Value := 2;
  First := 0;
  FInfo := FDialog.GetDiskImage(First);
  AssertEquals(3072, FInfo.BytesPerSector);
  AssertEquals(3, FInfo.LastSector);
  AssertEquals('only the start position', 2, First);
  AssertEquals('of the whole image', 0, FInfo.FirstSector);
  FDialog.cbSectorSize.Text := 'nonsense';
  FDialog.cbSectorSizeClick(nil);
  AssertEquals('default', 512, FDialog.GetDiskImage(First).BytesPerSector);
end;

procedure TTestImageDialog.OnlyFilesWithData;
begin
  AssertFalse('missing', FDialog.CalcDiskImage(FFile, FInfo));
  Make(0);
  AssertFalse('empty', FDialog.CalcDiskImage(FFile, FInfo));
  FDialog.edFileName.Text := FFile;
  AssertFalse(FDialog.btnOK.Enabled);
  Make(1);
  FDialog.edFileName.Text := '';
  FDialog.edFileName.Text := FFile;
  AssertTrue(FDialog.btnOK.Enabled);
end;

{ TTestChooseWindow }

procedure TTestChooseWindow.SetUp;
var
  i: Integer;
begin
  FDialog := TdlgChooseWindow.Create(nil);
  FDialog.Position := poDesigned;
  FDialog.SetBounds(-3000, -3000, FDialog.Width, FDialog.Height);
  for i := 0 to 2 do
    FDialog.lvItems.Items.Add.Caption := Chr(Ord('a') + i);
end;

procedure TTestChooseWindow.TearDown;
begin
  FDialog.Free;
end;

procedure TTestChooseWindow.OneOfThem;
begin
  FDialog.MultiSelect := False;
  FDialog.Show;
  AssertEquals('', FDialog.GetSelected);
  AssertFalse('nothing chosen', FDialog.btnOK.Enabled);
  FDialog.lvItems.ItemIndex := 1;
  AssertEquals('b', FDialog.GetSelected);
  AssertTrue('chosen', FDialog.btnOK.Enabled);
  FDialog.lvItems.ItemIndex := 2;
  AssertEquals('c', FDialog.GetSelected);
  AssertTrue('another one', FDialog.btnOK.Enabled);
end;

procedure TTestChooseWindow.SomeOfThem;
var
  Key: Char;
begin
  FDialog.MultiSelect := True;
  FDialog.Show;
  Key := #1; // ctrl+a
  FDialog.lvItemsKeyPress(nil, Key);
  AssertEquals('key used', 0, Ord(Key));
  AssertTrue('all', FDialog.IsSelected(0) and FDialog.IsSelected(1) and FDialog.IsSelected(2));
  AssertTrue(FDialog.btnOK.Enabled);
  FDialog.lvItems.Items[1].Selected := False;
  AssertTrue('two are left', FDialog.btnOK.Enabled);
  FDialog.lvItems.Items[0].Selected := False;
  FDialog.lvItems.Items[2].Selected := False;
  AssertFalse('none', FDialog.btnOK.Enabled);
end;

{ TTestPasteFormat }

procedure TTestPasteFormat.SetUp;
begin
  FDialog := TdlgPasteFormat.Create(nil);
  FDialog.Position := poDesigned;
  FDialog.SetBounds(-3000, -3000, FDialog.Width, FDialog.Height);
end;

procedure TTestPasteFormat.TearDown;
begin
  FDialog.Free;
end;

procedure TTestPasteFormat.Fill(Index: Integer);
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.Add('Bitmap');
    Names.AddObject('Text', TObject(1));
    Names.Add('Unicode Text');
    FDialog.Fill(Names, Index, True);
  finally
    Names.Free;
  end;
  FDialog.Show;
end;

procedure TTestPasteFormat.OffersTheLastOne;
begin
  Fill(2);
  AssertEquals(3, FDialog.lvFormats.Items.Count);
  AssertEquals('Unicode Text', FDialog.lvFormats.Selected.Caption);
  AssertTrue('ok', FDialog.btnOK.Enabled);
  AssertTrue('the keys go to the list', FDialog.ActiveControl = FDialog.lvFormats);
  FDialog.lvFormats.Selected := nil;
  AssertFalse('nothing chosen', FDialog.btnOK.Enabled);
  AssertFalse('no text', FDialog.cbHexText.Enabled);
end;

procedure TTestPasteFormat.HexOnlyForText;
begin
  Fill(0);
  AssertTrue('as set', FDialog.cbHexText.Checked);
  AssertFalse('bitmap', FDialog.cbHexText.Enabled);
  FDialog.lvFormats.ItemIndex := 1;
  AssertTrue('text', FDialog.cbHexText.Enabled);
  FDialog.lvFormats.ItemIndex := 2;
  AssertFalse('unicode text', FDialog.cbHexText.Enabled);
end;

procedure TTestPasteFormat.InsideTheMargins;
begin
  Fill(0);
  with FDialog do
  begin
    AssertEquals('left', 20, lvFormats.Left);
    AssertEquals('right', 20, ClientWidth - lvFormats.Left - lvFormats.Width);
    AssertEquals('top', 18, lvFormats.Top);
    AssertTrue('list and check box', cbHexText.Top >= lvFormats.Top + lvFormats.Height + 12);
    AssertTrue('check box and buttons', cbHexText.Top + cbHexText.Height + 12 <= pnFooter.Top);
  end;
end;

{ TTestSimilarityDialog }

procedure TTestSimilarityDialog.SetUp;
begin
  FDialog := TdlgSimilarityComparison.Create(nil);
end;

procedure TTestSimilarityDialog.TearDown;
begin
  FDialog.Free;
end;

procedure TTestSimilarityDialog.KnowsAllNumbers;
var
  i: Integer;
begin
  AssertTrue('none chosen', FDialog.CType = nil);
  for i := 0 to DataTypeCount - 1 do
    if DataTypes(i) is TNumberType then
    begin
      FDialog.CType := TNumberType(DataTypes(i));
      AssertTrue(DataTypes(i).Id, FDialog.CType = DataTypes(i));
    end;
end;

procedure TTestSimilarityDialog.NeedsTypeAndNumber;
begin
  FDialog.edmaxdev.Text := '5';
  AssertFalse('no type', FDialog.btnOK.Enabled);
  FDialog.CType := TNumberType(FindDataType('u8'));
  AssertTrue('both', FDialog.btnOK.Enabled);
  FDialog.edmaxdev.Text := 'x y';
  AssertFalse('no number', FDialog.btnOK.Enabled);
  FDialog.edmaxdev.Text := '';
  AssertFalse('empty', FDialog.btnOK.Enabled);
end;

function TTestSimilarityDialog.Bias(const Id, Text: string): string;
begin
  FDialog.CType := TNumberType(FindDataType(Id));
  FDialog.edmaxdev.Text := Text;
  AssertTrue(Text, FDialog.btnOK.Enabled);
  Str(F80ToDouble(FDialog.CValue): 0: 2, Result);
end;

procedure TTestSimilarityDialog.ReadsTheBias;
begin
  AssertEquals('3.00', Bias('u8', '3'));
  AssertEquals('without sign', '3.00', Bias('u8', '-3'));
  AssertEquals('whole numbers', '3.00', Bias('u16', '2' + FormatSettings.DecimalSeparator + '7'));
  AssertEquals('floats', '2.70', Bias('float64', '2' + FormatSettings.DecimalSeparator + '7'));
  AssertEquals('hex', '16.00', Bias('u32', '0x10'));
end;

{ TTestPasteOverFile }

procedure TTestPasteOverFile.NeedsAPosition;
var
  D: TdlgPasteOverFile;
begin
  D := TdlgPasteOverFile.Create(nil);
  try
    D.edCStart.Text := '0x10';
    AssertTrue('hex', D.btnOK.Enabled);
    AssertEquals(16, Int64(D.edCStart.Value));
    D.edCStart.Text := '';
    AssertFalse('empty', D.btnOK.Enabled);
    D.edCStart.Text := '12';
    AssertTrue('decimal', D.btnOK.Enabled);
    D.edCStart.Text := '1 2 x';
    AssertFalse('no number', D.btnOK.Enabled);
  finally
    D.Free;
  end;
end;

{ TTestPosListFile }

procedure TTestPosListFile.SetUp;
begin
  LShowProgress := Progress;
end;

procedure TTestPosListFile.TearDown;
begin
  LShowProgress := nil;
end;

procedure TTestPosListFile.Progress(const Value: Integer);
begin
end;

procedure TTestPosListFile.SaveAndLoad;
var
  F: string;
  D, E: TfmPosList;
begin
  F := GetTempDir + 'th_poslist.thpl';
  D := TfmPosList.Create(nil);
  E := TfmPosList.Create(nil);
  try
    D.AddPosition(5, 0);
    D.AddPosition($123456789, 7);
    D.Description := 'some text';
    D.SaveToFile(F);
    E.LoadFromFile(F);
    AssertEquals(2, E.Count);
    AssertEquals(Int64($123456789), E.Items[1].Value);
    AssertEquals(7, E.Items[1].Tag);
    AssertEquals('some text', Trim(E.Description));
  finally
    D.Free;
    E.Free;
    DeleteFile(F);
  end;
end;

{ a number that is not there is a wrong index, not an access violation }
procedure TTestPosListFile.SelectedNumber;
var
  D: TfmPosList;

  procedure Refused(Index: Integer; Write: Boolean);
  begin
    try
      if Write then
        D.Selected[Index] := True
      else
        D.Selected[Index];
    except
      on E: EListError do
        Exit;
    end;
    Fail(IntToStr(Index));
  end;

begin
  D := TfmPosList.Create(nil);
  try
    Refused(0, False);
    D.AddPosition(5, 0);
    Refused(1, False);
    Refused(1, True);
    Refused(-2, False);
    AssertFalse(D.Selected[-1]);
    D.Selected[0] := True;
    AssertTrue(D.Selected[0]);
  finally
    D.Free;
  end;
end;

{ the list view knows only numbers: after a change of the list the same entries
  have to be selected, else Delete removes others }
procedure TTestPosListFile.SelectionStaysAtEntries;
var
  D: TfmPosList;
  i: Integer;

  procedure Check(const Step, All, Selected: string);
  var
    k: Integer;
    sA, sS: string;
  begin
    sA := '';
    sS := '';
    for k := 0 to D.Count - 1 do
    begin
      sA := sA + ' ' + IntToStr(D.Items[k].Value);
      if D.Selected[k] then
        sS := sS + ' ' + IntToStr(D.Items[k].Value);
    end;
    AssertEquals(Step, All, Trim(sA));
    AssertEquals(Step + ', selected', Selected, Trim(sS));
  end;

begin
  D := TfmPosList.Create(nil);
  try
    D.HandleNeeded;
    D.lvPositions.HandleNeeded;
    for i := 1 to 5 do
      D.AddPosition(i * 10, 0);
    D.Selected[1] := True;
    D.Selected[2] := True;
    D.AddPosition(5, 0);
    Check('add', '5 10 20 30 40 50', '20 30');
    D.AddPosition(20, 0);
    Check('add again', '5 10 20 30 40 50', '20 30');
    D.ShiftSelected(100);
    Check('shift', '5 10 40 50 120 130', '120 130');
    D.ShiftSelected(-125);
    Check('shift back', '-5 5 10 40 50', '-5 5');
    D.DeleteSelected;
    Check('delete', '10 40 50', '');
    D.DeleteSelected;
    Check('nothing selected', '10 40 50', '');
    // many at once: shown at the end, the selection stays
    D.Selected[1] := True;
    D.BeginUpdate;
    D.AddPosition(20, 0);
    D.BeginUpdate;
    D.AddPosition(60, 3);
    D.EndUpdate;
    AssertEquals('not shown yet', 3, D.lvPositions.Items.Count);
    D.EndUpdate;
    Check('together', '10 20 40 50 60', '40');
    D.Selected[4] := True;
    AssertEquals('text', D.ItemAsString(2) + #13#10 + D.ItemAsString(4), D.SelectedText);
    // the difference does not fit into 64 bits
    D.Clear;
    D.AddPosition(High(Int64), 0);
    D.AddPosition(-5, 0);
    D.AddPosition(5, 0);
    Check('order', '-5 5 9223372036854775807', '');
  finally
    D.Free;
  end;
end;

procedure TTestPosListFile.FindByTyping;
var
  D: TfmPosList;

  function Find(const Text: string; Start: Integer; Wrap: Boolean): Integer;
  begin
    Result := -1;
    D.lvPositionsDataFind(D.lvPositions, ifPartialString, Text, Point(0, 0), nil,
      Start, sdAll, Wrap, Result);
  end;

begin
  D := TfmPosList.Create(nil);
  try
    AssertEquals('empty', -1, Find('1', 0, True));
    D.AddPosition(1, 0);
    AssertEquals('one entry', -1, Find('z', 0, True));
    D.AddPosition(2, 0);
    D.AddPosition(3, 0);
    AssertEquals('from the start', -1, Find('z', 0, True));
    AssertEquals('last', 2, Find(Number2String(3), 2, True));
    AssertEquals('wrapped', 0, Find(Number2String(1), 1, True));
    AssertEquals('behind the last', 0, Find(Number2String(1), 3, True));
    AssertEquals('not wrapped', -1, Find(Number2String(1), 1, False));
  finally
    D.Free;
  end;
end;

{ a damaged file is refused before anything is changed }
procedure TTestPosListFile.DamagedFile;
const
  HEAD = '{"TinyHexer":"position list","version":1,"positions":[';
  BAD: array[0..6] of string = ('', #3#$DE#$0F#$F0#0#0#0#0, HEAD, HEAD + '5]}', HEAD + '[5]]}',
    HEAD + '[1,2],[5,"a"]]}', HEAD + '[1,2.5]]}');
var
  F, Data: string;
  D: TfmPosList;
  Done: Boolean;
begin
  F := GetTempDir + 'th_poslist_bad.thpl';
  D := TfmPosList.Create(nil);
  try
    D.AddPosition(5, 0);
    for Data in BAD do
    begin
      with TFileStream.Create(F, fmCreate) do
      try
        if Data <> '' then
          WriteBuffer(Data[1], Length(Data));
      finally
        Free;
      end;
      Done := False;
      try
        D.LoadFromFile(F);
        Done := True;
      except
        on E: EDataFile do
          AssertTrue(E.Message, Pos(F, E.Message) > 0);
      end;
      AssertFalse(Data, Done);
      AssertEquals(Data, 1, D.Count);
    end;
  finally
    D.Free;
    DeleteFile(F);
  end;
end;

initialization
  RegisterTests([TTestEditBookmarks, TTestNewFile, TTestImageDialog, TTestEmptyLists, TTestChooseWindow, TTestPasteFormat,
    TTestSimilarityDialog, TTestPasteOverFile, TTestPosListFile]);

end.
