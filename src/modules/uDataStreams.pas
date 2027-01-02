(*
  Tiny Hexer - module: Tools/Alternate data streams
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uDataStreams;

{$mode delphi}

interface

uses
  uModules;

type
  TDataStreams = class(TModule)
  private
    FHost: IModuleHost;
    procedure Execute(Sender: TObject);
  public
    class function Name: string; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

implementation

uses
  Forms, uCmdSpec, fdlgFindADS;

const
  CMD_STREAMS = 'ToolsManageADS';

resourcestring
  STR_STREAMS = 'Alternate data streams...';
  STR_STREAMS_HINT =
    'Manage (load, save, delete) alternate data streams (ADS) on NTFS';

class function TDataStreams.Name: string;
begin
  Result := 'datastreams';
end;

procedure TDataStreams.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_STREAMS;
  Cmd.Caption := STR_STREAMS;
  Cmd.Hint := STR_STREAMS_HINT;
  Cmd.Beside := 'ToolsStructureViewer';
  Cmd.Place := mpAbove;
  Cmd.OnExecute := Execute;
  Host.AddCommand(Cmd);
end;

procedure TDataStreams.Execute(Sender: TObject);
begin
  with TdlgFindADS.Create(Application) do
  try
    Host := FHost;
    ShowModal;
  finally
    Free;
  end;
end;

initialization
  CmdAddMenu(CMD_STREAMS, 'tools',
    'Shows the alternate data streams of a file to change them.',
    'read-file, write-file?, delete-file?');
  RegisterModule(TDataStreams);

end.
