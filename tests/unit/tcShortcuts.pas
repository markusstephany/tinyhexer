(*
  Tiny Hexer - tests of the shortcut field, the shortcuts page, the edit menu
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit tcShortcuts;

{$mode delphi}

interface

uses
  Windows, Classes, Forms, Menus, StdCtrls, fpcunit, testregistry, THShortcutEdit,
  THFields, THEditMenu, uMacro, uGlobalOptions, fraSetShortcuts;

type
  TTestShortcutEdit = class(TTestCase)
  private
    FForm: TForm;
    FEdit: TTHShortcutEdit;
    FCount: Integer;
    procedure Changed(Sender: TObject);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EnglishText;
    procedure TakesKeys;
    procedure KeysOfTheDialog;
    procedure CharactersStay;
    procedure Backspace;
    procedure ByMessage;
  end;

  TTestShortcutPage = class(TTestCase)
  private
    FForm: TForm;
    FPage: TShortcutSettings;
    FOptions: TGlobalOptions;
    FTaken: Boolean;
    procedure Add(const Menu, Command: string; Now, Default: TShortCut);
    procedure Take(List: TStrings);
    function Shown(Row: Integer): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure SearchFindsAllColumns;
    procedure SearchKeepsTheChosen;
    procedure DoubledIsMarked;
    procedure DoubledWarns;
    procedure ResetOne;
    procedure NothingFound;
    procedure ApplyGivesAll;
  end;

  TTestEditMenu = class(TTestCase)
  private
    FForm: TForm;
    FEdit: TTHEdit;
    function Possible: string;
    function ItemOf(const Caption: string): TMenuItem;
    procedure Click(const Caption: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure WhatIsPossible;
    procedure ReadOnlyField;
    procedure PasswordField;
    procedure Commands;
    procedure FieldIsGone;
  end;

implementation

uses
  SysUtils, LCLType, LMessages, Controls, THThemeCore;

{ TTestShortcutEdit }

procedure TTestShortcutEdit.Changed(Sender: TObject);
begin
  Inc(FCount);
end;

procedure TTestShortcutEdit.SetUp;
begin
  FCount := 0;
  FForm := TForm.CreateNew(nil);
  FEdit := TTHShortcutEdit.Create(FForm);
  FEdit.Parent := FForm;
  FEdit.OnHotKey := Changed;
end;

procedure TTestShortcutEdit.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TTestShortcutEdit.EnglishText;
begin
  AssertEquals('None', FEdit.Text);
  FEdit.HotKey := ShortCut(VK_DELETE, [ssCtrl, ssShift]);
  AssertEquals('Shift+Ctrl+Del', FEdit.Text);
  AssertEquals('only by keys', 0, FCount);
end;

procedure TTestShortcutEdit.TakesKeys;
begin
  AssertTrue(FEdit.TakeKey(VK_K, [ssCtrl, ssAlt]));
  AssertEquals(ShortCut(VK_K, [ssCtrl, ssAlt]), FEdit.HotKey);
  AssertTrue(FEdit.TakeKey(VK_F3, []));
  AssertEquals(ShortCut(VK_F3, []), FEdit.HotKey);
  AssertTrue(FEdit.TakeKey(VK_DELETE, []));
  AssertEquals(ShortCut(VK_DELETE, []), FEdit.HotKey);
  AssertEquals(3, FCount);
  FEdit.TakeKey(VK_CONTROL, [ssCtrl]);
  AssertEquals('ctrl alone', 3, FCount);
end;

procedure TTestShortcutEdit.KeysOfTheDialog;
begin
  AssertFalse(FEdit.TakeKey(VK_RETURN, []));
  AssertFalse(FEdit.TakeKey(VK_ESCAPE, []));
  AssertFalse(FEdit.TakeKey(VK_TAB, []));
  AssertFalse(FEdit.TakeKey(VK_TAB, [ssShift]));
  AssertFalse(FEdit.TakeKey(VK_F4, [ssAlt]));
  AssertTrue(FEdit.TakeKey(VK_RETURN, [ssCtrl]));
  AssertEquals(1, FCount);
end;

// a letter as shortcut could not be typed any more
procedure TTestShortcutEdit.CharactersStay;
begin
  FEdit.TakeKey(VK_A, []);
  FEdit.TakeKey(VK_A, [ssShift]);
  FEdit.TakeKey(VK_5, []);
  FEdit.TakeKey(VK_SPACE, []);
  FEdit.TakeKey(VK_OEM_COMMA, []);
  AssertEquals(0, FEdit.HotKey);
  AssertEquals(0, FCount);
end;

procedure TTestShortcutEdit.Backspace;
begin
  FEdit.HotKey := ShortCut(VK_F3, []);
  FEdit.TakeKey(VK_BACK, []);
  AssertEquals(0, FEdit.HotKey);
  FEdit.TakeKey(VK_BACK, [ssAlt]);
  AssertEquals(ShortCut(VK_BACK, [ssAlt]), FEdit.HotKey);
end;

// before the shortcuts of the form
procedure TTestShortcutEdit.ByMessage;
begin
  AssertEquals(1, FEdit.Perform(CN_KEYDOWN, VK_F5, 1));
  AssertEquals(ShortCut(VK_F5, []), FEdit.HotKey);
end;

{ TTestShortcutPage }

procedure TTestShortcutPage.Add(const Menu, Command: string; Now, Default: TShortCut);
var
  P: PHotKeyRec;
begin
  New(P);
  P^.a := uMacro.TAction.Create(FForm);
  P^.a.DefaultShortCut := Default;
  P^.Menu := Menu;
  P^.Command := Command;
  P^.s := Now;
  FOptions.HotKeyList.AddObject('', TObject(P));
end;

procedure TTestShortcutPage.Take(List: TStrings);
begin
  FTaken := List = FOptions.HotKeyList;
end;

function TTestShortcutPage.Shown(Row: Integer): string;
begin
  with FPage.lvCommands.Items[Row] do
    Result := Caption + '|' + SubItems[0] + '|' + SubItems[1];
end;

procedure TTestShortcutPage.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FOptions := Default(TGlobalOptions);
  FOptions.HotKeyList := TStringList.Create;
  FOptions.TakeHotKeys := Take;
  FTaken := False;
  Add('File', 'New', ShortCut(VK_N, [ssCtrl]), ShortCut(VK_N, [ssCtrl]));
  Add('File/Disk', 'Open drive...', 0, ShortCut(VK_D, [ssAlt]));
  Add('Edit', 'Find next', ShortCut(VK_F3, []), ShortCut(VK_F3, []));
  TGlobalPage.Options := @FOptions;
  FPage := TShortcutSettings.Create(FForm);
  FPage.Parent := FForm;
  FPage.Fill;
end;

procedure TTestShortcutPage.TearDown;
var
  i: Integer;
begin
  FreeAndNil(FForm);
  TGlobalPage.Options := nil;
  for i := 0 to FOptions.HotKeyList.Count - 1 do
    Dispose(PHotKeyRec(FOptions.HotKeyList.Objects[i]));
  FOptions.HotKeyList.Free;
end;

procedure TTestShortcutPage.SearchFindsAllColumns;
begin
  AssertEquals(3, FPage.lvCommands.Items.Count);
  AssertEquals('none is empty', 'Open drive...|File/Disk|', Shown(1));
  FPage.edSearch.Text := 'FILE';
  AssertEquals('menu', 2, FPage.lvCommands.Items.Count);
  FPage.edSearch.Text := 'drive open';
  AssertEquals('words', 1, FPage.lvCommands.Items.Count);
  FPage.edSearch.Text := 'ctrl+n';
  AssertEquals('shortcut', 'New|File|Ctrl+N', Shown(0));
end;

procedure TTestShortcutPage.SearchKeepsTheChosen;
begin
  AssertTrue(FPage.SelectCommand('Edit', 'Find next'));
  FPage.edSearch.Text := 'n';
  AssertEquals('F3', FPage.edShortcut.Text);
  AssertFalse(FPage.SelectCommand('File', 'Find next'));
end;

procedure TTestShortcutPage.DoubledIsMarked;
begin
  FPage.SelectCommand('File/Disk', 'Open drive...');
  FPage.edShortcut.TakeKey(VK_F3, []);
  AssertEquals('Open drive...|File/Disk|'#$E2#$9A#$A0' F3', Shown(1));
  AssertEquals('Find next|Edit|'#$E2#$9A#$A0' F3', Shown(2));
  AssertTrue(FPage.lbHint.Caption, Pos('Also used by Edit/Find next', FPage.lbHint.Caption) > 0);
  FPage.edShortcut.TakeKey(VK_F4, []);
  AssertEquals('no longer', 'Find next|Edit|F3', Shown(2));
end;

procedure TTestShortcutPage.DoubledWarns;

  function Warns(Row: Integer): Boolean;
  var
    Column: Integer;
  begin
    Result := False;
    Column := -1;
    FPage.lvCommands.OnWarnRow(FPage.lvCommands, Row, Result, Column);
    AssertEquals('the shortcut', 2, Column);
  end;

begin
  FPage.SelectCommand('File/Disk', 'Open drive...');
  AssertFalse('no shortcut', Warns(1));
  FPage.edShortcut.TakeKey(VK_F3, []);
  AssertFalse(Warns(0));
  AssertTrue(Warns(1) and Warns(2));
  AssertEquals('hint', THTheme.WarnSymbol, FPage.lbHint.Font.Color);
  FPage.edShortcut.TakeKey(VK_F4, []);
  AssertFalse(Warns(1) or Warns(2));
  AssertEquals('hint', THTheme.Text, FPage.lbHint.Font.Color);
end;

procedure TTestShortcutPage.ResetOne;
begin
  AssertFalse('is the default', FPage.btnReset.Enabled);
  FPage.SelectCommand('File/Disk', 'Open drive...');
  AssertTrue(FPage.btnReset.Enabled);
  FPage.btnResetClick(nil);
  AssertEquals('Open drive...|File/Disk|Alt+D', Shown(1));
  AssertFalse(FPage.btnReset.Enabled);
end;

procedure TTestShortcutPage.NothingFound;
begin
  FPage.edSearch.Text := 'nosuchcommand';
  AssertFalse(FPage.edShortcut.Enabled);
  AssertFalse(FPage.btnReset.Enabled);
  FPage.edSearch.Text := '';
  AssertTrue(FPage.edShortcut.Enabled);
end;

// also what the search hides
procedure TTestShortcutPage.ApplyGivesAll;
begin
  FPage.edSearch.Text := 'find';
  FPage.Apply;
  AssertTrue(FTaken);
end;

{ TTestEditMenu }

procedure TTestEditMenu.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FEdit := TTHEdit.Create(FForm);
  FEdit.Parent := FForm;
  FEdit.HandleNeeded;
  FEdit.Text := 'abcdef';
end;

procedure TTestEditMenu.TearDown;
begin
  FreeAndNil(FForm);
end;

// all but Paste: the clipboard is not ours
function TTestEditMenu.Possible: string;
var
  i: Integer;
begin
  EditMenu.Prepare(FEdit.Handle);
  Result := '';
  for i := 0 to EditMenu.Items.Count - 1 do
    with EditMenu.Items[i] do
      if Enabled and not IsLine and (Caption <> '&Paste') then
        Result := Result + StringReplace(Caption, '&', '', []) + ' ';
end;

function TTestEditMenu.ItemOf(const Caption: string): TMenuItem;
var
  i: Integer;
begin
  for i := 0 to EditMenu.Items.Count - 1 do
    if StringReplace(EditMenu.Items[i].Caption, '&', '', []) = Caption then
      Exit(EditMenu.Items[i]);
  Result := nil;
  Fail('no item ' + Caption);
end;

procedure TTestEditMenu.Click(const Caption: string);
begin
  EditMenu.Prepare(FEdit.Handle);
  ItemOf(Caption).Click;
end;

procedure TTestEditMenu.WhatIsPossible;
begin
  FEdit.SelLength := 0;
  AssertEquals('Select all ', Possible);
  FEdit.SelStart := 1;
  FEdit.SelLength := 2;
  AssertEquals('Cut Copy Delete Select all ', Possible);
  FEdit.SelectAll;
  AssertEquals('Cut Copy Delete ', Possible);
end;

procedure TTestEditMenu.ReadOnlyField;
begin
  FEdit.ReadOnly := True;
  FEdit.SelectAll;
  AssertEquals('Copy ', Possible);
end;

procedure TTestEditMenu.PasswordField;
begin
  FEdit.PasswordChar := '*';
  FEdit.HandleNeeded;
  FEdit.SelectAll;
  AssertEquals('Delete ', Possible);
end;

procedure TTestEditMenu.Commands;
begin
  Click('Select all');
  AssertEquals(6, FEdit.SelLength);
  FEdit.SelStart := 1;
  FEdit.SelLength := 2;
  Click('Delete');
  AssertEquals('adef', FEdit.Text);
  Click('Undo');
  AssertEquals('abcdef', FEdit.Text);
end;

procedure TTestEditMenu.FieldIsGone;
begin
  EditMenu.Prepare(FEdit.Handle);
  FreeAndNil(FEdit);
  ItemOf('Delete').Click;
end;

initialization
  RegisterTest(TTestShortcutEdit);
  RegisterTest(TTestShortcutPage);
  RegisterTest(TTestEditMenu);

end.
