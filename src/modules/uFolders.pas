(*
  Tiny Hexer - module: functions for folders in scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uFolders;

{$mode delphi}

interface

uses
  uModules, uPlugins;

type
  TFolders = class(TModule)
  private
    procedure FileList(Sender: TCustomPlugin; const Args: TPluginVars;
      var Res: TPluginVar);
    procedure FolderCreate(Sender: TCustomPlugin; const Args: TPluginVars;
      var Res: TPluginVar);
  public
    class function Name: string; override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

implementation

uses
  Classes, uCmdEffect, uExpression, THFileGate;

class function TFolders.Name: string;
begin
  Result := 'folders';
end;

procedure TFolders.AddFunctions(Script: TCustomPlugin);
begin
  Script.AddExtFunc('FILELIST', 1, 1, vkText, FileList, nil, [ceFileRead]);
  Script.AddExtFunc('FOLDERCREATE', 1, 1, vkByte, FolderCreate, nil, [ceFileWrite]);
end;

procedure TFolders.FileList(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  L: TStringList;
begin
  L := GateList(Sender.TextVarValue(Args[0]));
  try
    L.LineBreak := #10;
    L.SkipLastLineBreak := True;
    Res._Tag.HasTag := False;
    Res.Kind := vkText;
    Res.T_Value := L.Text;
  finally
    L.Free;
  end;
end;

procedure TFolders.FolderCreate(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
begin
  Res._Tag.HasTag := False;
  Res.Kind := vkByte;
  Res.B_Value := Ord(GateFolder(Sender.TextVarValue(Args[0])));
end;

initialization
  RegisterModule(TFolders);

end.
