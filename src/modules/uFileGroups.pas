(*
  Tiny Hexer - module: file groups
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  a file group (uDataFile) has the names of files. those in the folder of the group
  or below it are relative: the folder can be moved
*)
unit uFileGroups;

{$mode delphi}

interface

uses
  uModules;

type
  TFileGroups = class(TModule)
  private
    FHost: IModuleHost;
    procedure OpenGroup(Sender: TObject);
    procedure SaveUpdate(Sender: TObject);
    procedure SaveGroup(Sender: TObject);
  public
    class function Name: string; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

implementation

uses
  SysUtils, Classes, uMacro, uDataFile, fpjson, uCmdSpec;

const
  CMD_OPENGROUP = 'FileOpenGroup';
  CMD_SAVEGROUP = 'FileSaveGroup';
  KIND = 'file group';
  KEY_FILES = 'files';

resourcestring
  STR_OPENGROUP = 'Open group...';
  STR_OPENGROUP_HINT = 'Open a previously saved group of files';
  STR_OPENGROUP_TITLE = 'Open file group';
  STR_SAVEGROUP = 'Save group...';
  STR_SAVEGROUP_HINT = 'Save the currently opened files as a group';
  STR_SAVEGROUP_TITLE = 'Save file group';
  STR_SAVEGROUP_PROMPT = 'Select the files you want to include in the group:';
  STR_GROUP_FILTER = 'File groups (*.thgroup)|*.thgroup|All files (*.*)|*.*';

class function TFileGroups.Name: string;
begin
  Result := 'filegroup';
end;

procedure TFileGroups.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_OPENGROUP;
  Cmd.Caption := STR_OPENGROUP;
  Cmd.Hint := STR_OPENGROUP_HINT;
  Cmd.Beside := 'FileReload';
  Cmd.Place := mpBelow;
  Cmd.OnExecute := OpenGroup;
  Host.AddCommand(Cmd);

  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_SAVEGROUP;
  Cmd.Caption := STR_SAVEGROUP;
  Cmd.Hint := STR_SAVEGROUP_HINT;
  Cmd.Beside := CMD_OPENGROUP;
  Cmd.Place := mpBelow;
  Cmd.OnUpdate := SaveUpdate;
  Cmd.OnExecute := SaveGroup;
  Host.AddCommand(Cmd);

  Host.AddLine(CMD_OPENGROUP, mpAbove);
  Host.AddLine(CMD_SAVEGROUP, mpBelow);
end;

// c:\..., \\server\...; "a:stream" is a stream of the file a
function IsFullName(const AName: string): Boolean;
begin
  Result := (Copy(AName, 2, 2) = ':\') or (Copy(AName, 1, 2) = '\\');
end;

procedure TFileGroups.OpenGroup(Sender: TObject);
var
  Group, Name: string;
  D: TDataFile;
  L: TJSONArray;
  Files: TStringList;
  i: Integer;
begin
  if not FHost.NextArg(Group) and
    not FHost.AskOpenName(STR_OPENGROUP_TITLE, STR_GROUP_FILTER, Group) then
    Exit;
  Files := TStringList.Create;
  try
    D := TDataFile.Load(Group, KIND);
    try
      L := D.List(D.Root, KEY_FILES);
      for i := 0 to L.Count - 1 do
      begin
        Name := D.TextAt(L, i, KEY_FILES);
        if Name = '' then
          D.Bad(KEY_FILES);
        if not IsFullName(Name) then
          Name := ExtractFilePath(ExpandFileName(Group)) + Name;
        Files.Add(Name);
      end;
    finally
      D.Free;
    end;
    FHost.OpenFiles(Files);
  finally
    Files.Free;
  end;
  (Sender as TAction).AddParameter(Group);
end;

procedure TFileGroups.SaveUpdate(Sender: TObject);
begin
  (Sender as TAction).Enabled := (FHost.CurrentEditor <> nil) and
    FHost.CurrentEditor.HasFile;
end;

procedure TFileGroups.SaveGroup(Sender: TObject);
var
  Group: string;
  Given, All: Boolean;
  Files: TStringList;
  D: TDataFile;
  L: TJSONArray;
  Folder: string;
  i: Integer;
begin
  Given := FHost.NextArg(Group);
  All := Given and FHost.NextFlag(False);
  Files := TStringList.Create;
  try
    for i := 0 to FHost.EditorCount - 1 do
      if FHost.EditorAt(i).HasFile then
        Files.Add(FHost.EditorName(i));
    if (Files.Count > 0) and not All then
      FHost.ChooseEditors(STR_SAVEGROUP_TITLE, STR_SAVEGROUP_PROMPT, Files);
    if Files.Count = 0 then
      Exit;
    if not Given and
      not FHost.AskSaveName(STR_SAVEGROUP_TITLE, STR_GROUP_FILTER, 'thgroup', Group) then
      Exit;
    Folder := ExtractFilePath(ExpandFileName(Group));
    D := TDataFile.Create(KIND);
    try
      L := TJSONArray.Create;
      D.Root.Add(KEY_FILES, L);
      for i := 0 to Files.Count - 1 do
        if SameText(Copy(Files[i], 1, Length(Folder)), Folder) then
          L.Add(Copy(Files[i], Length(Folder) + 1, MaxInt))
        else
          L.Add(Files[i]);
      D.Save(Group);
    finally
      D.Free;
    end;
  finally
    Files.Free;
  end;
  (Sender as TAction).AddParameter(Group);
  (Sender as TAction).AddParameter(All);
end;

initialization
  CmdAddMenu(CMD_OPENGROUP, 'file', 'Opens the files of a file group.',
    'read-file=1, ui');
  CmdAddMenu(CMD_SAVEGROUP, 'file',
    'Saves the list of the open files as a file group.', 'write-file=1');
  RegisterModule(TFileGroups);

end.
