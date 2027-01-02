(*
  Tiny Hexer - dialog: the log
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgLog;

{$MODE DELPHI}

interface

uses
  THButtons, THFields, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls, uMTHForm;

type
  { the recent entries of the log and its settings }
  TdlgLog = class(TMTHForm)
    pnFilter: TPanel;
    lbLevel: TLabel;
    cbLevel: TTHComboBox;
    lbCategory: TLabel;
    edCategory: TTHEdit;
    btnRefresh: TTHButton;
    memLog: TTHMemo;
    pnSettings: TPanel;
    cbLogFile: TCheckBox;
    lbLevels: TLabel;
    edLevels: TTHEdit;
    btnApply: TTHButton;
    pnFooter: TTHFooter;
    btnClose: TTHButton;
    btnCopy: TTHButton;
    btnFolder: TTHButton;
    procedure FormShow(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnApplyClick(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnFolderClick(Sender: TObject);
    procedure cbLevelChange(Sender: TObject);
  end;

procedure ShowLog;

implementation

uses
  Windows, Math, uLog, uPersistence, uUtils, uVclDialogs,
  THClipGate;

{$R *.lfm}

const
  STR_LOG_NONE = 'No entries.';
  STR_LOG_BAD_LEVELS = 'These parts of the levels were not understood: %s';
  // the newest entries shown at most (the memory keeps 2000)
  MAX_SHOWN = 2000;

procedure ShowLog;
begin
  with TdlgLog.Create(Application) do
  try
    ShowModal;
  finally
    Free;
  end;
end;

procedure TdlgLog.FormShow(Sender: TObject);
var
  L: TLogLevel;
begin
  cbLevel.Items.Clear;
  for L := Low(TLogLevel) to Pred(llOff) do
    cbLevel.Items.Add(LOG_LEVEL_NAMES[L]);
  cbLevel.ItemIndex := 0;
  cbLogFile.Checked := LoadConfigInt(nil, 'LogFile', 1) <> 0;
  edLevels.Text := LoadConfigString(nil, 'LogLevels', '');
  btnFolder.Enabled := LogFileName <> '';
  btnRefreshClick(nil);
end;

procedure TdlgLog.btnRefreshClick(Sender: TObject);
var
  S: string;
begin
  LogFlush;
  S := LogRecentText(LogRecent, TLogLevel(Max(0, cbLevel.ItemIndex)),
    Trim(edCategory.Text), MAX_SHOWN);
  if S = '' then
    S := STR_LOG_NONE;
  memLog.Text := S;
  btnCopy.Enabled := S <> STR_LOG_NONE;
  // the newest entry in view
  memLog.SelStart := Length(memLog.Text);
end;

procedure TdlgLog.cbLevelChange(Sender: TObject);
begin
  btnRefreshClick(nil);
end;

procedure TdlgLog.btnApplyClick(Sender: TObject);
var
  Bad: string;
begin
  // the levels at once; the file from the next start
  LogResetLevels;
  Bad := LogApplyLevels(edLevels.Text);
  SaveConfigString(nil, 'LogLevels', Trim(edLevels.Text));
  SaveConfigInt(nil, 'LogFile', Ord(cbLogFile.Checked));
  if Bad <> '' then
    MessageDlg(Format(STR_LOG_BAD_LEVELS, [Bad]), mtWarning, [mbOK], 0);
  btnRefreshClick(nil);
end;

procedure TdlgLog.btnCopyClick(Sender: TObject);
begin
  SetClipText(memLog.Text);
end;

procedure TdlgLog.btnFolderClick(Sender: TObject);
begin
  if LogFileName <> '' then
    ShowInExplorer(LogFileName);
end;

end.
