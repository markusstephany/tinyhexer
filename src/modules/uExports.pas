(*
  Tiny Hexer - module: File/Export
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uExports;

{$mode delphi}

interface

uses
  uModules, uFormats;

type
  TExports = class(TModule)
  private
    FHost: IModuleHost;
    procedure Update(Sender: TObject);
    procedure Execute(Sender: TObject);
    procedure ExecuteView(Sender: TObject);
    procedure Progress(Sender: TObject; Percent: Byte; var Cancel: Boolean);
    procedure GetRange(Selection: Boolean; out First, Count: Int64);
    // the rows for programs that take html with colors, the script cannot do it
    procedure CopyHtml(Selection: Boolean);
    // False: cancelled in the save dialog. Extra: more parameters for a script
    function Run(const Kind: TFormatKind; var Target: string; Selection: Boolean;
      const Extra: string): Boolean;
  public
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

implementation

uses
  SysUtils, Math, uMacro, uScript, uRun, uCmdSpec, uEditorExport, uPersistence, uFormatSettings, fdlgExport;

const
  CMD_EXPORT = 'FileExport';
  CMD_EXPORTVIEW = 'FileExportView';
  INI_EXPORT = 'Export';
  INI_FORMAT = 'Format';
  // of CMD.FileExportView: names and scripts
  VIEW_HTML = 'html';
  VIEW_TEXT = 'text';
  VIEW_SCRIPT = 'ex-dump%s.ths';

resourcestring
  STR_EXPORT = 'Export...';
  STR_EXPORT_HINT = 'Export the data or the selection in another format';
  STR_EXPORT_TITLE = 'Export as';
  STR_EXPORT_FORMAT = 'Unknown export format: %s';
  STR_EXPORT_VIEWFORMAT = 'Unknown export format: %s (html or text)';
  STR_EXPORT_NOSELECTION = '"%s" cannot export a selection';
  STR_EXPORT_NOCLIPBOARD = '"%s" cannot export to the clipboard';

class function TExports.Name: string;
begin
  Result := 'export';
end;

procedure TExports.Start;
begin
  ScriptTypes[fwExport] := RegisterScriptType('EXPORT');
end;

procedure TExports.Stop;
begin
  UnregisterScriptType(ScriptTypes[fwExport]);
  ScriptTypes[fwExport] := SCRIPT_TYPE_UNKNOWN;
end;

procedure TExports.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_EXPORT;
  Cmd.Caption := STR_EXPORT;
  Cmd.Hint := STR_EXPORT_HINT;
  Cmd.Beside := 'FileSaveSelection';
  Cmd.Place := mpBelow;
  Cmd.OnUpdate := Update;
  Cmd.OnExecute := Execute;
  Host.AddCommand(Cmd);

  // for scripts and macros only
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_EXPORTVIEW;
  Cmd.OnUpdate := Update;
  Cmd.OnExecute := ExecuteView;
  Host.AddCommand(Cmd);
end;

procedure TExports.Update(Sender: TObject);
begin
  (Sender as TAction).Enabled := (FHost.CurrentEditor <> nil) and
    (FHost.CurrentEditor.DataSize > 0);
end;

procedure TExports.Progress(Sender: TObject; Percent: Byte; var Cancel: Boolean);
begin
  FHost.ShowProgress(Sender, Percent, Cancel);
end;

procedure TExports.GetRange(Selection: Boolean; out First, Count: Int64);
begin
  with FHost.CurrentEditor do
    if Selection then
    begin
      First := Min(SelStart, SelEnd);
      Count := Abs(SelCount);
    end
    else
    begin
      First := 0;
      Count := DataSize;
    end;
end;

function TExports.Run(const Kind: TFormatKind; var Target: string;
  Selection: Boolean; const Extra: string): Boolean;
var
  First, Count: Int64;
begin
  Result := (Target <> '') or
    FHost.AskSaveName(STR_EXPORT_TITLE, Kind.Filter, Kind.Ext, Target);
  if not Result then
    Exit;
  GetRange(Selection, First, Count);
  FHost.RunScript(Kind.Script, Format('"%s",%d,%d%s', [Target, First, Count, Extra]));
end;

procedure TExports.CopyHtml(Selection: Boolean);
var
  Title: string;
  First, Count: Int64;
begin
  GetRange(Selection, First, Count);
  Title := FHost.CurrentEditor.FileName;
  if not FHost.CurrentEditor.HasFile then
    // drives and processes have only a caption
    Title := CurrentEditorName(FHost);
  BusyBegin;
  try
    CopyViewAsHtml(FHost.CurrentEditor, Title, First, Count, Progress);
  finally
    BusyEnd;
  end;
end;

{ parameters: format, file, selection only, to the clipboard, more for the script: its
  settings as name=value, or the parameters as they are if it has none }
procedure TExports.Execute(Sender: TObject);
var
  Kinds: TFormatKinds;
  Kind: TFormatKind;
  Format, Target, Extra, S: string;
  HasSelection, Selection, Clip: Boolean;
  Extras: array of string;
  i: Integer;
begin
  Update(Sender);
  if not (Sender as TAction).Enabled then
    Exit;
  HasSelection := FHost.CurrentEditor.SelCount <> 0;
  Selection := HasSelection;
  Clip := False;
  Target := '';
  Extra := '';
  Extras := nil;
  if FHost.NextArg(Format) then
  begin
    FHost.NextArg(Target);
    Selection := FHost.NextFlag(Selection) and HasSelection;
    Clip := FHost.NextFlag(False);
    while FHost.NextArg(S) do
    begin
      SetLength(Extras, Length(Extras) + 1);
      Extras[High(Extras)] := S;
    end;
    if not FindFormatKind(fwExport, Format, Kind) then
      raise Exception.CreateFmt(STR_EXPORT_FORMAT, [Format]);
    if Kind.Settings <> nil then
      for S in Extras do
        TakeSettingValue(Kind.Settings, Kind.Values, S);
    if SameText(Target, EXPORT_CLIPBOARD) then
      Clip := True;
    if Selection and not Kind.CanSelection then
      raise Exception.CreateFmt(STR_EXPORT_NOSELECTION, [Kind.Title]);
    if Clip and not Kind.CanClipboard then
      raise Exception.CreateFmt(STR_EXPORT_NOCLIPBOARD, [Kind.Title]);
  end
  else
  begin
    Kinds := FormatKinds(fwExport);
    for i := 0 to High(Kinds) do
      if Kinds[i].Settings <> nil then
        SettingsFromText(Kinds[i].Settings, Kinds[i].Values, LoadConfigString(nil, Kinds[i].Name, '', INI_EXPORT));
    i := IndexOfFormatKind(Kinds, LoadConfigString(nil, INI_FORMAT, '', INI_EXPORT));
    if not AskExport(Kinds, i, Selection, Clip) then
      Exit;
    Kind := Kinds[i];
    Format := Kind.Script;
    SaveConfigString(nil, INI_FORMAT, Kind.Name, INI_EXPORT);
    if Kind.Settings <> nil then
      SaveConfigString(nil, Kind.Name, SettingsToText(Kind.Settings, Kind.Values), INI_EXPORT);
  end;
  if Kind.Settings <> nil then
  begin
    SetLength(Extras, Length(Kind.Settings));
    for i := 0 to High(Extras) do
      Extras[i] := Kind.Settings[i].Name + '=' + Kind.Values[i];
    for S in Kind.Values do
      Extra := Extra + ',' + AnsiQuotedStr(S, '"');
  end
  else
    for S in Extras do
      Extra := Extra + ',' + AnsiQuotedStr(S, '"');
  if Clip then
    Target := EXPORT_CLIPBOARD;
  if not Run(Kind, Target, Selection, Extra) then
    Exit;
  with Sender as TAction do
  begin
    AddParameter(Format);
    AddParameter(Target);
    AddParameter(Selection);
    AddParameter(Clip);
    for S in Extras do
      AddParameter(S);
  end;
end;

{ parameters: html or text, file, selection only. without: the dialog
  with all formats }
procedure TExports.ExecuteView(Sender: TObject);
var
  Kind: TFormatKind;
  Format, Target, S: string;
  Selection: Boolean;
begin
  Update(Sender);
  if not (Sender as TAction).Enabled then
    Exit;
  if not FHost.NextArg(Format) then
  begin
    Execute(Sender);
    Exit;
  end;
  Target := '';
  FHost.NextArg(Target);
  Selection := FHost.CurrentEditor.SelCount <> 0;
  Selection := FHost.NextFlag(Selection) and Selection;
  Format := LowerCase(Format);
  if (Format <> VIEW_HTML) and (Format <> VIEW_TEXT) then
    raise Exception.CreateFmt(STR_EXPORT_VIEWFORMAT, [Format]);
  if (Format = VIEW_HTML) and SameText(Target, EXPORT_CLIPBOARD) then
    CopyHtml(Selection)
  else
  begin
    S := SysUtils.Format(VIEW_SCRIPT, [Format]);
    if not FindFormatKind(fwExport, S, Kind) then
      raise Exception.CreateFmt(STR_EXPORT_FORMAT, [S]);
    if not Run(Kind, Target, Selection, '') then
      Exit;
  end;
  with Sender as TAction do
  begin
    AddParameter(Format);
    AddParameter(Target);
    AddParameter(Selection);
  end;
end;

initialization
  CmdAddMenu(CMD_EXPORT, 'file',
    'Exports the data in another format to a file or the clipboard.',
    'read-editor, write-file?=2, write-clipboard?');
  CmdAddMenu(CMD_EXPORTVIEW, 'file',
    'Exports the rows as the editor shows them as HTML or text.',
    'read-editor, write-file?=2, write-clipboard?');
  RegisterModule(TExports);

end.
