(*
  Tiny Hexer - module: File/Import
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uImports;

{$mode delphi}

interface

uses
  uModules;

type
  TImports = class(TModule)
  private
    FHost: IModuleHost;
    function CanChange: Boolean;
    procedure UpdateCurrent(Sender: TObject);
    procedure UpdateClipboard(Sender: TObject);
    procedure UpdateClipboardCurrent(Sender: TObject);
    procedure ExecuteFile(Sender: TObject);
    procedure ExecuteCurrent(Sender: TObject);
    procedure ExecuteClipboard(Sender: TObject);
    procedure ExecuteClipboardCurrent(Sender: TObject);
    procedure Run(Sender: TObject; Clipboard, Current: Boolean);
  public
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

implementation

uses
  LCLType, SysUtils, Classes, Clipbrd, uMacro, uScript, uCmdSpec, uFormats, fdlgExport;

const
  MENU_IMPORT = '_FileImport';
  CMD_IMPORT = 'FileImport';
  CMD_CURRENT = 'FileImportCurrent';
  CMD_CLIP = 'FileImportFromClipboard';
  CMD_CLIP_CURRENT = 'FileImportCurrentFromClipboard';
  // for the script: where the data come from and go to
  FROM_CLIPBOARD = '::clipboard';
  TO_CURRENT = '::current';
  TO_NEW = '::new';

resourcestring
  STR_IMPORT_MENU = 'Import';
  STR_IMPORT = 'Import...';
  STR_IMPORT_HINT = 'Import data from a file in a specific format';
  STR_IMPORT_CUR = 'Import to current file...';
  STR_IMPORT_CUR_HINT =
    'Import data from a file in a specific format into the current file';
  STR_IMPORT_CLIP = 'Import from clipboard...';
  STR_IMPORT_CLIP_HINT = 'Import data in a specific format from the clipboard';
  STR_IMPORT_CLIP_CUR = 'Import from clipboard to current file...';
  STR_IMPORT_CLIP_CUR_HINT =
    'Import data in a specific format from the clipboard into the current file';
  STR_IMPORT_TITLE = 'Import from';
  STR_IMPORT_FORMAT = 'Unknown import format: %s';

class function TImports.Name: string;
begin
  Result := 'import';
end;

procedure TImports.Start;
begin
  ScriptTypes[fwImport] := RegisterScriptType('IMPORT');
end;

procedure TImports.Stop;
begin
  UnregisterScriptType(ScriptTypes[fwImport]);
  ScriptTypes[fwImport] := SCRIPT_TYPE_UNKNOWN;
end;

procedure TImports.AddMenus(const Host: IModuleHost);

  procedure Add(const Name, Caption, Hint, Beside: string; Place: TMenuPlace;
    OnUpdate, OnExecute: TNotifyEvent);
  var
    Cmd: TModuleCommand;
  begin
    Cmd := Default(TModuleCommand);
    Cmd.Name := Name;
    Cmd.Caption := Caption;
    Cmd.Hint := Hint;
    Cmd.Beside := Beside;
    Cmd.Place := Place;
    Cmd.OnUpdate := OnUpdate;
    Cmd.OnExecute := OnExecute;
    Host.AddCommand(Cmd);
  end;

begin
  FHost := Host;
  Host.AddMenu(MENU_IMPORT, STR_IMPORT_MENU, 'FileSaveSelection', mpBelow);
  Host.AddLine('FileSaveSelection', mpBelow);
  Add(CMD_IMPORT, STR_IMPORT, STR_IMPORT_HINT, MENU_IMPORT, mpSubTop, nil, ExecuteFile);
  Add(CMD_CURRENT, STR_IMPORT_CUR, STR_IMPORT_CUR_HINT, CMD_IMPORT, mpBelow,
    UpdateCurrent, ExecuteCurrent);
  Add(CMD_CLIP, STR_IMPORT_CLIP, STR_IMPORT_CLIP_HINT, CMD_CURRENT, mpBelow,
    UpdateClipboard, ExecuteClipboard);
  Add(CMD_CLIP_CURRENT, STR_IMPORT_CLIP_CUR, STR_IMPORT_CLIP_CUR_HINT, CMD_CLIP,
    mpBelow, UpdateClipboardCurrent, ExecuteClipboardCurrent);
end;

function TImports.CanChange: Boolean;
begin
  Result := (FHost.CurrentEditor <> nil) and not FHost.CurrentEditor.ReadOnlyView;
end;

procedure TImports.UpdateCurrent(Sender: TObject);
begin
  (Sender as TAction).Enabled := CanChange;
end;

procedure TImports.UpdateClipboard(Sender: TObject);
begin
  (Sender as TAction).Enabled := Clipboard.HasFormat(CF_TEXT);
end;

procedure TImports.UpdateClipboardCurrent(Sender: TObject);
begin
  (Sender as TAction).Enabled := CanChange and Clipboard.HasFormat(CF_TEXT);
end;

procedure TImports.ExecuteFile(Sender: TObject);
begin
  Run(Sender, False, False);
end;

procedure TImports.ExecuteCurrent(Sender: TObject);
begin
  UpdateCurrent(Sender);
  if (Sender as TAction).Enabled then
    Run(Sender, False, True);
end;

procedure TImports.ExecuteClipboard(Sender: TObject);
begin
  UpdateClipboard(Sender);
  if (Sender as TAction).Enabled then
    Run(Sender, True, False);
end;

procedure TImports.ExecuteClipboardCurrent(Sender: TObject);
begin
  UpdateClipboardCurrent(Sender);
  if (Sender as TAction).Enabled then
    Run(Sender, True, True);
end;

{ parameters: file (not for the clipboard), format, more for the script }
procedure TImports.Run(Sender: TObject; Clipboard, Current: Boolean);
var
  Kinds: TFormatKinds;
  Kind: TFormatKind;
  Source, Format, Params, S: string;
  Extras: array of string;
  i: Integer;
begin
  Source := '';
  if Clipboard then
    Source := FROM_CLIPBOARD
  else
  begin
    FHost.NextArg(Source);
    if (Source = '') and not FHost.AskOpenName(STR_IMPORT_TITLE, '', Source) then
      Exit;
  end;
  Extras := nil;
  if FHost.NextArg(Format) then
  begin
    if not FindFormatKind(fwImport, Format, Kind) then
      raise Exception.CreateFmt(STR_IMPORT_FORMAT, [Format]);
    while FHost.NextArg(S) do
    begin
      SetLength(Extras, Length(Extras) + 1);
      Extras[High(Extras)] := S;
    end;
  end
  else
  begin
    Kinds := FormatKinds(fwImport);
    i := -1;
    if not Clipboard then
      i := IndexOfExt(Kinds, ExtractFileExt(Source));
    if not AskImport(Kinds, i) then
      Exit;
    Kind := Kinds[i];
  end;
  if Current then
    Params := TO_CURRENT
  else
    Params := TO_NEW;
  Params := '"' + Source + '" "' + Params + '"';
  for S in Extras do
    Params := Params + ',"' + S + '"';
  FHost.RunScript(Kind.Script, Params);
  with Sender as TAction do
  begin
    if not Clipboard then
      AddParameter(Source);
    AddParameter(Kind.Script);
    for S in Extras do
      AddParameter(S);
  end;
end;

initialization
  CmdAddMenu(CMD_IMPORT, 'file',
    'Imports a file of another format into a new editor window.',
    'read-file=1, change-editor');
  CmdAddMenu(CMD_CURRENT, 'file',
    'Imports a file of another format into the active editor window. Hex dump, Base64 and hex text replace all its data, only with "1" as the last parameter.',
    'read-file=1, change-editor');
  CmdAddMenu(CMD_CLIP, 'file', 'Imports the clipboard into a new editor window.',
    'read-clipboard, change-editor');
  CmdAddMenu(CMD_CLIP_CURRENT, 'file',
    'Imports the clipboard into the active editor window. Hex dump, Base64 and hex text replace all its data, only with "1" as the last parameter.',
    'read-clipboard, change-editor');
  RegisterModule(TImports);

end.
