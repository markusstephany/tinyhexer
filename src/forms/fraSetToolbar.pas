(*
  Tiny Hexer - settings page: the buttons of the tool bar
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetToolbar;

{$MODE DELPHI}

interface

uses
  Classes, StdCtrls, ComCtrls, THButtons, THFields, THLists, uGlobalOptions, uSettingsPages;

type
  TToolbarSettings = class(TGlobalPage)
    lbSearch: TLabel;
    edSearch: TTHEdit;
    lbAvailable: TLabel;
    lvAvailable: TTHListView;
    btnAdd: TTHButton;
    btnRemove: TTHButton;
    lbCurrent: TLabel;
    lvCurrent: TTHListView;
    btnUp: TTHButton;
    btnDown: TTHButton;
    btnReset: TTHButton;
    procedure edSearchChange(Sender: TObject);
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure btnAddClick(Sender: TObject);
    procedure btnRemoveClick(Sender: TObject);
    procedure btnUpClick(Sender: TObject);
    procedure btnDownClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
  private
    FBefore: string;
    procedure AddItem(List: TTHListView; Index: Integer; Action: TObject);
    procedure ShowButtons(const Lines: string);
    function MenuOf(Action: TObject): string;
    procedure ShowAvailable;
    procedure Move(Distance: Integer);
    procedure UpdateButtons;
    // the tool bar as the main window stores it
    function Lines: string;
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    class function Help: string; override;
    procedure Fill; override;
    procedure Apply; override;
  end;

implementation

uses
  SysUtils, ActnList, Menus;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Toolbar';
  STR_SEPARATOR = 'Separator';

class function TToolbarSettings.PageName: string;
begin
  Result := PAGE_TOOLBAR;
end;

class function TToolbarSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TToolbarSettings.Group: TSettingsGroup;
begin
  Result := sgCustomize;
end;

class function TToolbarSettings.Place: Integer;
begin
  Result := 10;
end;

class function TToolbarSettings.Help: string;
begin
  Result := 'TdlgCustomizeTB';
end;

procedure TToolbarSettings.Fill;
begin
  lvAvailable.Icons := Options^.ToolBarIcons;
  lvCurrent.Icons := Options^.ToolBarIcons;
  ShowButtons(Options^.ToolBar);
  FBefore := Lines;
end;

procedure TToolbarSettings.Apply;
begin
  // else the buttons of hidden tools would be lost
  if Lines <> FBefore then
    Options^.TakeToolBar(Lines);
end;

// Action: nil for a separator
procedure TToolbarSettings.AddItem(List: TTHListView; Index: Integer; Action: TObject);
begin
  with List.Items.Insert(Index) do
  begin
    Data := Action;
    if Action = nil then
    begin
      Caption := STR_SEPARATOR;
      ImageIndex := -1;
    end
    else
    begin
      Caption := TAction(Action).Caption;
      ImageIndex := TAction(Action).ImageIndex;
    end;
  end;
end;

procedure TToolbarSettings.ShowButtons(const Lines: string);
var
  L: TStringList;
  S: string;
  i: Integer;
begin
  L := TStringList.Create;
  lvCurrent.Items.BeginUpdate;
  try
    lvCurrent.Items.Clear;
    L.Text := Lines;
    for S in L do
    begin
      i := Options^.ToolBarActions.IndexOf(S);
      if S = '' then
        AddItem(lvCurrent, lvCurrent.Items.Count, nil)
      else if i >= 0 then
        AddItem(lvCurrent, lvCurrent.Items.Count, Options^.ToolBarActions.Objects[i]);
    end;
  finally
    lvCurrent.Items.EndUpdate;
    L.Free;
  end;
  ShowAvailable;
end;

// empty: in no menu
function TToolbarSettings.MenuOf(Action: TObject): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to Options^.HotKeyList.Count - 1 do
    with PHotKeyRec(Options^.HotKeyList.Objects[i])^ do
      if a = Action then
        Exit(Menu);
end;

procedure TToolbarSettings.edSearchChange(Sender: TObject);
begin
  ShowAvailable;
end;

// the actions not on the tool bar that fit the search; a separator can be there more than once
procedure TToolbarSettings.ShowAvailable;
var
  i: Integer;
begin
  lvAvailable.Items.BeginUpdate;
  try
    lvAvailable.Items.Clear;
    if FitsSearch(edSearch.Text, STR_SEPARATOR) then
      AddItem(lvAvailable, 0, nil);
    for i := 0 to Options^.ToolBarActions.Count - 1 do
      if (lvCurrent.Items.FindData(Options^.ToolBarActions.Objects[i]) = nil) and
        FitsSearch(edSearch.Text, StripHotkey(TAction(Options^.ToolBarActions.Objects[i]).Caption) +
        #10 + MenuOf(Options^.ToolBarActions.Objects[i])) then
        AddItem(lvAvailable, lvAvailable.Items.Count, Options^.ToolBarActions.Objects[i]);
  finally
    lvAvailable.Items.EndUpdate;
  end;
  UpdateButtons;
end;

function TToolbarSettings.Lines: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to lvCurrent.Items.Count - 1 do
  begin
    if lvCurrent.Items[i].Data <> nil then
      Result := Result + Options^.ToolBarActions[
        Options^.ToolBarActions.IndexOfObject(TObject(lvCurrent.Items[i].Data))];
    Result := Result + LineEnding;
  end;
end;

procedure TToolbarSettings.UpdateButtons;
begin
  btnAdd.Enabled := lvAvailable.ItemIndex >= 0;
  btnRemove.Enabled := lvCurrent.ItemIndex >= 0;
  btnUp.Enabled := lvCurrent.ItemIndex > 0;
  btnDown.Enabled := (lvCurrent.ItemIndex >= 0) and
    (lvCurrent.ItemIndex < lvCurrent.Items.Count - 1);
end;

procedure TToolbarSettings.ListSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  UpdateButtons;
end;

procedure Select(List: TTHListView; Index: Integer);
begin
  if Index >= List.Items.Count then
    Index := List.Items.Count - 1;
  List.ItemIndex := Index;
  if Index >= 0 then
  begin
    List.ItemFocused := List.Items[Index];
    List.Items[Index].MakeVisible(False);
  end;
end;

// behind the selected button, or at the end
procedure TToolbarSettings.btnAddClick(Sender: TObject);
var
  From, i: Integer;
begin
  From := lvAvailable.ItemIndex;
  if From < 0 then
    Exit;
  i := lvCurrent.ItemIndex + 1;
  if i = 0 then
    i := lvCurrent.Items.Count;
  AddItem(lvCurrent, i, TObject(lvAvailable.Items[From].Data));
  if lvAvailable.Items[From].Data <> nil then
    lvAvailable.Items.Delete(From);
  Select(lvCurrent, i);
  Select(lvAvailable, From);
  UpdateButtons;
end;

procedure TToolbarSettings.btnRemoveClick(Sender: TObject);
var
  i: Integer;
begin
  i := lvCurrent.ItemIndex;
  if i < 0 then
    Exit;
  lvCurrent.Items.Delete(i);
  ShowAvailable;
  Select(lvCurrent, i);
  UpdateButtons;
end;

procedure TToolbarSettings.Move(Distance: Integer);
var
  i: Integer;
  Action: TObject;
begin
  i := lvCurrent.ItemIndex;
  Action := TObject(lvCurrent.Items[i].Data);
  lvCurrent.Items.Delete(i);
  AddItem(lvCurrent, i + Distance, Action);
  Select(lvCurrent, i + Distance);
  UpdateButtons;
end;

procedure TToolbarSettings.btnUpClick(Sender: TObject);
begin
  Move(-1);
end;

procedure TToolbarSettings.btnDownClick(Sender: TObject);
begin
  Move(1);
end;

procedure TToolbarSettings.btnResetClick(Sender: TObject);
begin
  ShowButtons(Options^.ToolBarDefault);
end;

initialization
  RegisterSettingsPage(TToolbarSettings);

end.
