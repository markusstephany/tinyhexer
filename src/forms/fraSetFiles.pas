(*
  Tiny Hexer - settings page: files
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit fraSetFiles;

{$MODE DELPHI}

interface

uses
  Classes, StdCtrls, THButtons, THFields, uGlobalOptions, uSettingsPages;

type
  TFileSettings = class(TGlobalPage)
    lbHeadBackups: TLabel;
    cbCreateBackups: TCheckBox;
    lbBackupExt: TLabel;
    edBackupExt: TTHEdit;
    lbHeadOpenSave: TLabel;
    cbWatchFC: TCheckBox;
    cbPersistentCustomProps: TCheckBox;
    cbADSNames: TCheckBox;
    lbTempPath: TLabel;
    edTempPath: TTHEdit;
    sbSelectTempPath: TTHButton;
    procedure cbCreateBackupsClick(Sender: TObject);
    procedure sbSelectTempPathClick(Sender: TObject);
  public
    class function PageName: string; override;
    class function Title: string; override;
    class function Group: TSettingsGroup; override;
    class function Place: Integer; override;
    procedure Fill; override;
    function Check(out Why: string): Boolean; override;
    procedure Apply; override;
  end;

implementation

uses
  SysUtils, uUtils, THHexEditorEx;

{$R *.lfm}

resourcestring
  STR_TITLE = 'Files';
  STR_BAD_BACKUP_EXT = 'The file extension for backups needs at least one character other than dots and spaces, and none of \ / : * ? " < > |';

class function TFileSettings.PageName: string;
begin
  Result := 'files';
end;

class function TFileSettings.Title: string;
begin
  Result := STR_TITLE;
end;

class function TFileSettings.Group: TSettingsGroup;
begin
  Result := sgProgram;
end;

class function TFileSettings.Place: Integer;
begin
  Result := 20;
end;

procedure TFileSettings.Fill;
begin
  cbCreateBackups.Checked := Options^.CreateBackups;
  edBackupExt.Text := Options^.BackupFileExt;
  cbWatchFC.Checked := DEF_WATCHFILECHANGES;
  cbPersistentCustomProps.Checked := DEF_STORECUSTOMPROPS;
  cbADSNames.Checked := DEF_ALLOW_ADS_FILENAMES;
  edTempPath.Text := Options^.TempPath;
  cbCreateBackupsClick(cbCreateBackups);
end;

function TFileSettings.Check(out Why: string): Boolean;
begin
  Why := '';
  // an empty one keeps the old extension
  if cbCreateBackups.Checked and (edBackupExt.Text <> '') and not IsBackupExtension(edBackupExt.Text) then
    Why := STR_BAD_BACKUP_EXT;
  Result := Why = '';
end;

procedure TFileSettings.Apply;
begin
  Options^.CreateBackups := cbCreateBackups.Checked;
  if IsBackupExtension(edBackupExt.Text) then
    Options^.BackupFileExt := edBackupExt.Text;
  DEF_WATCHFILECHANGES := cbWatchFC.Checked;
  DEF_STORECUSTOMPROPS := cbPersistentCustomProps.Checked;
  DEF_ALLOW_ADS_FILENAMES := cbADSNames.Checked;
  Options^.TempPath := edTempPath.Text;
end;

procedure TFileSettings.cbCreateBackupsClick(Sender: TObject);
begin
  edBackupExt.Enabled := TCheckBox(Sender).Checked;
  lbBackupExt.Enabled := TCheckBox(Sender).Checked;
end;

procedure TFileSettings.sbSelectTempPathClick(Sender: TObject);
var
  s1: string;
begin
  s1 := ExcludeTrailingPathDelimiter(SubstituteEnvVars(edTempPath.Text)) + '\';
  if LSelectDirectory(lbTempPath.Caption, s1, s1) then
    edTempPath.Text := s1;
end;

initialization
  RegisterSettingsPage(TFileSettings);

end.
