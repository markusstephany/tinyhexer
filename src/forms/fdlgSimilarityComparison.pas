(*
  Tiny Hexer - dialog: similarity comparison
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgSimilarityComparison;

{$MODE DELPHI}

interface

uses
  THFloat80,
  THButtons, THFields, uMTHForm, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls, Buttons, THDataTypes;

type
  TdlgSimilarityComparison = class(TMTHForm)
    btnOK: TTHButton;
    pnFooter: TTHFooter;
    btnCancel: TTHButton;
    btnHelp: TTHButton;
    Label1: TLabel;
    cbType: TTHComboBox;
    Label2: TLabel;
    edmaxdev: TTHEdit;
    cbSelectionOnly: TCheckBox;
    cbBigEndian: TCheckBox;
    procedure cbTypeChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    function GetCType: TNumberType;
    function GetCValue: TFloat80;
    procedure SetCType(const Value: TNumberType);
    procedure SetCValue(const Value: TFloat80);
  public
    property CValue: TFloat80 read GetCValue write SetCValue;
    property CType: TNumberType read GetCType write SetCType;
  end;

var
  dlgSimilarityComparison: TdlgSimilarityComparison;

function SelectSimilarityComparisonOptions(const CanDoSel: boolean; var dType: TNumberType; var dBias:
  TFloat80; var dSelOnly, dBigEndian: boolean): boolean;

implementation
uses
  uExpression;

{$R *.lfm}

function SelectSimilarityComparisonOptions(const CanDoSel: boolean; var dType: TNumberType; var dBias:
  TFloat80; var dSelOnly, dBigEndian: boolean): boolean;
begin
  with TdlgSimilarityComparison.Create(Application) do
  try
    CValue := dBias;
    CType := dType;
    cbSelectionOnly.Enabled := CanDoSel;
    cbSelectionOnly.Checked := CanDoSel and dSelOnly;
    cbBigEndian.Checked := dBigEndian;
    Result := ShowModal = mrOK;
    if Result then
    begin
      dSelOnly := CanDoSel and cbSelectionOnly.Checked;
      dType := CType;
      dBias := CValue;
      dBigEndian := cbBigEndian.Checked;
    end;
  finally
    Free;
  end;
end;

procedure TdlgSimilarityComparison.cbTypeChange(Sender: TObject);
var
  b: boolean;
begin
  b := True;
  try
    StrToFloat(edmaxdev.Text);
  except
    try
      ExprStrToFloat(edmaxdev.Text);
    except
      b := False;
    end;
  end;
  btnOK.Enabled := b and (cbType.ItemIndex > -1);
end;

procedure TdlgSimilarityComparison.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to DataTypeCount - 1 do
    if DataTypes(i) is TNumberType then
      cbType.Items.AddObject(DataTypes(i).Name, DataTypes(i));
  cbType.ItemIndex := -1;
  btnOK.Enabled := False;
end;

function TdlgSimilarityComparison.GetCType: TNumberType;
begin
  Result := nil;
  if cbType.ItemIndex > -1 then
    Result := TNumberType(cbType.Items.Objects[cbType.ItemIndex]);
end;

function TdlgSimilarityComparison.GetCValue: TFloat80;
begin
  try
    try
      Result := StrToFloat80(edmaxdev.Text, FormatSettings);
    except
      Result := ExprStrToFloat(edmaxdev.Text);
    end;
  except
    Result := 0;
  end;
  Result := F80Abs(Result);
  if (CType = nil) or CType.Whole then
    Result := F80Round(Result);
end;

procedure TdlgSimilarityComparison.SetCType(
  const Value: TNumberType);
begin
  cbType.ItemIndex := cbType.Items.IndexOfObject(Value);
  cbTypeChange(nil);
end;

procedure TdlgSimilarityComparison.SetCValue(const Value: TFloat80);
begin
  try
    try
      edmaxdev.Text := FloatToStr(F80ToExtended(Value));
    except
      edmaxdev.Text := ExprFloatToStr(Value);
    end;
  except
    edmaxdev.Text := '0';
  end;
  cbTypeChange(nil);
end;

end.

 