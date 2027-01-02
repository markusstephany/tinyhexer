(*
  Tiny Hexer - dialog: insert a part of a file
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgInsertPartialFile;

{$MODE DELPHI}

interface

uses
  THButtons, uMTHForm, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, Buttons, CalcEditWithButton, StdCtrls;

type
  TdlgInsertPartialFile = class(TMTHForm)
    Label1: TLabel;
    edCStart: TCalcEditWithButton;
    lbStartHint: TLabel;
    lbEndHint: TLabel;
    Label2: TLabel;
    edCEnd: TCalcEditWithButton;
    btnHelp: TTHButton;
    btnCancel: TTHButton;
    btnOK: TTHButton;
    pnFooter: TTHFooter;
  private
  public
  end;

var
  dlgInsertPartialFile: TdlgInsertPartialFile;

implementation

{$R *.lfm}

end.
 