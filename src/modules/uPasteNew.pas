(*
  Tiny Hexer - module: paste the clipboard into a new editor window
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uPasteNew;

{$mode delphi}

interface

uses
  uModules;

type
  TPasteNew = class(TModule)
  private
    FHost: IModuleHost;
    procedure Update(Sender: TObject);
    procedure Execute(Sender: TObject);
  public
    class function Name: string; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

implementation

uses
  Windows, Classes, ActnList, THHexEditorEx, uCmdSpec;

const
  CMD_PASTENEW = 'EditPasteToNew';

resourcestring
  STR_PASTENEW = 'Paste to new';
  STR_PASTENEW_HINT = 'Insert clipboard contents into new editor window';

class function TPasteNew.Name: string;
begin
  Result := 'pastenew';
end;

procedure TPasteNew.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_PASTENEW;
  Cmd.Caption := STR_PASTENEW;
  Cmd.Hint := STR_PASTENEW_HINT;
  Cmd.Beside := 'EditPaste';
  Cmd.Place := mpBelow;
  Cmd.OnUpdate := Update;
  Cmd.OnExecute := Execute;
  Host.AddCommand(Cmd);
end;

procedure TPasteNew.Update(Sender: TObject);
begin
  (Sender as TCustomAction).Enabled := CountClipboardFormats > 0;
end;

procedure TPasteNew.Execute(Sender: TObject);
var
  E: TTHHexEditorEx;
  Insert: Boolean;
begin
  E := FHost.NewEditor;
  Insert := E.InsertMode; // as set in the options
  E.InsertMode := True;
  try
    if E.CanPaste then
      E.CBPaste;
  finally
    // an unknown format, or the question for the format was cancelled
    if E.DataSize = 0 then
      FHost.CloseEditor(E)
    else
    begin
      // the pasted data are selected
      E.Seek(0, soFromBeginning);
      E.InsertMode := Insert;
    end;
  end;
end;

initialization
  CmdAddMenu(CMD_PASTENEW, 'edit',
    'Inserts the contents of the clipboard into a new editor window.',
    'read-clipboard, change-editor');
  RegisterModule(TPasteNew);

end.
