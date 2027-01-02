(*
  Tiny Hexer - settings page: the optional menus and the tools
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraMenuOptions;

{$mode delphi}

interface

uses
  Classes, StdCtrls, ComCtrls, THButtons, THLists, uToolsMenu, uSettingsPages;

type
  TMenuSettings = class(TSettingsPage)
    lbHead: TLabel;
    cbUseMRU: TCheckBox;
    cbUseToolsMenu: TCheckBox;
    cbUseScripts: TCheckBox;
    btnClearMRU: TTHButton;
    lbHeadTools: TLabel;
    lvTools: TTHListView;
    btnNew: TTHButton;
    btnEdit: TTHButton;
    btnUp: TTHButton;
    btnDown: TTHButton;
    btnDelete: TTHButton;
    btnClearTools: TTHButton;
    procedure lvToolsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvToolsDblClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnUpClick(Sender: TObject);
    procedure btnDownClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnClearToolsClick(Sender: TObject);
    procedure btnClearMRUClick(Sender: TObject);
  private
    FTools: TTools; // in the order of the list
    FToolsChanged, FClearMRU: Boolean;
    procedure ShowTools(Index: Integer);
    procedure MoveTool(Distance: Integer);
    procedure UpdateButtons;
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    class function Help: string; override;
    class function Available: Boolean; override;
    procedure Fill; override;
    procedure Applied; override;
  end;

implementation

uses
  Controls, Dialogs, uVclDialogs, uRecentFiles, uScriptsMenu, fdlgEditTool;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Menus and tools';
  STR_REMOVE_RECENT = 'Do you really want to remove all file entries ' +
    'from the "File/Reopen" menu?';

{ TMenuSettings }

class function TMenuSettings.PageName: string;
begin
  Result := 'menus';
end;

class function TMenuSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TMenuSettings.Group: TSettingsGroup;
begin
  Result := sgCustomize;
end;

class function TMenuSettings.Place: Integer;
begin
  Result := 20;
end;

class function TMenuSettings.Help: string;
begin
  Result := 'TdlgEditTools';
end;

// a module that failed is not there
class function TMenuSettings.Available: Boolean;
begin
  Result := (ScriptsMenu <> nil) and (ToolsMenu <> nil) and (RecentFiles <> nil);
end;

procedure TMenuSettings.Fill;
begin
  cbUseScripts.Checked := ScriptsMenu.Shown;
  cbUseToolsMenu.Checked := ToolsMenu.Shown;
  cbUseMRU.Checked := RecentFiles.Shown;
  FTools := ToolsMenu.GetTools;
  ShowTools(-1);
  btnClearMRU.Enabled := RecentFiles.CanClear;
end;

// not in Apply: the shortcuts page still knows the commands of these menus
procedure TMenuSettings.Applied;
begin
  if FToolsChanged then
    ToolsMenu.TakeTools(FTools);
  if FClearMRU then
    RecentFiles.Clear;
  ScriptsMenu.Show(cbUseScripts.Checked);
  ToolsMenu.Show(cbUseToolsMenu.Checked);
  RecentFiles.Show(cbUseMRU.Checked);
end;

// only with OK: the dialog keeps the commands of the menus for their shortcuts
function AskClear(const Question: string; Button: TTHButton): Boolean;
begin
  Result := MessageDlg(Question, mtWarning, [mbYes, mbNo], 0) = mrYes;
  if Result then
    Button.Enabled := False;
end;

// the list anew with this line selected
procedure TMenuSettings.ShowTools(Index: Integer);
var
  i: Integer;
begin
  lvTools.Items.BeginUpdate;
  try
    lvTools.Items.Clear;
    for i := 0 to High(FTools) do
      lvTools.Items.Add.Caption := FTools[i].Caption;
  finally
    lvTools.Items.EndUpdate;
  end;
  if Index > High(FTools) then
    Index := High(FTools);
  if Index >= 0 then
  begin
    lvTools.ItemIndex := Index;
    lvTools.ItemFocused := lvTools.Items[Index];
    lvTools.Items[Index].MakeVisible(False);
  end;
  UpdateButtons;
end;

procedure TMenuSettings.UpdateButtons;
var
  i: Integer;
begin
  i := lvTools.ItemIndex;
  btnNew.Enabled := Length(FTools) < MAX_TOOLS;
  btnEdit.Enabled := i >= 0;
  btnDelete.Enabled := i >= 0;
  btnUp.Enabled := i > 0;
  btnDown.Enabled := (i >= 0) and (i < High(FTools));
  btnClearTools.Enabled := FTools <> nil;
end;

procedure TMenuSettings.lvToolsSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  UpdateButtons;
end;

procedure TMenuSettings.lvToolsDblClick(Sender: TObject);
var
  i: Integer;
begin
  i := lvTools.ItemIndex;
  if (i >= 0) and EditTool(ToolsMenu.Host, FTools[i]) then
  begin
    FToolsChanged := True;
    ShowTools(i);
  end;
end;

procedure TMenuSettings.btnNewClick(Sender: TObject);
var
  Tool: TTool;
begin
  Tool := Default(TTool);
  if EditTool(ToolsMenu.Host, Tool) then
  begin
    Insert(Tool, FTools, Length(FTools));
    FToolsChanged := True;
    ShowTools(High(FTools));
  end;
end;

procedure TMenuSettings.MoveTool(Distance: Integer);
var
  Tool: TTool;
  i: Integer;
begin
  i := lvTools.ItemIndex;
  Tool := FTools[i];
  FTools[i] := FTools[i + Distance];
  FTools[i + Distance] := Tool;
  FToolsChanged := True;
  ShowTools(i + Distance);
end;

procedure TMenuSettings.btnUpClick(Sender: TObject);
begin
  MoveTool(-1);
end;

procedure TMenuSettings.btnDownClick(Sender: TObject);
begin
  MoveTool(1);
end;

procedure TMenuSettings.btnDeleteClick(Sender: TObject);
var
  i: Integer;
begin
  i := lvTools.ItemIndex;
  Delete(FTools, i, 1);
  FToolsChanged := True;
  ShowTools(i);
end;

procedure TMenuSettings.btnClearToolsClick(Sender: TObject);
begin
  FTools := nil;
  FToolsChanged := True;
  ShowTools(-1);
end;

procedure TMenuSettings.btnClearMRUClick(Sender: TObject);
begin
  FClearMRU := AskClear(STR_REMOVE_RECENT, btnClearMRU);
end;

initialization
  RegisterSettingsPage(TMenuSettings);

end.
