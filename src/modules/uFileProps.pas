(*
  Tiny Hexer - module: File/Properties
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uFileProps;

{$mode delphi}

interface

uses
  uModules;

type
  TFileProps = class(TModule)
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
  Classes, uMacro, uCmdSpec, fdlgFileProperties;

const
  CMD_PROPERTIES = 'FileProperties';

resourcestring
  STR_PROPS = 'Properties...';
  STR_PROPS_HINT = 'Display/Modify current file''s properties';

class function TFileProps.Name: string;
begin
  Result := 'fileprops';
end;

procedure TFileProps.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_PROPERTIES;
  Cmd.Caption := STR_PROPS;
  Cmd.Hint := STR_PROPS_HINT;
  Cmd.Beside := 'FileStatistics';
  Cmd.Place := mpBelow;
  Cmd.OnUpdate := Update;
  Cmd.OnExecute := Execute;
  Host.AddCommand(Cmd);
end;

procedure TFileProps.Update(Sender: TObject);
begin
  (Sender as TAction).Enabled := (FHost.CurrentEditor <> nil) and
    FHost.CurrentEditor.HasFile;
end;

procedure TFileProps.Execute(Sender: TObject);
begin
  Update(Sender);
  if (Sender as TAction).Enabled then
    EditFileProperties(FHost);
end;

initialization
  CmdAddMenu(CMD_PROPERTIES, 'file',
    'Shows the attributes and times of the file to change them.',
    'read-file, write-file?');
  RegisterModule(TFileProps);

end.
