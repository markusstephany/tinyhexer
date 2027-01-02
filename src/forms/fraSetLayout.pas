(*
  Tiny Hexer - settings page: layout of the editor
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetLayout;

{$MODE DELPHI}

interface

uses
  Classes, Graphics, Controls, StdCtrls, Dialogs, ComCtrls, THButtons, THFields,
  fraEditorLook, uSettingsPages;

type
  TLayoutSettings = class(TEditorLookPage)
    lbHeadRows: TLabel;
    cbFixedRowSize: TCheckBox;
    edBPR: TTHEdit;
    udBPR: TTHUpDown;
    Label16: TLabel;
    edBPC: TTHEdit;
    udBPC: TTHUpDown;
    Label17: TLabel;
    edBPB: TTHEdit;
    udBPB: TTHUpDown;
    lbHeadDisplay: TLabel;
    cbGridlines: TCheckBox;
    cbRulerBar: TCheckBox;
    cb3DGutter: TCheckBox;
    cbSwapNybbles: TCheckBox;
    cbFixedFile: TCheckBox;
    btnFont: TTHButton;
    FontDialog1: TFontDialog;
    procedure cbFixedRowSizeClick(Sender: TObject);
    procedure btnFontClick(Sender: TObject);
    procedure cbSwapNybblesClick(Sender: TObject);
    procedure cbGridlinesClick(Sender: TObject);
    procedure cb3DGutterClick(Sender: TObject);
    procedure cbRulerBarClick(Sender: TObject);
    procedure udBPRClick(Sender: TObject; Button: TUDBtnType);
    procedure udBPCClick(Sender: TObject; Button: TUDBtnType);
    procedure udBPBClick(Sender: TObject; Button: TUDBtnType);
    procedure edBPRChange(Sender: TObject);
    procedure edBPCChange(Sender: TObject);
    procedure edBPBChange(Sender: TObject);
    procedure HexerMouseWheel(Sender: TObject; Shift: TShiftState;
      WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
  private
    FCanChange: Boolean;
    procedure ShowRowSize;
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Place: Integer; override;
    procedure Fill; override;
    procedure Enter; override;
    procedure Leave; override;
  end;

implementation

uses
  SysUtils;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Layout';

class function TLayoutSettings.PageName: string;
begin
  Result := 'layout';
end;

class function TLayoutSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TLayoutSettings.Place: Integer;
begin
  Result := 20;
end;

procedure TLayoutSettings.Fill;
begin
  inherited Fill;
  Hexer.OnMouseWheel := HexerMouseWheel;
end;

procedure TLayoutSettings.Enter;
begin
  FCanChange := False;
  try
    inherited Enter;
    udBPR.Increment := 1 + Ord(Hexer.Charset.Wide);
    udBPC.Increment := udBPR.Increment;
    udBPR.Position := Hexer.BytesPerRow;
    udBPC.Position := Hexer.BytesPerColumn;
    udBPB.Position := Hexer.BytesPerBlock;
    cbFixedRowSize.Checked := not Hexer.AutoBytesPerRow;
    ShowRowSize;
    cbGridLines.Checked := Hexer.DrawGridLines;
    cbRulerBar.Checked := Hexer.ShowRuler;
    cb3DGutter.Checked := Hexer.DrawGutter3D;
    cbSwapNybbles.Checked := Hexer.SwapNibbles;
    cbFixedFile.Checked := Look^.FixedSize or not Look^.CanFixSize;
    cbFixedFile.Enabled := Look^.CanFixSize;
  finally
    FCanChange := True;
  end;
end;

procedure TLayoutSettings.Leave;
begin
  inherited Leave;
  if Look^.CanFixSize and (Look^.FixedSize <> cbFixedFile.Checked) then
  begin
    Look^.FixedSize := cbFixedFile.Checked;
    Look^.SizeChanged := True;
  end;
end;

procedure TLayoutSettings.ShowRowSize;
begin
  udBPR.Enabled := not Hexer.AutoBytesPerRow;
  edBPR.Enabled := udBPR.Enabled;
end;

procedure TLayoutSettings.cbFixedRowSizeClick(Sender: TObject);
begin
  Hexer.AutoBytesPerRow := not cbFixedRowSize.Checked;
  ShowRowSize;
end;

procedure TLayoutSettings.cbSwapNybblesClick(Sender: TObject);
begin
  with Hexer do
    SwapNibbles := TCheckBox(Sender).Checked;
end;

procedure TLayoutSettings.cbGridlinesClick(Sender: TObject);
begin
  with Hexer do
    DrawGridLines := TCheckBox(Sender).Checked;
end;

procedure TLayoutSettings.cb3DGutterClick(Sender: TObject);
begin
  with Hexer do
    DrawGutter3D := TCheckBox(Sender).Checked;
end;

procedure TLayoutSettings.cbRulerBarClick(Sender: TObject);
begin
  with Hexer do
    ShowRuler := TCheckBox(Sender).Checked;
end;

procedure TLayoutSettings.udBPRClick(Sender: TObject; Button: TUDBtnType);
begin
  try
    Hexer.BytesPerRow := TUpDown(Sender).Position;
  except
    TUpDown(Sender).Position := Hexer.BytesPerRow;
  end;
end;

procedure TLayoutSettings.udBPCClick(Sender: TObject; Button: TUDBtnType);
begin
  try
    Hexer.BytesPerColumn := TUpDown(Sender).Position;
  except
    TUpDown(Sender).Position := Hexer.BytesPerColumn;
  end;
end;

procedure TLayoutSettings.edBPRChange(Sender: TObject);
var
  i: integer;
begin
  if not FCanChange then
    Exit;
  try
    i := StrToIntDef(edBPR.Text, udBPR.Position);
    if i <> Hexer.BytesPerRow then
    begin
      udBPR.Position := i;
      Hexer.BytesPerRow := i;
    end;
  except
    udBPR.Position := Hexer.BytesPerRow;
  end;
end;

procedure TLayoutSettings.edBPCChange(Sender: TObject);
var
  i: integer;
begin
  if not FCanChange then
    Exit;
  try
    i := StrToIntDef(edBPC.Text, udBPC.Position);
    if i <> Hexer.BytesPerColumn then
    begin
      udBPC.Position := i;
      Hexer.BytesPerColumn := i;
    end;
  except
    udBPC.Position := Hexer.BytesPerColumn;
  end;
end;

procedure TLayoutSettings.edBPBChange(Sender: TObject);
var
  i: integer;
begin
  if not FCanChange then
    Exit;
  try
    i := StrToIntDef(edBPB.Text, udBPB.Position);
    if i <> Hexer.BytesPerBlock then
    begin
      udBPB.Position := i;
      Hexer.BytesPerBlock := i;
    end;
  except
    udBPB.Position := Hexer.BytesPerBlock;
  end;
end;

procedure TLayoutSettings.udBPBClick(Sender: TObject; Button: TUDBtnType);
begin
  try
    Hexer.BytesPerBlock := TUpDown(Sender).Position;
  except
    TUpDown(Sender).Position := Hexer.BytesPerBlock;
  end;
end;

procedure TLayoutSettings.btnFontClick(Sender: TObject);
var
  LfntTemp: TFont;
begin
  LfntTemp := TFont.Create;
  try
    LfntTemp.Assign(Hexer.Font);
    with FontDialog1 do
    begin
      Options := Options + [fdApplyButton];
      Font.Assign(LfntTemp);
      if FontDialog1.Execute then
        Hexer.Font.Assign(Font)
      else
        Hexer.Font.Assign(LfntTemp);
    end;
  finally
    LfntTemp.Free;
  end;
end;

procedure TLayoutSettings.HexerMouseWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
begin
  udBPR.Position := Hexer.BytesPerRow;
  udBPC.Position := Hexer.BytesPerColumn;
  udBPB.Position := Hexer.BytesPerBlock;
end;

initialization
  RegisterSettingsPage(TLayoutSettings);

end.
