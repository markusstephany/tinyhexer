(*
  Tiny Hexer - dialog: text box
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgTextBox;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, Buttons, ComCtrls, uMTHForm, ExtCtrls;

type
  TdlgTextBox = class(TMTHForm)
    memText: TTHMemo;
    pnFooter: TTHFooter;
    btnCopy: TTHButton;
    btnSave: TTHButton;
    btnClose: TTHButton;
    procedure btnCopyClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
  private
    FText: string; // the text as given
  public
  end;

var
  dlgTextBox: TdlgTextBox;

procedure TextBox(const StrMsg, strTitle: string);

implementation

uses uUtils, uStrings,
  THFileGate, THClipGate;

{$R *.lfm}

procedure TextBox(const StrMsg, strTitle: string);
begin
  with TdlgTextBox.Create(Application) do
  try
    btnCopy.Enabled := StrMsg <> '';
    btnSave.Enabled := StrMsg <> '';
    FText := StrMsg;
    // a single LF is a line break too
    memText.Text := AdjustLineBreaks(StrMsg);
    if Trim(strTitle) <> '' then
      Caption := Trim(strTitle);
    ShowModal;
  finally
    Free;
  end;
end;

procedure TdlgTextBox.btnCopyClick(Sender: TObject);
begin
  SetClipText(memText.Text)
end;

procedure TdlgTextBox.btnSaveClick(Sender: TObject);
var
  aName: string;
  Save: TGateSave;
begin
  // the text unchanged, without line break at the end
  if LSave_Dialog(STR_SAVE_TEXTBOX_TITLE,
    STR_OPENSAVE_TEXT_FILTER, aName) then
  begin
    Save := TGateSave.Create(aName);
    try
      if FText <> '' then
        Save.Stream.WriteBuffer(FText[1], Length(FText));
      Save.Commit('');
    finally
      Save.Free;
    end;
  end;
end;

end.
