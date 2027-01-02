(*
  Tiny Hexer - dialog: choose the format of the data to paste
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgPasteFormat;

{$MODE DELPHI}

interface

uses
  THButtons, THLists, SysUtils, Classes, Graphics, Controls, Forms, ComCtrls, StdCtrls, uMTHForm;

type
  TdlgPasteFormat = class(TMTHForm)
    lvFormats: TTHListView;
    cbHexText: TCheckBox;
    pnFooter: TTHFooter;
    btnOK: TTHButton;
    btnCancel: TTHButton;
    procedure FormShow(Sender: TObject);
    procedure lvFormatsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvFormatsDblClick(Sender: TObject);
  private
    FOffered: Integer;
  public
    // see TSelectClipFormat
    procedure Fill(Names: TStrings; Index: Integer; HexText: Boolean);
  end;

implementation

uses
  THHexEditorEx;

{$R *.lfm}

procedure TdlgPasteFormat.Fill(Names: TStrings; Index: Integer; HexText: Boolean);
var
  i: Integer;
begin
  for i := 0 to Names.Count - 1 do
    with lvFormats.Items.Add do
    begin
      Caption := Names[i];
      Data := Names.Objects[i];
    end;
  cbHexText.Checked := HexText;
  FOffered := Index;
end;

procedure TdlgPasteFormat.FormShow(Sender: TObject);
begin
  // not before: without a window the list forgets it
  lvFormats.ItemIndex := FOffered;
  if lvFormats.Selected <> nil then
  begin
    lvFormats.Selected.Focused := True;
    lvFormats.Selected.MakeVisible(False);
  end;
  lvFormatsSelectItem(nil, nil, True);
end;

procedure TdlgPasteFormat.lvFormatsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  Chosen: TListItem;
begin
  Chosen := lvFormats.Selected;
  btnOK.Enabled := Chosen <> nil;
  // only a text can be hex text
  cbHexText.Enabled := (Chosen <> nil) and (Chosen.Data <> nil);
end;

procedure TdlgPasteFormat.lvFormatsDblClick(Sender: TObject);
begin
  if lvFormats.Selected <> nil then
    btnOK.Click;
end;

function SelectFormat(Names: TStrings; var Index: Integer; var HexText: Boolean): Boolean;
begin
  with TdlgPasteFormat.Create(Application) do
  try
    Fill(Names, Index, HexText);
    Result := (ShowModal = mrOK) and (lvFormats.Selected <> nil);
    if Result then
    begin
      Index := lvFormats.ItemIndex;
      HexText := cbHexText.Checked;
    end;
  finally
    Free;
  end;
end;

initialization
  SelectClipFormatDialog := SelectFormat;

end.
