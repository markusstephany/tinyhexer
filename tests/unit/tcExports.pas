(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ the formats of File/Export, the command and its dialog }
unit tcExports;

{$mode delphi}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, uFormats, fdlgExport;

type
  TTestExports = class(TTestCase)
  private
    FType: Integer;
    FFolder: string;
    FMade: Boolean;
    procedure Script(const Name, Text: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SortedByGroup;
    procedure OtherScriptsLeftOut;
    procedure LimitsOfScript;
    procedure FindByNameAndPath;
    procedure DialogGraysOut;
    procedure DialogWithoutSelection;
    procedure ImportScripts;
    procedure ImportDialog;
    procedure Groups;
    procedure SettingLines;
    procedure SettingValues;
    procedure SettingsKept;
    procedure SettingsOfScript;
    procedure SettingsInDialog;
    procedure WrongSettingInDialog;
    procedure DialogKeepsSize;
  end;

implementation

uses
  Forms, Controls, StdCtrls, THScriptFiles, THButtons, THFields, uScript, uFormatSettings;

procedure TTestExports.SetUp;
begin
  FType := ScriptTypes[fwExport];
  ScriptTypes[fwExport] := RegisterScriptType('EXPORT');
  FFolder := ScriptsSubFolder(SCRIPTS_EXPORT);
  FMade := not DirectoryExists(FFolder);
  ForceDirectories(FFolder);
  Script('tce-a.ths', 'option title "AAA first"'#13#10'option opt1 "X|*.x"'#13#10 +
    'option opt2 "x"'#13#10'option target, export'#13#10);
end;

procedure TTestExports.TearDown;
var
  R: TSearchRec;
begin
  if FindFirst(FFolder + 'tce-*', faAnyFile, R) = 0 then
  begin
    repeat
      DeleteFile(FFolder + R.Name);
    until FindNext(R) <> 0;
    FindClose(R);
  end;
  if FMade then
    RemoveDir(FFolder);
  UnregisterScriptType(ScriptTypes[fwExport]);
  ScriptTypes[fwExport] := FType;
end;

procedure TTestExports.Script(const Name, Text: string);
begin
  with TFileStream.Create(FFolder + Name, fmCreate) do
  try
    WriteBuffer(Text[1], Length(Text));
  finally
    Free;
  end;
end;

procedure TTestExports.SortedByGroup;
var
  K: TFormatKinds;
  i: Integer;
begin
  K := FormatKinds(fwExport);
  i := IndexOfFormatKind(K, 'tce-a.ths');
  AssertEquals('AAA first', K[i].Title);
  AssertEquals('X|*.x', K[i].Filter);
  AssertEquals('x', K[i].Ext);
  AssertEquals('', K[i].Group);
  AssertTrue(K[i].CanSelection and K[i].CanClipboard);
  for i := 1 to High(K) do
    if K[i].Group = '' then
      AssertTrue(K[i].Title, (K[i - 1].Group <> '') or (AnsiCompareText(K[i - 1].Title, K[i].Title) <= 0))
    else
      AssertTrue(K[i].Title, AnsiCompareText(K[i - 1].Group + #1 + K[i - 1].Title, K[i].Group + #1 + K[i].Title) <= 0);
  AssertEquals('only scripts', -1, IndexOfFormatKind(K, 'html'));
  AssertEquals(-1, IndexOfFormatKind(K, ''));
end;

procedure TTestExports.OtherScriptsLeftOut;
begin
  Script('tce-b.ths', 'option title "B"'#13#10'option opt1 "X|*.x"'#13#10'option opt2 "x"'#13#10);
  Script('tce-c.txt', 'option target, export'#13#10);
  Script('tce-d.ths', 'option target, export'#13#10'goto nowhere'#13#10);
  AssertEquals(-1, IndexOfFormatKind(FormatKinds(fwExport), 'tce-b.ths'));
  AssertEquals(-1, IndexOfFormatKind(FormatKinds(fwExport), 'tce-c.txt'));
  AssertEquals(-1, IndexOfFormatKind(FormatKinds(fwExport), 'tce-d.ths'));
end;

procedure TTestExports.LimitsOfScript;
var
  K: TFormatKind;
begin
  Script('tce-l.ths', 'option title "L"'#13#10'option opt1 "X|*.x"'#13#10 +
    'option opt2 "x"'#13#10'option opt3 "NoClipboard"'#13#10'option target, export'#13#10);
  AssertTrue(FindFormatKind(fwExport, 'tce-l.ths', K));
  AssertTrue(K.CanSelection);
  AssertFalse(K.CanClipboard);
end;

procedure TTestExports.FindByNameAndPath;
var
  K: TFormatKind;
begin
  AssertTrue(FindFormatKind(fwExport, 'TCE-A.ths', K));
  // macros name the script with its path
  AssertTrue(FindFormatKind(fwExport, FFolder + 'tce-a.ths', K));
  AssertEquals(FFolder + 'tce-a.ths', K.Script);
  AssertEquals('x', K.Ext);
  AssertFalse(FindFormatKind(fwExport, 'rtf', K));
  AssertFalse(FindFormatKind(fwExport, '', K));
end;

procedure TTestExports.DialogGraysOut;
var
  K: TFormatKinds;
begin
  SetLength(K, 2);
  K[0].CanSelection := True;
  K[0].CanClipboard := True;
  with TdlgExport.Create(nil) do
  try
    Init(K, -1, True);
    AssertEquals('the first', 0, Format);
    AssertTrue(btnOK.Enabled and cbSelection.Checked and cbClip.Enabled);
    cbClip.Checked := True;
    ChooseFormat(1);
    AssertFalse('selection', cbSelection.Enabled or cbSelection.Checked);
    AssertFalse('clipboard', cbClip.Enabled or cbClip.Checked);
    // the choice comes back
    ChooseFormat(0);
    AssertTrue('back', cbSelection.Checked and cbClip.Checked);
  finally
    Free;
  end;
end;

procedure TTestExports.DialogWithoutSelection;
var
  K: TFormatKinds;
begin
  SetLength(K, 1);
  K[0].CanSelection := True;
  with TdlgExport.Create(nil) do
  try
    Init(K, 0, False);
    AssertFalse(cbSelection.Enabled or cbSelection.Checked);
  finally
    Free;
  end;
end;

procedure TTestExports.ImportScripts;
var
  K: TFormatKinds;
  Old: Integer;
  Old2: string;
begin
  Old := ScriptTypes[fwImport];
  Old2 := FFolder;
  ScriptTypes[fwImport] := RegisterScriptType('IMPORT');
  FFolder := ScriptsSubFolder(SCRIPTS_IMPORT);
  ForceDirectories(FFolder);
  try
    // no filter needed; without an extension it is left out
    Script('tce-i.ths', 'option title "I"'#13#10'option opt2 "hex, ihx"'#13#10'option target, import'#13#10);
    Script('tce-n.ths', 'option title "N"'#13#10'option target, import'#13#10);
    Script('tce-e.ths', 'option title "E"'#13#10'option opt2 "zzz"'#13#10'option target, export'#13#10);
    K := FormatKinds(fwImport);
    AssertEquals('only scripts', -1, IndexOfFormatKind(K, 'html'));
    AssertTrue(IndexOfFormatKind(K, 'tce-i.ths') >= 0);
    AssertEquals(-1, IndexOfFormatKind(K, 'tce-e.ths'));
    AssertEquals(IndexOfFormatKind(K, 'tce-i.ths'), IndexOfExt(K, '.IHX'));
    AssertEquals(-1, IndexOfExt(K, '.zzz'));
    AssertEquals(-1, IndexOfExt(K, ''));
  finally
    DeleteFile(FFolder + 'tce-i.ths');
    DeleteFile(FFolder + 'tce-n.ths');
    DeleteFile(FFolder + 'tce-e.ths');
    FFolder := Old2;
    UnregisterScriptType(ScriptTypes[fwImport]);
    ScriptTypes[fwImport] := Old;
  end;
end;

procedure TTestExports.ImportDialog;
var
  K: TFormatKinds;
begin
  SetLength(K, 2);
  with TdlgImport.Create(nil) do
  try
    AssertEquals('Import', Caption);
    Init(K, -1, False);
    AssertEquals('nothing chosen', -1, Format);
    AssertFalse(btnOK.Enabled or cbSelection.Visible or cbClip.Visible);
    ChooseFormat(1);
    AssertTrue(btnOK.Enabled);
  finally
    Free;
  end;
end;

procedure TTestExports.Groups;
var
  K: TFormatKinds;
begin
  Script('tce-g.ths', 'option title "Zz"'#13#10'option opt1 "X|*.x"'#13#10'option opt2 "x"'#13#10 +
    'option group, "AA"'#13#10'option target, export'#13#10);
  K := FormatKinds(fwExport);
  AssertEquals('groups first', 'tce-g.ths', K[0].Name);
  AssertEquals('', K[High(K)].Group);
  with TdlgExport.Create(nil) do
  try
    Init(K, -1, False);
    AssertTrue(cbFormat.IsHeading(0));
    AssertEquals('AA', cbFormat.Items[0]);
    AssertEquals('the format, not the heading', 1, cbFormat.ItemIndex);
    AssertEquals(0, Format);
    AssertTrue('Other', cbFormat.Items.IndexOf('Other') > cbFormat.Items.IndexOf('Hex dump'));
    ChooseFormat(High(K));
    AssertEquals(cbFormat.Items.Count - 1, cbFormat.ItemIndex);
  finally
    Free;
  end;
  // no heading if there are no groups
  with TdlgExport.Create(nil) do
  try
    Init(Copy(K, High(K), 1), -1, False);
    AssertEquals(1, cbFormat.Items.Count);
  finally
    Free;
  end;
end;

procedure TTestExports.SettingLines;
var
  L: TFormatSettingList;
  S: string;
begin
  L := nil;
  AssertTrue(AddFormatSetting(L, 'Width, choice 8|16 | 32, 16: Bits: per value'));
  AssertEquals('width', L[0].Name);
  AssertEquals('Bits: per value', L[0].Text);
  AssertEquals('8,16,32', string.Join(',', L[0].Choices));
  AssertEquals('16', L[0].Default);
  AssertTrue(AddFormatSetting(L, 'skip, number 0..0xFF, (none): Leave out'));
  AssertTrue((L[1].Default = '') and (L[1].Hint = 'none') and (L[1].Max = 255) and not L[1].OfFile);
  AssertTrue(AddFormatSetting(L, 'url, yesno, yes: Url'));
  AssertEquals('1', L[2].Default);
  AssertTrue(AddFormatSetting(L, 'desc, text, , file: Description'));
  AssertTrue((L[3].Default = '') and L[3].OfFile);
  AssertEquals('16||1|', string.Join('|', DefaultSettingValues(L)));
  for S in TStringArray.Create('width, text, : twice', 'a, text, x', 'a, text: x', 'a, text, x:', 'a, choice 1, 1: x',
    'a, choice 1|2, 3: x', 'a, choice 1||2, 1: x', 'a, number, 1: x', 'a, number 1..5, 6: x', 'a, number 5..1, 3: x',
    'a, number 1..5, : x', 'a, yesno, : x', 'a, yesno 1, 1: x', 'a, other, 1: x', 'a, text, x, y: x', '1a, text, x: x') do
    AssertFalse(S, AddFormatSetting(L, S));
  AssertEquals(4, Length(L));
end;

procedure TTestExports.SettingValues;
var
  L: TFormatSettingList;
  V: TStringArray;

  function Taken(const Arg: string): string;
  begin
    try
      TakeSettingValue(L, V, Arg);
      Result := string.Join('|', V);
    except
      on E: Exception do
        Result := E.Message;
    end;
  end;

begin
  L := nil;
  AddFormatSetting(L, 'order, choice Little|Big, little: Byte order');
  AddFormatSetting(L, 'skip, number 0..255, (none): Leave out');
  AddFormatSetting(L, 'url, yesno, no: Url');
  AddFormatSetting(L, 'desc, text, x: Description');
  V := DefaultSettingValues(L);
  AssertEquals('Little||0|x', string.Join('|', V));
  AssertEquals('Big||0|x', Taken('ORDER=big'));
  AssertEquals('Big|255|0|x', Taken('skip= 0xff'));
  AssertEquals('Big||0|x', Taken('skip='));
  AssertEquals('Big||1|x', Taken('url=yes'));
  AssertEquals('Big||1|a = "b", c', Taken('desc=a = "b", c'));
  AssertEquals('Unknown setting: big', Taken('big'));
  AssertEquals('Unknown setting: x=1', Taken('x=1'));
  AssertEquals('Byte order: "up" is not one of Little, Big', Taken('order=up'));
  AssertEquals('Leave out: "256" is not a number from 0 to 255', Taken('skip=256'));
  AssertEquals('Url: "maybe" is neither yes nor no', Taken('url=maybe'));
end;

procedure TTestExports.SettingsKept;
var
  L: TFormatSettingList;
  V: TStringArray;
  S: string;
begin
  L := nil;
  AddFormatSetting(L, 'width, choice 8|16, 8: Width');
  AddFormatSetting(L, 'start, number 0..9, (as in the editor), file: Start');
  AddFormatSetting(L, 'name, text, T: Name');
  V := TStringArray.Create('16', '5', 'a, "b"=c');
  S := SettingsToText(L, V);
  V := DefaultSettingValues(L);
  SettingsFromText(L, V, S);
  AssertEquals('not the one of the file', '16||a, "b"=c', string.Join('|', V));
  // of another version of the script
  V := DefaultSettingValues(L);
  SettingsFromText(L, V, 'width=64,gone=1,start=3');
  AssertEquals('8||T', string.Join('|', V));
end;

procedure TTestExports.SettingsOfScript;
var
  K: TFormatKind;
begin
  Script('tce-s.ths', 'option title "S"'#13#10'option opt1 "X|*.x"'#13#10'option opt2 "x"'#13#10 +
    'option setting, "width, choice 8|16, 8: Bits per value"'#13#10'option target, export'#13#10);
  AssertTrue(FindFormatKind(fwExport, 'tce-s.ths', K));
  AssertEquals(1, Length(K.Settings));
  AssertEquals('8', K.Values[0]);
  Script('tce-w.ths', 'option title "S"'#13#10'option opt1 "X|*.x"'#13#10'option opt2 "x"'#13#10 +
    'option setting, "width, choice 8|16, 9: Bits per value"'#13#10'option target, export'#13#10);
  AssertEquals('an error in the script', -1, IndexOfFormatKind(FormatKinds(fwExport), 'tce-w.ths'));
end;

// three formats: no settings, one of each kind, one
function KindsWithSettings: TFormatKinds;
begin
  Result := nil;
  SetLength(Result, 3);
  AddFormatSetting(Result[1].Settings, 'order, choice Little|Big, Big: Byte order');
  AddFormatSetting(Result[1].Settings, 'skip, number 0..255, (none): Leave out');
  AddFormatSetting(Result[1].Settings, 'url, yesno, yes: Url');
  AddFormatSetting(Result[1].Settings, 'desc, text, x: Description');
  Result[1].Values := DefaultSettingValues(Result[1].Settings);
  AddFormatSetting(Result[2].Settings, 'order, choice Little|Big, Little: Byte order');
  Result[2].Values := DefaultSettingValues(Result[2].Settings);
end;

function EditAt(Form: TForm; Index: Integer): TTHEdit;
var
  i: Integer;
begin
  for i := 0 to Form.ComponentCount - 1 do
    if Form.Components[i] is TTHEdit then
    begin
      if Index = 0 then
        Exit(TTHEdit(Form.Components[i]));
      Dec(Index);
    end;
  Result := nil;
end;

procedure TTestExports.SettingsInDialog;
var
  K: TFormatKinds;
begin
  K := KindsWithSettings;
  with TdlgExport.Create(nil) do
  try
    Init(K, 1, False);
    AssertEquals('none', EditAt(Pointer(cbFormat.Owner), 0).TextHint);
    AssertTrue(EditAt(Pointer(cbFormat.Owner), 0).Parent.Visible);
    EditAt(Pointer(cbFormat.Owner), 0).Text := '$10';
    // still there after another format
    ChooseFormat(0);
    AssertFalse(EditAt(Pointer(cbFormat.Owner), 0).Parent.Visible);
    ChooseFormat(1);
    AssertTrue(EditAt(Pointer(cbFormat.Owner), 0).Parent.Visible);
    ModalResult := mrOk;
    btnOKClick(nil);
    AssertEquals(mrOk, ModalResult);
    AssertEquals('Big|16|1|x', string.Join('|', K[1].Values));
    AssertEquals('only the chosen one', 'Little', K[2].Values[0]);
  finally
    Free;
  end;
end;

procedure TTestExports.WrongSettingInDialog;
var
  Setting: TFormatSetting;
  S: string;
begin
  // the message itself is shown by the dialog
  Setting := KindsWithSettings[1].Settings[1];
  S := 'abc';
  AssertFalse(CheckSettingValue(Setting, S));
  AssertEquals('Leave out: "abc" is not a number from 0 to 255', SettingError(Setting, S));
end;

procedure TTestExports.DialogKeepsSize;
var
  K: TFormatKinds;
  i, Shown: Integer;
begin
  K := KindsWithSettings;
  // as it opens: DoShow fits the height to what is to be seen
  Shown := 0;
  for i := 0 to 2 do
    with TdlgExport.Create(nil) do
    try
      Init(K, i, False);
      FitDialogHeight(Pointer(cbFormat.Owner));
      if i = 0 then
        Shown := ClientHeight;
      AssertEquals('the same with every format', Shown, ClientHeight);
      with EditAt(Pointer(cbFormat.Owner), 1) do
      begin
        AssertTrue('inside of the page', Top + Height <= Parent.Height);
        AssertTrue('above the footer', Parent.Parent.Top + Top + Height + 12 <= Shown - pnFooter.Height);
        AssertEquals('to the right edge', cbFormat.Width, Left + Width);
      end;
    finally
      Free;
    end;
  with TdlgExport.Create(nil) do
  try
    Init(Copy(K, 0, 1), 0, False);
    FitDialogHeight(Pointer(cbFormat.Owner));
    AssertTrue('no empty room without settings', ClientHeight < Shown - 80);
  finally
    Free;
  end;
end;

initialization
  RegisterTests([TTestExports]);

end.
