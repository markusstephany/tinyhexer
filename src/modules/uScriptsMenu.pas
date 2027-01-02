(*
  Tiny Hexer - module: the scripts of the scripts folder in Tools/Scripts
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uScriptsMenu;

{$mode delphi}

interface

uses
  Classes, uModules, uOptionalMenu, uScript;

type
  TScriptsMenu = class(TOptionalMenu)
  private
    FScripts: array of record
      FileName, Title, Icon: string;
      Menus: TScriptMenus;  // [] : in Tools/Scripts
      ShortCut: TShortCut;
      Number: Word; // the crc-16 of the name, the next free one if it is taken
    end;
    function Entry(Index: Integer): TModuleItem;
    procedure Rescan(Sender: TObject);
    procedure Execute(Sender: TObject);
  protected
    class function OptionKey: string; override;
    procedure LoadList; override;
    procedure Refresh; override;
  public
    class function Name: string; override;
    procedure Start; override;
    procedure Stop; override;
    procedure AddMenus(const Host: IModuleHost); override;
  end;

var
  ScriptsMenu: TScriptsMenu = nil;

implementation

uses
  SysUtils, uMacro, uUtils, uCmdSpec, uCmdCatalog, uCmdEffect, uPermit,
  uCmdNames, THScriptFiles;

const
  MENU_SCRIPTS = 'ToolsScripts';
  CMD_RESCAN = 'ToolsScriptsRescan';
  LIST_TOOLS = 'scripts-tools';
  LIST_CONTEXT = 'scripts-context';
  // in the names of the shortcuts
  FIRST_NUMBER = 65536 * 3;

resourcestring
  STR_SCRIPTS = 'Scripts';
  STR_RESCAN = 'Rescan scripts directory';

class function TScriptsMenu.Name: string;
begin
  Result := 'scripts';
end;

class function TScriptsMenu.OptionKey: string;
begin
  Result := 'USE_Scripts';
end;

procedure TScriptsMenu.Start;
begin
  ScriptsMenu := Self;
end;

procedure TScriptsMenu.Stop;
begin
  ScriptsMenu := nil;
end;

procedure TScriptsMenu.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Host.AddMenu(MENU_SCRIPTS, STR_SCRIPTS, 'Compare', mpBelow);
  Host.AddLine(MENU_SCRIPTS, mpAbove);
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_RESCAN;
  Cmd.Caption := STR_RESCAN;
  Cmd.Beside := MENU_SCRIPTS;
  Cmd.Place := mpSubTop;
  Cmd.OnExecute := Rescan;
  Host.AddCommand(Cmd);
  Host.AddLine(CMD_RESCAN, mpBelow);
end;

// the icon a script asks for with its fifth option: "file,index", '' without
function IconOf(const FileName, Option: string): string;
var
  Index: Integer;
  F: string;
begin
  Result := '';
  SplitIconName(Option, F, Index);
  if F = '' then
    Exit;
  if F <> 'internal' then
  begin
    if ExtractFilePath(F) = '' then
      F := ExtractFilePath(FileName) + F;
    if not FileOrADSExists(F) then
      Exit;
  end;
  Result := F + ',' + IntToStr(Index);
end;

procedure TScriptsMenu.LoadList;
var
  Rec: TSearchRec;
  Sorted: TStringList;
  Used: array[Word] of Boolean;
  Options: TScriptOptions;
  Number: Word;
  Error, FileName: string;
  i, p: Integer;
begin
  FScripts := nil;
  Sorted := TStringList.Create;
  try
    FillChar(Used, SizeOf(Used), 0);
    if FindFirst(ScriptsFolder + '*.*', faAnyFile - faDirectory, Rec) = 0 then
    try
      repeat
        if not IsScriptFileName(Rec.Name) then
          Continue;
        Number := TextCRC16(Rec.Name);
        while Used[Number] do
          Number := Word(Number + 1);
        Used[Number] := True;
        FileName := ScriptsFolder + Rec.Name;
        Sorted.AddObject(ScriptGetOptions(FileName, Error).Title + #1 + FileName,
          TObject(PtrUInt(Number)));
      until FindNext(Rec) <> 0;
    finally
      FindClose(Rec);
    end;
    Sorted.Sort;
    SetLength(FScripts, Sorted.Count);
    for i := 0 to Sorted.Count - 1 do
    begin
      p := Pos(#1, Sorted[i]);
      FScripts[i].Title := Copy(Sorted[i], 1, p - 1);
      FScripts[i].FileName := Copy(Sorted[i], p + 1, MaxInt);
      FScripts[i].Number := Word(PtrUInt(Sorted.Objects[i]));
      Options := ScriptGetOptions(FScripts[i].FileName, Error);
      FScripts[i].Icon := IconOf(FScripts[i].FileName, OptionText(Options.Opt5));
      // only a script of the user may choose its place
      if ScriptOrigin(FScripts[i].FileName, ScriptsFolder) = soOwn then
      begin
        FScripts[i].Menus := Options.Menus;
        FScripts[i].ShortCut := Options.ShortCut;
      end;
    end;
  finally
    Sorted.Free;
  end;
end;

// CMD.ToolsScripts_<file name>
function CommandOf(const FileName: string): string;
begin
  Result := MENU_SCRIPTS + '_' + StringReplace(
    Trim(ChangeFileExt(ExtractFileName(FileName), '')), ' ', '_', [rfReplaceAll]);
end;

function TScriptsMenu.Entry(Index: Integer): TModuleItem;
begin
  Result := Default(TModuleItem);
  with FScripts[Index] do
  begin
    Result.Caption := Title;
    Result.Hint := Title + '|' + FileName;
    Result.Icon := Icon;
    if Icon = '' then
      Result.Image := 'ToolsScripts';
    // the others get neither a shortcut nor a tool button
    if (Icon <> '') or (Menus <> []) or (ShortCut <> 0) then
      Result.Key := 'Script_' + IntToStr(FIRST_NUMBER + Number);
    Result.ShortCut := ShortCut;
    Result.Info := CmdDescribe(csMenu, CommandOf(FileName), 'script',
      'Runs a script of the scripts folder.', 'read-file, run-program');
  end;
  Result.Tag := Index;
  Result.OnExecute := Execute;
  Result.NoMacro := True;
end;

procedure TScriptsMenu.Refresh;
var
  Below, Tools, Context: array of TModuleItem;
  It: TModuleItem;
  i: Integer;
begin
  Below := nil;
  Tools := nil;
  Context := nil;
  if Shown then
    for i := 0 to High(FScripts) do
    begin
      It := Entry(i);
      // the command, its shortcut and tool button belong to one of the entries
      if smTools in FScripts[i].Menus then
      begin
        // a line between Tools/Scripts and the scripts of their own
        if Tools = nil then
        begin
          SetLength(Tools, 1);
          Tools[0] := Default(TModuleItem);
          Tools[0].Caption := '-';
        end;
        Insert(It, Tools, Length(Tools));
      end
      else
        Insert(It, Below, Length(Below));
      if smContext in FScripts[i].Menus then
      begin
        It.Key := '';
        It.ShortCut := 0;
        It.Info := Default(TCmdInfo);
        if Context = nil then
        begin
          SetLength(Context, 1);
          Context[0] := Default(TModuleItem);
          Context[0].Caption := '-';
        end;
        Insert(It, Context, Length(Context));
      end;
    end;
  FHost.SetItems(Name, MENU_SCRIPTS, mpSubBottom, Below);
  FHost.SetItems(LIST_TOOLS, MENU_SCRIPTS, mpBelow, Tools);
  FHost.SetItems(LIST_CONTEXT, MENU_CONTEXT, mpSubBottom, Context);
  FHost.ShowItem(CMD_RESCAN, Shown);
  FHost.ShowItem(MENU_SCRIPTS, Shown);
end;

procedure TScriptsMenu.Rescan(Sender: TObject);
begin
  LoadList;
  Refresh;
end;

procedure TScriptsMenu.Execute(Sender: TObject);
var
  FileName: string;
begin
  FileName := FScripts[(Sender as TAction).Tag].FileName;
  // an ai tool never starts one without a question: it may do anything
  PermitCheck(ceRunProgram, FileName);
  FHost.RunScript(FileName, '');
end;

initialization
  CmdAddMenu(CMD_RESCAN, 'tools', 'Builds the menu of the scripts again.', 'ui');
  CmdItemNames.AddPrefix(MENU_SCRIPTS + '_');
  RegisterModule(TScriptsMenu);

end.
