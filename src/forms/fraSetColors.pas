(*
  Tiny Hexer - settings page: colors of the editor
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetColors;

{$MODE DELPHI}

interface

uses
  Classes, Controls, StdCtrls, THFields, THColorPicker, fraEditorLook, uSettingsPages;

type
  TColorSettings = class(TEditorLookPage)
    lbElement: TLabel;
    cbColors: TTHComboBox;
    Label2: TLabel;
    cbFore: TTHColorPicker;
    Label3: TLabel;
    cbBack: TTHColorPicker;
    procedure cbColorsSelect(Sender: TObject);
    procedure cbForeSelect(Sender: TObject);
    procedure HexerMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure HexerSelectionChanged(Sender: TObject);
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Place: Integer; override;
    procedure Fill; override;
    procedure Enter; override;
  end;

implementation

uses
  SysUtils, ColorBox, THHexEditor, CalcEditWithButton;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Colors';

type
  { the hex box of the color dialog is an edit with the calculator button;
    its text is always 6 hex digits without a prefix }
  TColorHexEdit = class
    class procedure GetValue(Sender: TObject; var Value: string);
    class procedure SetValue(Sender: TObject; const IValue: int64; var SValue: string);
  end;

class procedure TColorHexEdit.GetValue(Sender: TObject; var Value: string);
var
  I: Integer;
begin
  Value := Trim(Value);
  if (Value <> '') and (Value[1] = '#') then
    Delete(Value, 1, 1);
  for I := 1 to Length(Value) do
    if not (Value[I] in ['0'..'9', 'a'..'f', 'A'..'F']) then
      Exit;
  if Value <> '' then
    Value := '$' + Value;
end;

class procedure TColorHexEdit.SetValue(Sender: TObject; const IValue: int64; var SValue: string);
begin
  SValue := IntToHex(IValue and $FFFFFF, 6);
end;

function MakeColorHexEdit(AOwner: TComponent): StdCtrls.TEdit;
var
  E: TCalcEditWithButton;
begin
  E := TCalcEditWithButton.Create(AOwner);
  E.NumbersOnly := True;
  E.OnGetValue := TColorHexEdit.GetValue;
  E.OnSetValue := TColorHexEdit.SetValue;
  Result := E;
end;

class function TColorSettings.PageName: string;
begin
  Result := 'colors';
end;

class function TColorSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TColorSettings.Place: Integer;
begin
  Result := 30;
end;

procedure TColorSettings.Fill;
begin
  inherited Fill;
  Hexer.OnMouseDown := HexerMouseDown;
  Hexer.OnSelectionChanged := HexerSelectionChanged;
end;

procedure TColorSettings.Enter;
begin
  inherited Enter;
  cbColorsSelect(cbColors);
end;

procedure TColorSettings.cbColorsSelect(Sender: TObject);
begin
  Label2.Enabled := True;
  Label3.Enabled := True;
  cbFore.Enabled := True;
  cbBack.Enabled := True;
  cbBack.Style := cbBack.Style - [cbIncludeNone];
  with cbColors do
    case ItemIndex of
      0: //Offset
        begin
          cbFore.Selected := Hexer.Colors.Offset;
          cbBack.Selected := Hexer.Colors.OffsetBackGround;
        end;
      1: //Current Offset
        begin
          cbFore.Selected := Hexer.Colors.CurrentOffset;
          cbBack.Selected := Hexer.Colors.CurrentOffsetBackGround;
        end;
      2: //Characters
        begin
          cbFore.Selected := Hexer.Font.Color;
          cbBack.Selected := Hexer.Colors.Background;
        end;
      3: //Even Column
        begin
          cbFore.Selected := Hexer.Colors.EvenColumn;
          cbBack.Selected := Hexer.Colors.Background;
        end;
      4: //Odd Column
        begin
          cbFore.Selected := Hexer.Colors.OddColumn;
          cbBack.Selected := Hexer.Colors.Background;
        end;
      5: //Modified
        begin
          cbFore.Selected := Hexer.Colors.ChangedText;
          cbBack.Selected := Hexer.Colors.ChangedBackground;
        end;
      6: //Grid
        begin
          cbFore.Selected := Hexer.Colors.Grid;
          cbBack.Selected := Hexer.Colors.Background;
        end;
      7: // value editor
        begin
          cbFore.Selected := Hexer.Colors.ValueEditFore;
          cbBack.Selected := Hexer.Colors.ValueEditBack;
        end;
      8: // compare
        begin
          cbFore.Selected := Hexer.Colors.CompareFore;
          cbBack.Selected := Hexer.Colors.CompareBack;
        end;
      9: // inactive sync cursor
        begin
          cbFore.Selected := Hexer.Colors.NonFocusCursorFrame;
          cbBack.Selected := Hexer.Colors.Background;
        end;
     10: // active field background
        begin
          Label2.Enabled := False;
          cbFore.Enabled := False;
          cbBack.Selected := Hexer.Colors.ActiveFieldBackground;
        end;
    else
      Label2.Enabled := False;
      Label3.Enabled := False;
      cbFore.Enabled := False;
      cbBack.Enabled := False;
    end;
end;

procedure TColorSettings.cbForeSelect(Sender: TObject);

  // the one of the active field follows a new background, not a new text color
  procedure SetBackground;
  begin
    if Sender <> cbFore then
    begin
      Hexer.Colors.Background := cbBack.Selected;
      Hexer.Colors.ActiveFieldBackground := cbBack.Selected;
    end;
  end;

begin
  with cbColors do
    case ItemIndex of
      0: //Offset
        begin
          Hexer.Colors.Offset := cbFore.Selected;
          Hexer.Colors.OffsetBackGround := cbBack.Selected;
        end;
      1: //Current Offset
        begin
          Hexer.Colors.CurrentOffset := cbFore.Selected;
          Hexer.Colors.CurrentOffsetBackGround := cbBack.Selected;
        end;
      2: //Characters
        begin
          Hexer.Font.Color := cbFore.Selected;
          SetBackground;
        end;
      3: //Even Column
        begin
          Hexer.Colors.EvenColumn := cbFore.Selected;
          SetBackground;
        end;
      4: //Odd Column
        begin
          Hexer.Colors.OddColumn := cbFore.Selected;
          SetBackground;
        end;
      5: //Modified
        begin
          Hexer.Colors.ChangedText := cbFore.Selected;
          Hexer.Colors.ChangedBackground := cbBack.Selected;
        end;
      6: //Grid
        begin
          Hexer.Colors.Grid := cbFore.Selected;
          SetBackground;
        end;
      7: // value editor
        begin
          Hexer.Colors.ValueEditFore := cbFore.Selected;
          Hexer.Colors.ValueEditBack := cbBack.Selected;
        end;
      8: // compare
        begin
          Hexer.Colors.CompareFore := cbFore.Selected;
          Hexer.Colors.CompareBack := cbBack.Selected;
        end;
      9: // inactive sync cursor
        begin
          Hexer.Colors.NonFocusCursorFrame := cbFore.Selected;
          SetBackground;
        end;
      10: // active field background
        Hexer.Colors.ActiveFieldBackground := cbBack.Selected;
    end;
end;

procedure TColorSettings.HexerMouseDown(Sender: TObject; Button:
  TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  grc: THHexEditor.TGridCoord;
begin
  if Shift = [ssLeft] then
  begin
    grc := Hexer.MouseCoord(X, Y);
    with grc do
      if ((Y = 0) and (X <> Hexer.Col)) or ((X = 0) and (Y <> Hexer.Row))
        then
      begin
        cbColors.ItemIndex := 0;
        cbColorsSelect(cbColors);
      end
      else if ((Y = 0) and (X = Hexer.Col)) or ((X = 0) and (Y = Hexer.Row))
        then
      begin
        cbColors.ItemIndex := 1;
        cbColorsSelect(cbColors);
      end;
  end;
end;

procedure TColorSettings.HexerSelectionChanged(Sender: TObject);
var
  LIntPos: Integer;
begin
  with Hexer do
  begin
    LIntPos := GetCursorPos;
    if LIntPos in [22, 23] then
    begin
      cbColors.ItemIndex := 7;
      cbColorsSelect(cbColors);
    end
    else if LIntPos in [32, 33] then
    begin
      cbColors.ItemIndex := 8;
      cbColorsSelect(cbColors);
    end
    else if LIntPos in [2, 3] then
    begin
      cbColors.ItemIndex := 5;
      cbColorsSelect(cbColors);
    end
    else if InCharField then
    begin
      cbColors.ItemIndex := 2;
      cbColorsSelect(cbColors);
    end
    else
    begin
      if ((LIntPos div BytesPerColumn) mod 2) <> 0 then
        LIntPos := 3
      else
        LIntPos := 4;
      cbColors.ItemIndex := LIntPos;
      cbColorsSelect(cbColors);
    end;
  end;

end;

initialization
  THColorEditFactory := MakeColorHexEdit;
  RegisterSettingsPage(TColorSettings);

end.
