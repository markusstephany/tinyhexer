(*
  Tiny Hexer - module: the tools the user has added to the Tools menu
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uToolsMenu;

{$mode delphi}

interface

uses
  uModules, uOptionalMenu;

type
  TTool = record
    Caption, FileName, Folder, Params: string;
    Icon: string;  // file,index
    Hash: Word;    // names its shortcut in the settings, see NumberTools
  end;
  TTools = array of TTool;

  TToolsMenu = class(TOptionalMenu)
  private
    FTools: TTools;
    procedure Execute(Sender: TObject);
    function Expand(const Params: string; out IsScript, Wait: Boolean): string;
  protected
    class function OptionKey: string; override;
    procedure LoadList; override;
    procedure SaveList; override;
    procedure Refresh; override;
  public
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure AddMenus(const Host: IModuleHost); override;
    // also while the menu is hidden
    function GetTools: TTools;
    procedure TakeTools(const Tools: TTools);
    property Host: IModuleHost read FHost;
  end;

const
  MAX_TOOLS = 32;

var
  ToolsMenu: TToolsMenu = nil;

{ gives every tool its number: the crc-16 of the file, the next free one if
  another tool has it }
procedure NumberTools(var Tools: TTools);

implementation

uses
  Windows, SysUtils, StrUtils, Math, uMacro, uUtils, uCmdSpec, uPersistence,
  uVclDialogs;

const
  SECTION = 'Tools';
  SECTION_ICONS = 'Tool icons';
  // in the names of the shortcuts
  FIRST_NUMBER = 65536 * 4;

resourcestring
  STR_INPUT = 'Enter a parameter';
  STR_ERR_MACRO = 'Unknown parameter macro "%s"';
  STR_ERR_SAVE = 'Cannot save current file';
  STR_ERR_FILE = 'No current filename';
  STR_ERR_RUN = 'Cannot run "%s"';

procedure NumberTools(var Tools: TTools);
var
  i, j: Integer;
  Used: Boolean;
begin
  for i := 0 to High(Tools) do
  begin
    Tools[i].Hash := TextCRC16(Tools[i].FileName);
    repeat
      Used := False;
      for j := 0 to i - 1 do
        Used := Used or (Tools[j].Hash = Tools[i].Hash);
      if Used then
        Tools[i].Hash := Word(Tools[i].Hash + 1);
    until not Used;
  end;
end;

class function TToolsMenu.Name: string;
begin
  Result := 'tools';
end;

class function TToolsMenu.OptionKey: string;
begin
  Result := 'USE_Tools';
end;

procedure TToolsMenu.Start;
begin
  ToolsMenu := Self;
end;

procedure TToolsMenu.Stop;
begin
  ToolsMenu := nil;
end;

procedure TToolsMenu.AddMenus(const Host: IModuleHost);
begin
  FHost := Host;
end;

procedure TToolsMenu.LoadList;
var
  i: Integer;
  N: string;
begin
  i := LoadOptionInt(SECTION, 'Count', 0);
  FTools := nil;
  SetLength(FTools, EnsureRange(i, 0, MAX_TOOLS));
  for i := 0 to High(FTools) do
    with FTools[i] do
    begin
      N := IntToStr(i);
      Caption := LoadConfigString(nil, 'C' + N, '', SECTION);
      FileName := LoadConfigString(nil, 'P' + N, '', SECTION);
      Folder := LoadConfigString(nil, 'D' + N, '', SECTION);
      Params := LoadConfigString(nil, 'A' + N, '', SECTION);
      Icon := LoadConfigString(nil, 'I' + N, '', SECTION_ICONS);
    end;
  NumberTools(FTools);
end;

procedure TToolsMenu.SaveList;
var
  i: Integer;
  N: string;
begin
  DeleteConfigSection(nil, SECTION);
  DeleteConfigSection(nil, SECTION_ICONS);
  SaveOptionInt(SECTION, 'Count', Length(FTools));
  for i := 0 to High(FTools) do
    with FTools[i] do
    begin
      N := IntToStr(i);
      SaveConfigString(nil, 'C' + N, Caption, SECTION);
      SaveConfigString(nil, 'P' + N, FileName, SECTION);
      SaveConfigString(nil, 'D' + N, Folder, SECTION);
      SaveConfigString(nil, 'A' + N, Params, SECTION);
      SaveConfigString(nil, 'I' + N, Icon, SECTION_ICONS);
      SaveOptionInt(SECTION_ICONS, 'H' + N, Hash);
    end;
end;

procedure TToolsMenu.Refresh;
var
  Items: array of TModuleItem;
  i: Integer;
begin
  Items := nil;
  if Shown and (FTools <> nil) then
  begin
    SetLength(Items, Length(FTools) + 1);
    Items[0].Caption := '-';
    for i := 0 to High(FTools) do
      with Items[i + 1] do
      begin
        Caption := FTools[i].Caption;
        Hint := Caption;
        // only one with an icon can be a tool button
        if FTools[i].Icon <> '' then
          Key := 'Tool_' + IntToStr(FIRST_NUMBER + FTools[i].Hash);
        Icon := FTools[i].Icon;
        Tag := i;
        OnExecute := Execute;
        // a script is recorded in a macro by its run, not by this command
        NoMacro := AnsiContainsText(FTools[i].Params, '$(SCRIPT)');
      end;
  end;
  FHost.SetItems(Name, 'ToolsExecuteScript', mpBelow, Items);
end;

function TToolsMenu.GetTools: TTools;
begin
  if not Shown then
    LoadList;
  Result := Copy(FTools);
end;

procedure TToolsMenu.TakeTools(const Tools: TTools);
begin
  FTools := Copy(Tools);
  NumberTools(FTools);
  SaveList;
  Refresh;
end;

function TToolsMenu.Expand(const Params: string; out IsScript, Wait: Boolean): string;

  function Value(const Macro: string): string;
  begin
    Result := '';
    case AnsiIndexText(Macro, ['INPUT', 'SAVE', 'SCRIPT', 'WAIT', 'FILE',
      'POSITION', 'SELSTART', 'SELCOUNT', 'SIZE']) of
      0:
        if not InputQuery(STR_INPUT, '', Result) then
          Abort;
      1:
        if not FHost.SaveCurrent then
          raise Exception.Create(STR_ERR_SAVE);
      2: IsScript := True;
      3: Wait := True;
      4..8:
      begin
        if FHost.CurrentEditor = nil then
          raise Exception.Create(STR_ERR_FILE);
        with FHost.CurrentEditor do
          case AnsiIndexText(Macro, ['FILE', 'POSITION', 'SELSTART', 'SELCOUNT']) of
            0: Result := CurrentEditorName(FHost);
            1: Result := IntToStr(GetCursorPos);
            2: Result := IntToStr(SelStart);
            3: Result := IntToStr(SelCount);
          else
            Result := IntToStr(DataSize);
          end;
      end;
    else
      raise Exception.CreateFmt(STR_ERR_MACRO, [Macro]);
    end;
  end;

var
  i, p: Integer;
begin
  Result := '';
  IsScript := False;
  Wait := False;
  i := 1;
  while i <= Length(Params) do
    if Copy(Params, i, 2) = '$(' then
    begin
      p := PosEx(')', Params, i);
      if p = 0 then
        p := Length(Params) + 1;
      Result := Result + Value(Copy(Params, i + 2, p - i - 2));
      i := p + 1;
    end
    else
    begin
      Result := Result + Params[i];
      Inc(i);
    end;
end;

procedure TToolsMenu.Execute(Sender: TObject);
var
  Tool: TTool;
  Params: string;
  IsScript, Wait: Boolean;
begin
  Tool := FTools[(Sender as TAction).Tag];
  Params := Expand(Tool.Params, IsScript, Wait);
  if IsScript then
    FHost.RunScript(Tool.FileName, Params)
  else if (AppExec(Tool.FileName, Params, Tool.Folder, SW_SHOW, Wait) = APPEXEC_ERR) and
    not Wait then // else it may be the exit code
    raise Exception.CreateFmt(STR_ERR_RUN, [Tool.FileName]);
end;

initialization
  RegisterModule(TToolsMenu);

end.
