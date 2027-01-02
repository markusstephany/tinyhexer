(*
  Tiny Hexer - dialog: convert data
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgConvert;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, uMTHForm, SysUtils, Classes, Graphics, Controls,
  StdCtrls, Forms, THHexEditor, THCharsets, Buttons, ExtCtrls, uDataConv, uUtils;

type
  TdlgConvert = class(TMTHForm)
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
    cbSelOnly: TCheckBox;
    Label1: TLabel;
    cbFrom: TTHComboBox;
    Label2: TLabel;
    cbTo: TTHComboBox;
    rbConvert: TRadioButton;
    rbSwap: TRadioButton;
    Label3: TLabel;
    cbDataSize: TTHComboBox;
    procedure cbFromChange(Sender: TObject);
    procedure rbConvertClick(Sender: TObject);
    procedure rbSwapClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FFixedFileSize: boolean;
    procedure SetControls;
  end;

var
  dlgConvert: TdlgConvert;

  // select a from-to translation
function ChooseConvertTranslation(var AFrom, ATo: TTHCharset;
  var DoSwapping: boolean; var SwapIndex: integer;
  var bSelectionOnly: boolean;
  const Fixed: boolean): Boolean;

implementation

{$R *.lfm}

// select a from-to translation

function ChooseConvertTranslation(var AFrom, ATo: TTHCharset;
  var DoSwapping: boolean; var SwapIndex: integer;
  var bSelectionOnly: boolean;
  const Fixed: boolean): Boolean;
begin
  with TdlgConvert.Create(Application) do
  try
    FFixedFileSize := Fixed;
    FillCharsets(cbFrom.Items, False);
    FillCharsets(cbTo.Items, False);

    // find the actual translation
    cbFrom.ItemIndex := CharsetToIndex(nil, AFrom, False);

    cbTo.ItemIndex := CharsetToIndex(nil, ATo, False);

    cbSelOnly.Checked := bSelectionOnly;
    cbSelOnly.Enabled := bSelectionOnly;

    cbDataSize.ItemIndex := SwapIndex;
    rbConvert.Checked := not DoSwapping;
    rbSwap.Checked := DoSwapping;
    btnOK.Enabled := DoSwapping;
    SetControls;

    Result := ShowModal = mrOK;
    if Result then
    begin
      AFrom := IndexToCharset(cbFrom.ItemIndex, False);
      ATo := IndexToCharset(cbTo.ItemIndex, False);
      bSelectionOnly := cbSelOnly.Checked;
      DoSwapping := rbSwap.Checked;
      SwapIndex := cbDataSize.ItemIndex;
    end;
  finally
    Free;
  end;
end;

procedure TdlgConvert.cbFromChange(Sender: TObject);
begin
  // check item indices
  SetControls;
end;

procedure TdlgConvert.rbConvertClick(Sender: TObject);
begin
  rbSwap.Checked := False;
  SetControls;
end;

procedure TdlgConvert.rbSwapClick(Sender: TObject);
begin
  rbConvert.Checked := False;
  SetControls;
end;

procedure TdlgConvert.SetControls;
begin
  Label1.Enabled := rbConvert.Checked;
  cbFrom.Enabled := rbConvert.Checked;
  Label2.Enabled := rbConvert.Checked;
  cbTo.Enabled := rbConvert.Checked;

  Label3.Enabled := rbSwap.Checked;
  cbDataSize.Enabled := rbSwap.Checked;

  btnOK.Enabled := (rbSwap.Checked and (cbDataSize.ItemIndex > -1)) or
   (cbFrom.ItemIndex <> cbTo.ItemIndex);
  if rbConvert.Checked and btnOK.Enabled and FFixedFileSize then
    btnOK.Enabled := SameSize(IndexToCharset(cbFrom.ItemIndex, False),
      IndexToCharset(cbTo.ItemIndex, False));
end;

procedure TdlgConvert.FormShow(Sender: TObject);
begin
  cbDataSize.ItemIndex := 0;
end;

end.
