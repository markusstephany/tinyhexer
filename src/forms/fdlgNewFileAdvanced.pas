(*
  Tiny Hexer - dialog: new file with options
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgNewFileAdvanced;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, uMTHForm, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, Buttons, CalcEditWithButton, THHexEditor, THCharsets, uUtils;

type
  TdlgNewFileAdvanced = class(TMTHForm)
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
    Label1: TLabel;
    edFileSize: TCalcEditWithButton;
    Label2: TLabel;
    edFillByte: TCalcEditWithButton;
    Label3: TLabel;
    cbMode: TTHComboBox;
    cbFixedSize: TCheckBox;
    cbSwapNibbles: TCheckBox;
    procedure btnOKClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
  public
  end;

var
  dlgNewFileAdvanced: TdlgNewFileAdvanced;

function NewFileAdvanced(var DataSize: Int64; var FillByte: Byte; var Charset: TTHCharset;
  var InsertMode, Fixed, SwapNibbles: boolean): boolean;

implementation
uses
  uDataConv, uPersistence;

function NewFileAdvanced(var DataSize: Int64; var FillByte: Byte; var Charset: TTHCharset;
  var InsertMode, Fixed, SwapNibbles: boolean): boolean;
begin
  with TdlgNewFileAdvanced.Create(Application) do
  try
    Result := ShowModal = mrOK; 
    if Result then
    begin
      DataSize := edFileSize.Value;
      FillByte := edFillByte.Value;
      Charset := IndexToCharset(cbMode.ItemIndex, False);
      Fixed := cbFixedSize.Checked;
      if Fixed then
        InsertMode := False;
      SwapNibbles := cbSwapNibbles.Checked;
    end;
  finally
    Free;
  end;
end;

{$R *.lfm}

procedure TdlgNewFileAdvanced.btnOKClick(Sender: TObject);
begin
  // a size the editor cannot hold keeps the dialog open
  try
    CheckDataSize(edFileSize.Value);
  except
    ModalResult := mrNone;
    edFileSize.SetFocus;
    raise;
  end;
  SaveWindowState(self);
  SaveConfigInt(self, 'filesize', edFileSize.Value);
  SaveConfigInt(self, 'fillbyte', edFillByte.Value);
  SaveConfigInt(self, 'charset', CharsetToSave(cbMode.ItemIndex, False));
  SaveConfigInt(self, 'fixed', Integer(cbFixedSize.Checked));
  SaveConfigInt(self, 'swap', Integer(cbSwapNibbles.Checked));
end;

procedure TdlgNewFileAdvanced.FormShow(Sender: TObject);
begin
  FillCharsets(cbMode.Items, False);
  LoadWindowState(self);
  edFileSize.Value := LoadConfigInt(self, 'filesize', 2048);
  edFillByte.Value := LoadConfigInt(self, 'fillbyte', 0);
  cbMode.ItemIndex := SaveToCharset(LoadConfigInt(self, 'charset', CHARSET_ANSI), False);
  cbFixedSize.Checked := LoadConfigInt(self, 'fixed', 0) <> 0;
  cbSwapNibbles.Checked := LoadConfigInt(self, 'swap', 0) <> 0;
end;

end.
 