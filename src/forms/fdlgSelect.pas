(*
  Tiny Hexer - dialog: set the selection
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgSelect;

{$MODE DELPHI}

interface

uses
  THButtons, uMTHForm, SysUtils, Classes, Graphics, Controls,
  Forms, Buttons, CalcEditWithButton, StdCtrls;

type
  TdlgSelect = class(TMTHForm)
    Label1: TLabel;
    edCSelStart: TCalcEditWithButton;
    Label2: TLabel;
    edCSelEnd: TCalcEditWithButton;
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
  private
  end;

var
  dlgSelect: TdlgSelect;

implementation

{$R *.lfm}

end.
