(*
  Tiny Hexer - dialog: write to process memory
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgWriteProcess;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, uMTHForm, SysUtils, Classes, Graphics, Controls,
  StdCtrls, Forms, Buttons, THHexEditor, CalcEditWithButton;

type
  TdlgWriteProcess = class(TMTHForm)
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    Label1: TLabel;
    edCBase: TCalcEditWithButton;
    btnHelp: TTHButton;
    Label2: TLabel;
    edProcess: TTHEdit;
    cbSelectedOnly: TCheckBox;
    procedure edCBaseChange(Sender: TObject);
  private
    function GetBaseAddress: PtrUInt;
    procedure SetBaseAddress(const Value: PtrUInt);
    procedure SetProcess(const Value: string);
    function GetSelectedOnly: boolean;
    procedure SetAllowSelectedOnly(const Value: boolean);
  public
    property BaseAddress: PtrUInt read GetBaseAddress write SetBaseAddress;
    property Process: string write SetProcess;
    property SelectedOnly: boolean read GetSelectedOnly;
    property AllowSelectedOnly: boolean write SetAllowSelectedOnly;
  end;

var
  dlgWriteProcess: TdlgWriteProcess;

implementation
uses
  uUtils, uDataConv;

{$R *.lfm}

procedure TdlgWriteProcess.edCBaseChange(Sender: TObject);
begin
  btnOK.Enabled := edCBase.IsValidInput;
end;

function TdlgWriteProcess.GetBaseAddress: PtrUInt;
begin
  Result := edCBase.Value;
end;

procedure TdlgWriteProcess.SetBaseAddress(const Value: PtrUInt);
begin
  edCBase.Value := Value;
end;

procedure TdlgWriteProcess.SetProcess(const Value: string);
begin
  edProcess.Text := Value;
end;

function TdlgWriteProcess.GetSelectedOnly: boolean;
begin
  Result := cbSelectedOnly.Checked;
end;

procedure TdlgWriteProcess.SetAllowSelectedOnly(const Value: boolean);
begin
  cbSelectedOnly.Enabled := Value;
  cbSelectedOnly.Checked := Value;
end;

end.
