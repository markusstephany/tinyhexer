(*
  Tiny Hexer - dialog: edit bookmarks
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgEditBookmarks;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, THLists, uMTHForm, Windows, SysUtils, Classes, Graphics, Controls,
  StdCtrls, Forms, Buttons, CalcEditWithButton, ComCtrls;

type
  PBookmarkItem = ^TBookmarkItem;
  TBookmarkItem = record
    Name: string;
    Position: int64;
    Selection: int64;
    Chars: boolean;
  end;

  TBookmarkList = class(TList)
  private
    function Get(Index: integer): TBookmarkItem;
    procedure Put(Index: integer; const Value: TBookmarkItem);
  protected
    procedure Notify(Ptr: Pointer; Action: TListNotification); override;
  public
    function Add(const s: string;
      const APosition, ASelection: int64; const AChars: Boolean): integer;
    procedure AddItems(List: TBookmarkList);
    property Items[Index: integer]: TBookmarkItem read Get write Put; default;
  end;

  TdlgEditBookmarks = class(TMTHForm)
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    lvItems: TTHListView;
    Label1: TLabel;
    edName: TTHEdit;
    Label2: TLabel;
    edCPosition: TCalcEditWithButton;
    cbHex: TCheckBox;
    sbUp: TTHButton;
    sbDown: TTHButton;
    sbDel: TTHButton;
    btnHelp: TTHButton;
    Label3: TLabel;
    edCSelection: TCalcEditWithButton;
    procedure sbDelClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure edNameChange(Sender: TObject);
    procedure sbDownClick(Sender: TObject);
    procedure sbUpClick(Sender: TObject);
    procedure lvItemsClick(Sender: TObject);
    procedure lvItemsSelectItem(Sender: TObject; Item: ComCtrls.TListItem;
      Selected: Boolean);
    procedure cbHexClick(Sender: TObject);
    procedure edCPositionChange(Sender: TObject);
    procedure lvItemsKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure edCSelectionChange(Sender: TObject);
  private
    FList: TBookmarkList;
  public
    procedure SetBookmarks(List: TBookmarkList);
    procedure GetBookmarks(List: TBookmarkList);
  end;

var
  dlgEditBookmarks: TdlgEditBookmarks;

implementation
uses
  THHexEditor, uUtils, uDataConv;

{$R *.lfm}

procedure TdlgEditBookmarks.sbDelClick(Sender: TObject);
var
  i: integer;
begin
  i := lvItems.ItemIndex;
  if lvItems.ItemIndex > -1 then
    lvItems.Items.Delete(lvItems.ItemIndex);
  if i > -1 then
    FList.Delete(i);
  if (lvItems.ItemIndex = -1) and (lvItems.Items.Count > 0) then
    lvItems.ItemIndex := 0;
  btnOK.Enabled := True;
  lvItemsClick(nil);
end;

procedure TdlgEditBookmarks.FormShow(Sender: TObject);
begin
  if lvItems.Items.Count > 0 then
  begin
    lvItems.ItemIndex := 0;
    lvItemsClick(nil);
  end;
end;

procedure TdlgEditBookmarks.edNameChange(Sender: TObject);
var
  temp: TBookmarkItem;
begin
  if lvItems.ItemIndex > -1 then
  begin
    lvItems.Items[lvItems.ItemIndex].Caption := edName.Text;
    temp := FList[lvItems.ItemIndex];
    temp.Name := edName.Text;
    FList[lvItems.ItemIndex] := temp;
    btnOK.Enabled := True;
  end;
end;

procedure TdlgEditBookmarks.sbDownClick(Sender: TObject);
var
  i: integer;
begin
  with lvItems do
    if ItemIndex < Pred(Items.Count) then
    begin
      i := ItemIndex;
      Items.Exchange(i, i + 1);
      FList.Exchange(i, i + 1);
      ItemIndex := i + 1;
      btnOK.Enabled := True;
      lvItemsClick(nil);
    end;
end;

procedure TdlgEditBookmarks.sbUpClick(Sender: TObject);
var
  i: integer;
begin
  with lvItems do
    if ItemIndex > 0 then
    begin
      i := ItemIndex;
      Items.Exchange(i, i - 1);
      FList.Exchange(i, i - 1);
      ItemIndex := i - 1;
      btnOK.Enabled := True;
      lvItemsClick(nil);
    end;
end;

procedure TdlgEditBookmarks.lvItemsSelectItem(Sender: TObject; Item: ComCtrls.TListItem;
  Selected: Boolean);
begin
  lvItemsClick(Sender);
end;

procedure TdlgEditBookmarks.lvItemsClick(Sender: TObject);
begin
  edName.OnChange := nil;
  cbHex.OnClick := nil;
  edCPosition.OnChange := nil;
  edCSelection.OnChange := nil;
  try
    Label1.Enabled := lvItems.ItemIndex > -1;
    edName.Enabled := lvItems.ItemIndex > -1;
    Label2.Enabled := lvItems.ItemIndex > -1;
    edCPosition.Enabled := lvItems.ItemIndex > -1;
    edCSelection.Enabled := lvItems.ItemIndex > -1;
    cbHex.Enabled := lvItems.ItemIndex > -1;
    sbUp.Enabled := lvItems.ItemIndex > 0;
    sbDown.Enabled := lvItems.ItemIndex < Pred(lvItems.Items.Count);
    sbDel.Enabled := lvItems.Items.Count > 0;
    if cbHex.Enabled then
      with FList[lvItems.ItemIndex] do
      begin
        edName.Text := Name;
        cbHex.Checked := not Chars;
        edCPosition.Value := Position;
        edCSelection.Value := Selection;
      end;
  finally
    edName.OnChange := edNameChange;
    cbHex.OnClick := cbHexClick;
    edCPosition.OnChange := edCPositionChange;
    edCSelection.OnChange := edCSelectionChange;
  end;
end;

procedure TdlgEditBookmarks.cbHexClick(Sender: TObject);
var
  temp: TBookmarkItem;
begin
  if lvItems.ItemIndex > -1 then
  begin
    temp := FList[lvItems.ItemIndex];
    temp.Chars := not cbHex.Checked;
    FList[lvItems.ItemIndex] := temp;
    btnOK.Enabled := True;
  end;
end;

procedure TdlgEditBookmarks.edCPositionChange(Sender: TObject);
var
  temp: TBookmarkItem;
begin
  if lvItems.ItemIndex > -1 then
  begin
    temp := FList[lvItems.ItemIndex];
    temp.Position := edCPosition.Value;
    FList[lvItems.ItemIndex] := temp;
    btnOK.Enabled := True;
  end;
end;

procedure TdlgEditBookmarks.lvItemsKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) and sbDel.Enabled then
    sbDel.Click
  else if (Key = VK_UP) and (Shift = [ssCtrl]) and sbUp.Enabled then
  begin
    sbUp.Click;
    Key := 0;
  end
  else if (Key = VK_DOWN) and (Shift = [ssCtrl]) and sbDown.Enabled then
  begin
    sbDown.Click;
    Key := 0;
  end
