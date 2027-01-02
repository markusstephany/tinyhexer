(*
  Tiny Hexer - dialog: paste over a file
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgPasteOverFile;

{$MODE DELPHI}

interface

uses
  THButtons, THPanels, THFields, uMTHForm, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, Buttons, CalcEditWithButton;

type
  TdlgPasteOverFile = class(TMTHForm)
    Label1: TLabel;
    Label2: TLabel;
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    edCStart: TCalcEditWithButton;
    lbStartHint: TLabel;
    btnHelp: TTHButton;
    edFileName: TTHEdit;
    cbSelectedOnly: TCheckBox;
    Label3: TTHInfoBar;
    procedure edCStartChange(Sender: TObject);
  private
  public
  end;

var
  dlgPasteOverFile: TdlgPasteOverFile;

implementation
uses
  THHexEditor;

{$R *.lfm}

procedure TdlgPasteOverFile.edCStartChange(Sender: TObject);
begin
  btnOK.Enabled := (edCStart.Text <> '') and (edCStart.IsValidInput);
end;

end.
