(*
  Tiny Hexer - settings page: editing
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetEditing;

{$MODE DELPHI}

interface

uses
  StdCtrls, CalcEditWithButton, THFields, uGlobalOptions, uSettingsPages;

type
  TEditingSettings = class(TGlobalPage)
    lbHeadInput: TLabel;
    cbInitialINSMode: TCheckBox;
    cbHexLowerCase: TCheckBox;
    cbOLE: TCheckBox;
    lbHeadUndo: TLabel;
    cbUndoAfterSave: TCheckBox;
    Label5: TLabel;
    edCMaxUndo: TCalcEditWithButton;
    lbHeadChars: TLabel;
    Label4: TLabel;
    edRepl: TTHEdit;
    lbHeadClipboard: TLabel;
    cbCBHexText: TCheckBox;
    cbCBPreserve: TCheckBox;
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    procedure Fill; override;
    procedure Apply; override;
  end;

implementation

{$R *.lfm}

resourcestring
  STR_TITLE = 'Editing';

class function TEditingSettings.PageName: string;
begin
  Result := 'editing';
end;

class function TEditingSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TEditingSettings.Group: TSettingsGroup;
begin
  Result := sgEditor;
end;

class function TEditingSettings.Place: Integer;
begin
  Result := 10;
end;

procedure TEditingSettings.Fill;
begin
  cbInitialINSMode.Checked := Options^.InitialInsertMode;
  cbHexLowerCase.Checked := Options^.HexLowerChars;
  cbOLE.Checked := Options^.OLEDragAndDrop;
  cbUndoAfterSave.Checked := Options^.UndoAfterSave;
  edCMaxUndo.Value := Options^.MaxUndoBuffer div 1024;
  edRepl.Text := Options^.EscapeChar;
  cbCBHexText.Checked := Options^.ClipBoardTextIsHex;
  cbCBPreserve.Checked := Options^.ClipboardIsPersistent;
end;

procedure TEditingSettings.Apply;
begin
  Options^.InitialInsertMode := cbInitialINSMode.Checked;
  Options^.HexLowerChars := cbHexLowerCase.Checked;
  Options^.OLEDragAndDrop := cbOLE.Checked;
  Options^.UndoAfterSave := cbUndoAfterSave.Checked;
  Options^.MaxUndoBuffer := edCMaxUndo.Value * 1024;
  Options^.EscapeChar := (edRepl.Text + '.')[1];
  Options^.ClipBoardTextIsHex := cbCBHexText.Checked;
  Options^.ClipboardIsPersistent := cbCBPreserve.Checked;
end;

initialization
  RegisterSettingsPage(TEditingSettings);

end.