end;

procedure TdlgEditBookmarks.FormCreate(Sender: TObject);
begin
  FList := TBookmarkList.Create;
end;

procedure TdlgEditBookmarks.GetBookmarks(List: TBookmarkList);
begin
  List.Clear;
  List.AddItems(FList);
end;

procedure TdlgEditBookmarks.SetBookmarks(List: TBookmarkList);
var
  i: integer;
begin
  lvItems.Items.BeginUpdate;
  try
    FList.Clear;
    FList.AddItems(List);
    lvItems.Items.Clear;
    if Bool(FList.Count) then
      for i := 0 to Pred(FList.Count) do
        lvItems.Items.Add.Caption := FList[i].Name;
  finally
    lvItems.Items.EndUpdate;
  end;
end;

{ TBookmarkList }

function TBookmarkList.Add(const s: string; const APosition, ASelection: int64;
  const AChars: Boolean): integer;
var
  P: PBookmarkItem;
begin
  New(P);
  P^.Name := s;
  P^.Position := APosition;
  P^.Selection := ASelection;
  P^.Chars := AChars;
  Result := inherited Add(P);
end;

procedure TBookmarkList.AddItems(List: TBookmarkList);
var
  i: integer;
begin
  if Bool(List.Count) then
    for i := 0 to Pred(List.Count) do
      with List[i] do
        Add(Name, Position, Selection, Chars);
end;

function TBookmarkList.Get(Index: integer): TBookmarkItem;
begin
  Result := PBookmarkItem(inherited Items[Index])^;
  UniqueString(Result.Name);
end;

procedure TBookmarkList.Notify(Ptr: Pointer; Action: TListNotification);
begin
  inherited;
  if Action in [lnDeleted, lnExtracted] then
    Dispose(PBookmarkItem(Ptr));
end;

procedure TBookmarkList.Put(Index: integer; const Value: TBookmarkItem);
begin
  with PBookmarkItem(inherited Items[Index])^ do
  begin
    Name := '';
    Name := Value.Name;
    Position := Value.Position;
    Selection := Value.Selection;
    Chars := Value.Chars;
  end;
end;

procedure TdlgEditBookmarks.FormDestroy(Sender: TObject);
begin
  FList.Free;
end;

procedure TdlgEditBookmarks.edCSelectionChange(Sender: TObject);
var
  temp: TBookmarkItem;
begin
  if lvItems.ItemIndex > -1 then
  begin
    temp := FList[lvItems.ItemIndex];
    temp.Selection := edCSelection.Value;
    FList[lvItems.ItemIndex] := temp;
    btnOK.Enabled := True;
  end;
end;

end.
