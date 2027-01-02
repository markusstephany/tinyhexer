(*
  Tiny Hexer - status window: dialog to manage the infos
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgManageInfos;

{$mode delphi}

interface

uses
  THButtons, THLists, Classes, Controls, Forms, ComCtrls, StdCtrls, uModules,
  uInfoKinds, uMTHForm;

type
  TdlgManageInfos = class(TMTHForm)
    Label1: TLabel;
    Label2: TLabel;
    sbHin: TTHButton;
    sbWeg: TTHButton;
    sbUp: TTHButton;
    sbDown: TTHButton;
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    lvAvail: TTHListView;
    lvCur: TTHListView;
    btnReset: TTHButton;
    sbLoad: TTHButton;
    sbSave: TTHButton;
    btnHelp: TTHButton;
    procedure sbHinClick(Sender: TObject);
    procedure sbWegClick(Sender: TObject);
    procedure lvAvailChange(Sender: TObject; Item: TListItem;
      Change: TItemChange);
    procedure lvAvailClick(Sender: TObject);
    procedure lvAvailDblClick(Sender: TObject);
    procedure lvCurDblClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure sbUpClick(Sender: TObject);
    procedure sbDownClick(Sender: TObject);
    procedure sbLoadClick(Sender: TObject);
    procedure sbSaveClick(Sender: TObject);
  private
    FHost: IModuleHost;
    FDef: TStrings;
    procedure UpdateButtons;
    // the kinds on the left that are on the right, too
    procedure ShowUsed;
    procedure AddCurrent(Index: Integer; const Info: TInfoRecord);
    procedure FillBox(Box: TListView; List: TStrings);
    procedure FillList(List: TStrings; Box: TListView);
  end;

function ManageInfos(const Host: IModuleHost; All, Current, Def: TStrings): Boolean;

implementation

uses
  SysUtils;

{$R *.lfm}

resourcestring
  _InUse_ = 'in use';

function ManageInfos(const Host: IModuleHost; All, Current, Def: TStrings): Boolean;
begin
  with TdlgManageInfos.Create(Application) do
  try
    FHost := Host;
    FDef.Assign(Def);
    FillBox(lvAvail, All);
    FillBox(lvCur, Current);
    Result := ShowModal = mrOK;
    if Result then
      FillList(Current, lvCur);
  finally
    Free;
  end;
end;

procedure TdlgManageInfos.sbHinClick(Sender: TObject);
begin
  lvAvailDblClick(lvAvail);
end;

procedure TdlgManageInfos.sbWegClick(Sender: TObject);
begin
  lvCurDblClick(lvCur);
end;

procedure TdlgManageInfos.lvAvailChange(Sender: TObject; Item: TListItem;
  Change: TItemChange);
begin
  UpdateButtons
end;

procedure TdlgManageInfos.lvAvailClick(Sender: TObject);
begin
  UpdateButtons
end;

procedure TdlgManageInfos.lvAvailDblClick(Sender: TObject);
var
  i: integer;
begin
  with lvAvail do
    if Assigned(Selected) then
    begin
      if Assigned(lvCur.Selected) then
        i := lvCur.Selected.Index + 1
      else
        i := lvCur.Items.Count;
      AddCurrent(i, UnpackInfo(PtrInt(Selected.Data)));
      lvCur.Selected := lvCur.Items[i];
      lvCur.ItemFocused := lvCur.Selected;
      lvCur.Selected.MakeVisible(False);
      ShowUsed;
    end;
  UpdateButtons;
end;

procedure TdlgManageInfos.lvCurDblClick(Sender: TObject);
begin
  with lvCur do
    if Assigned(Selected) then
    begin
      lvCur.Selected.Free;
      lvCur.Selected := lvCur.ItemFocused;
      ShowUsed;
    end;
  UpdateButtons;
end;

procedure TdlgManageInfos.AddCurrent(Index: Integer; const Info: TInfoRecord);
begin
  with lvCur.Items.Insert(Index) do
  begin
    Caption := InfoCaption(Info);
    Data := Pointer(PackInfo(Info));
  end;
end;

procedure TdlgManageInfos.ShowUsed;
var
  i, j: Integer;
  Kind: TInfoKind;
  Mark: string;
begin
  for i := 0 to lvAvail.Items.Count - 1 do
  begin
    Kind := UnpackInfo(PtrInt(lvAvail.Items[i].Data)).Kind;
    Mark := '';
    for j := 0 to lvCur.Items.Count - 1 do
      if UnpackInfo(PtrInt(lvCur.Items[j].Data)).Kind = Kind then
        Mark := _InUse_;
    if lvAvail.Items[i].SubItems[0] <> Mark then
      lvAvail.Items[i].SubItems[0] := Mark;
  end;
end;

procedure TdlgManageInfos.UpdateButtons;
begin
  sbHin.Enabled := lvAvail.Selected <> nil;
  sbWeg.Enabled := lvCur.Selected <> nil;
  sbUp.Enabled := (lvCur.Selected <> nil) and (lvCur.Selected.Index > 0);
  sbDown.Enabled := (lvCur.Selected <> nil) and (lvCur.Selected.Index <
    Pred(lvCur.Items.Count));
  btnOK.Enabled := lvCur.Items.Count > 0;
end;

procedure TdlgManageInfos.btnResetClick(Sender: TObject);
begin
  FillBox(lvCur, FDef);
end;

procedure TdlgManageInfos.FormCreate(Sender: TObject);
begin
  FDef := TStringList.Create;
end;

procedure TdlgManageInfos.FormDestroy(Sender: TObject);
begin
  FDef.Free;
end;

procedure TdlgManageInfos.FillBox(Box: TListView; List: TStrings);
var
  i: integer;
begin
  with Box.Items do
  try
    BeginUpdate;
    Clear;
    if List.Count > 0 then
      for i := 0 to Pred(List.Count) do
        if Box = lvCur then
          AddCurrent(i, UnpackInfo(PtrInt(List.Objects[i])))
        else
          with Add do
          begin
            Caption := List[i];
            Data := List.Objects[i];
            SubItems.Add('');
          end;
  finally
    EndUpdate;
  end;
  ShowUsed;
  UpdateButtons;
end;

procedure TdlgManageInfos.FillList(List: TStrings; Box: TListView);
var
  i: integer;
begin
  with List do
  try
    BeginUpdate;
    Clear;
    if Box.Items.Count > 0 then
      for i := 0 to Pred(Box.Items.Count) do
        AddObject(UnpackInfo(PtrInt(Box.Items[i].Data)).Kind.Caption, Box.Items[i].Data);
  finally
    EndUpdate;
  end;
end;

procedure TdlgManageInfos.sbUpClick(Sender: TObject);
var
  s: string;
  i: PtrInt;
  j: Integer;
begin
  with lvCur do
  begin
    j := Selected.Index;
    if j > 0 then
    begin
      s := Items[j].Caption;
      i := PtrInt(Items[j].Data);
      Items[j].Caption := Items[j-1].Caption;
      Items[j].Data := Items[j-1].Data;
      Items[j-1].Caption := s;
      Items[j-1].Data := Pointer(i);
      Selected := Items[j-1];
      ItemFocused := Selected;
      Selected.MakeVisible(False);
      UpdateButtons;
    end;
  end;
end;

procedure TdlgManageInfos.sbDownClick(Sender: TObject);
var
  s: string;
  i: PtrInt;
  j: Integer;
begin
  with lvCur do
  begin
    j := Selected.Index+1;
    if j < Items.Count then
    begin
      s := Items[j].Caption;
      i := PtrInt(Items[j].Data);
      Items[j].Caption := Items[j-1].Caption;
      Items[j].Data := Items[j-1].Data;
      Items[j-1].Caption := s;
      Items[j-1].Data := Pointer(i);
      Selected := Items[j];
      ItemFocused := Selected;
      Selected.MakeVisible(False);
      UpdateButtons;
    end;
  end;
end;

resourcestring
  _SaveTitle_ = 'Save list of information types';
  _LoadTitle_ = 'Load list of information types';
  _Filter_ = 'Lists of infos (*.thinfos)|*.thinfos|All files (*.*)|*.*';

procedure TdlgManageInfos.sbLoadClick(Sender: TObject);
var
  s: string;
  Infos: TInfoRecords;
  Info: TInfoRecord;
begin
  if not FHost.AskOpenName(_LoadTitle_, _Filter_, s) then
    Exit;
  Infos := LoadInfoRecords(s);
  lvCur.Items.Clear;
  for Info in Infos do
    AddCurrent(lvCur.Items.Count, Info);
  ShowUsed;
  UpdateButtons;
end;

procedure TdlgManageInfos.sbSaveClick(Sender: TObject);
var
  s: string;
  Infos: TInfoRecords;
  i: Integer;
begin
  if not FHost.AskSaveName(_SaveTitle_, _Filter_, 'thinfos', s) then
    Exit;
  SetLength(Infos, lvCur.Items.Count);
  for i := 0 to High(Infos) do
    Infos[i] := UnpackInfo(PtrInt(lvCur.Items[i].Data));
  SaveInfoRecords(Infos, s);
end;

end.
