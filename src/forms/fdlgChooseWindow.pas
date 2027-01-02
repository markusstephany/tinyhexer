(*
  Tiny Hexer - dialog: choose an editor window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgChooseWindow;

{$MODE DELPHI}

interface

uses
  THButtons, THLists, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, Buttons, ComCtrls, uMTHForm, THHexEditor, fFmChild,
  ImgList, StdCtrls;

type
  TdlgChooseWindow = class(TMTHForm)
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    lvItems: TTHListView;
    lbPrompt: TLabel;
    ImageList1: TImageList;
    procedure lvItemsSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure lvItemsDblClick(Sender: TObject);
    procedure lvItemsKeyPress(Sender: TObject; var Key: Char);
  private
    function GetMultiSelect: boolean;
    procedure SetMultiSelect(const Value: boolean);
  public
    function Execute(strPrompt: string; strCaption: string = ''): boolean;
    procedure AddChild(Child: TfmChild; bSelected: boolean);
    function GetSelected: string;
    function GetSelectedEditor: TCustomTHHexEditor;
    function ItemCount: integer;
    function IsSelected(index: integer): boolean;
    function GetItem(Index: integer): string;
    property MultiSelect: boolean read GetMultiSelect write SetMultiSelect;
  end;

var
  dlgChooseWindow: TdlgChooseWindow;

implementation

uses uUtils;

{$R *.lfm}

procedure TdlgChooseWindow.AddChild(Child: TfmChild; bSelected: boolean);
begin
  with lvItems.Items.Add do
  begin
    Caption := Child.Caption;
    ImageIndex := ImageList1.AddIcon(Child.WindowIcon);
    Data := Child.Editor;
    Selected := bSelected;
  end;
end;

function TdlgChooseWindow.Execute(strPrompt: string; strCaption: string = ''): boolean;
begin
  lbPrompt.Caption := strPrompt;
  if strCaption <> '' then
    Caption := strCaption;
  Result := ShowModal = mrOK;
end;

function TdlgChooseWindow.GetSelected: string;
begin
  with lvItems do
    if Assigned(Selected) then
      Result := Selected.Caption
    else
      Result := '';
end;

function TdlgChooseWindow.GetSelectedEditor: TCustomTHHexEditor;
begin
  with lvItems do
    if Assigned(Selected) then
      Result := Selected.Data
    else
      Result := nil;
end;

procedure TdlgChooseWindow.lvItemsSelectItem(Sender: TObject;
  Item: TListItem; Selected: Boolean);
begin
  btnOK.Enabled := lvItems.SelCount > 0;
end;

procedure TdlgChooseWindow.lvItemsDblClick(Sender: TObject);
begin
  if Assigned(lvItems.Selected) and (not lvItems.MultiSelect) then
  begin
    btnOK.Enabled := True;
    btnOK.Click;
  end;
end;

procedure TdlgChooseWindow.lvItemsKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = ^A) and (lvItems.MultiSelect) then
  begin
    Key := #0;
    lvItems.SelectAll;
  end;
end;

function TdlgChooseWindow.GetItem(Index: integer): string;
begin
  Result := lvItems.Items[Index].Caption;
end;

function TdlgChooseWindow.IsSelected(index: integer): boolean;
begin
  Result := lvItems.Items[Index].Selected;
end;

function TdlgChooseWindow.ItemCount: integer;
begin
  Result := lvItems.Items.Count;
end;

function TdlgChooseWindow.GetMultiSelect: boolean;
begin
  Result := lvItems.MultiSelect;
end;

procedure TdlgChooseWindow.SetMultiSelect(const Value: boolean);
begin
  lvItems.MultiSelect := Value;
end;

end.
