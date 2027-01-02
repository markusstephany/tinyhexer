(*
  Tiny Hexer - settings page: shortcuts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetShortcuts;

{$MODE DELPHI}

interface

uses
  Classes, StdCtrls, ComCtrls, THButtons, THFields, THLists, THShortcutEdit,
  uGlobalOptions, uSettingsPages;

type
  TShortcutSettings = class(TGlobalPage)
    lbSearch: TLabel;
    edSearch: TTHEdit;
    lvCommands: TTHListView;
    lbShortcut: TLabel;
    edShortcut: TTHShortcutEdit;
    btnReset: TTHButton;
    lbHint: TLabel;
    procedure edSearchChange(Sender: TObject);
    procedure lvCommandsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvCommandsDblClick(Sender: TObject);
    procedure lvCommandsWarnRow(Sender: TObject; Index: Integer; var Warn: Boolean; var Column: Integer);
    procedure edShortcutHotKey(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
  private
    FCurrent: PHotKeyRec; // the list has no selection before it has a window
    function Rec(Index: Integer): PHotKeyRec;
    function UsedBy(R: PHotKeyRec): string;
    procedure ShowRow(Item: TListItem);
    procedure ShowCurrent;
    procedure Choose(Item: TListItem);
    procedure Change(Value: TShortCut);
    procedure ScrollToCurrent(Data: PtrInt);
  public
    destructor Destroy; override;
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    // False: not in the list
    function SelectCommand(const Menu, Command: string): Boolean;
    procedure Fill; override;
    procedure ThemeChanged; override;
    procedure Apply; override;
  end;

implementation

uses
  SysUtils, Controls, Forms, THThemeCore;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Shortcuts';
  STR_NO_COMMAND = 'Select a command to change its shortcut.';
  STR_SHORTCUT_OF = 'Shortcut of %s';
  STR_HOW = 'Press the keys. Backspace removes the shortcut.';
  STR_USED = 'Also used by %s.';

class function TShortcutSettings.PageName: string;
begin
  Result := PAGE_SHORTCUTS;
end;

class function TShortcutSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TShortcutSettings.Group: TSettingsGroup;
begin
  Result := sgCustomize;
end;

class function TShortcutSettings.Place: Integer;
begin
  Result := 30;
end;

function TShortcutSettings.Rec(Index: Integer): PHotKeyRec;
begin
  Result := PHotKeyRec(Options^.HotKeyList.Objects[Index]);
end;

destructor TShortcutSettings.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  inherited Destroy;
end;

// the list can only do it with its window
procedure TShortcutSettings.ScrollToCurrent(Data: PtrInt);
begin
  if lvCommands.Selected <> nil then
    lvCommands.Selected.MakeVisible(False);
end;

procedure TShortcutSettings.Fill;
var
  i: Integer;
begin
  if Options^.ShowHotKey <> nil then
    for i := 0 to Options^.HotKeyList.Count - 1 do
      if Rec(i)^.a = Options^.ShowHotKey then
        FCurrent := Rec(i);
  edSearchChange(nil);
  if Options^.ShowHotKey <> nil then
    Application.QueueAsyncCall(ScrollToCurrent, 0);
end;

// the color of the hint
procedure TShortcutSettings.ThemeChanged;
begin
  ShowCurrent;
end;

procedure TShortcutSettings.lvCommandsWarnRow(Sender: TObject; Index: Integer;
  var Warn: Boolean; var Column: Integer);
begin
  Column := 2;
  Warn := UsedBy(lvCommands.Items[Index].Data) <> '';
end;

procedure TShortcutSettings.Apply;
begin
  Options^.TakeHotKeys(Options^.HotKeyList);
end;

// the other commands with this shortcut
function TShortcutSettings.UsedBy(R: PHotKeyRec): string;
var
  i: Integer;
begin
  Result := '';
  if R^.s = 0 then
    Exit;
  for i := 0 to Options^.HotKeyList.Count - 1 do
    if (Rec(i) <> R) and (Rec(i)^.s = R^.s) then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + Rec(i)^.Menu + '/' + Rec(i)^.Command;
    end;
end;

procedure TShortcutSettings.ShowRow(Item: TListItem);
var
  R: PHotKeyRec;
  S: string;
begin
  R := Item.Data;
  S := HotKeyText(R^.s);
  if UsedBy(R) <> '' then
    S := WARNING_SIGN + S;
  if Item.SubItems[1] <> S then
    Item.SubItems[1] := S;
end;

procedure TShortcutSettings.edSearchChange(Sender: TObject);
var
  i: Integer;
  Item, Chosen: TListItem;
begin
  Chosen := nil;
  lvCommands.Items.BeginUpdate;
  try
    lvCommands.Items.Clear;
    for i := 0 to Options^.HotKeyList.Count - 1 do
      if FitsSearch(edSearch.Text, Rec(i)^.Command + #10 + Rec(i)^.Menu + #10 + HotKeyText(Rec(i)^.s)) then
      begin
        Item := lvCommands.Items.Add;
        Item.Caption := Rec(i)^.Command;
        Item.SubItems.Add(Rec(i)^.Menu);
        Item.SubItems.Add('');
        Item.Data := Rec(i);
        ShowRow(Item);
        if (Chosen = nil) or (Rec(i) = FCurrent) then
          Chosen := Item; // else the first
      end;
  finally
    lvCommands.Items.EndUpdate;
  end;
  Choose(Chosen);
end;

procedure TShortcutSettings.Choose(Item: TListItem);
begin
  FCurrent := nil;
  if Item <> nil then
  begin
    FCurrent := Item.Data;
    Item.Selected := True;
    Item.Focused := True;
    Item.MakeVisible(False);
  end;
  ShowCurrent;
end;

function TShortcutSettings.SelectCommand(const Menu, Command: string): Boolean;
var
  i: Integer;
begin
  for i := 0 to lvCommands.Items.Count - 1 do
    if (lvCommands.Items[i].Caption = Command) and
      (PHotKeyRec(lvCommands.Items[i].Data)^.Menu = Menu) then
    begin
      Choose(lvCommands.Items[i]);
      Exit(True);
    end;
  Result := False;
end;

procedure TShortcutSettings.ShowCurrent;
var
  R: PHotKeyRec;
  Others: string;
begin
  R := FCurrent;
  edShortcut.Enabled := R <> nil;
  btnReset.Enabled := (R <> nil) and (R^.s <> R^.a.DefaultShortCut);
  if R = nil then
  begin
    lbShortcut.Caption := STR_NO_COMMAND;
    edShortcut.HotKey := 0;
    lbHint.Caption := '';
    Exit;
  end;
  lbShortcut.Caption := Format(STR_SHORTCUT_OF, [R^.Menu + '/' + R^.Command]);
  edShortcut.AccessibleName := lbShortcut.Caption;
  edShortcut.HotKey := R^.s;
  Others := UsedBy(R);
  if Others <> '' then
  begin
    lbHint.Caption := WARNING_SIGN + Format(STR_USED, [Others]);
    lbHint.Font.Color := THTheme.WarnSymbol;
  end
  else
  begin
    lbHint.Caption := STR_HOW;
    lbHint.Font.Color := THTheme.Text;
  end;
end;

procedure TShortcutSettings.Change(Value: TShortCut);
var
  i: Integer;
begin
  if FCurrent = nil then
    Exit;
  FCurrent^.s := Value;
  // others may have become, or be no longer, doubled
  for i := 0 to lvCommands.Items.Count - 1 do
    ShowRow(lvCommands.Items[i]);
  // the tint of the rows (OnWarnRow) is not part of their text
  lvCommands.Invalidate;
  ShowCurrent;
end;

procedure TShortcutSettings.lvCommandsSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  if not Selected then
    Exit;
  FCurrent := Item.Data;
  ShowCurrent;
end;

procedure TShortcutSettings.lvCommandsDblClick(Sender: TObject);
begin
  if edShortcut.CanFocus then
    edShortcut.SetFocus;
end;

procedure TShortcutSettings.edShortcutHotKey(Sender: TObject);
begin
  Change(edShortcut.HotKey);
end;

procedure TShortcutSettings.btnResetClick(Sender: TObject);
begin
  if FCurrent <> nil then
    Change(FCurrent^.a.DefaultShortCut);
end;

initialization
  RegisterSettingsPage(TShortcutSettings);

end.
