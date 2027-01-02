(*
  Tiny Hexer - module: the recently used files in File/Reopen
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uRecentFiles;

{$mode delphi}

interface

uses
  Classes, fpjson, THHexEditor, uModules, uOptionalMenu;

const
  MAX_RECENT = 16;

type
  TRecentFiles = class(TOptionalMenu)
  private
    // the last one opened first; Objects: when (see NowStamp)
    FFiles: TStringList;
    FOpening: Boolean;
    procedure Cleanup(Sender: TObject);
    procedure Execute(Sender: TObject);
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
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
    function CanClear: Boolean;
    procedure Clear;
  end;

var
  RecentFiles: TRecentFiles = nil;

{ several instances: what was opened or removed here is put into the list of the
  file, the last ones opened first (see TListMerge) }
function MergeRecent(Base, Mine, Theirs: TJSONObject): TJSONObject;

implementation

uses
  Windows, SysUtils, DateUtils, uMacro, uUtils, uCmdSpec, uPersistence, uSettings;

const
  MENU_REOPEN = 'FileReopen';
  CMD_CLEANUP = 'FileReopenCleanup';
  SECTION = 'Recent files';

resourcestring
  STR_REOPEN = 'Reopen';
  STR_REOPEN_HINT = 'Reopen %s';
  STR_CLEANUP = 'Cleanup';
  STR_CLEANUP_HINT = 'Remove non-existing files from this menu';

// milliseconds, the same for all instances
function NowStamp: Int64;
begin
  Result := Round(LocalTimeToUniversal(Now) * MSecsPerDay);
end;

function StampOf(L: TStringList; Index: Integer): Int64;
begin
  Result := PtrInt(L.Objects[Index]);
end;

function MergeRecent(Base, Mine, Theirs: TJSONObject): TJSONObject;
var
  B, M, L: TStringList;
  i, k: Integer;

  function ListOf(O: TJSONObject): TStringList;
  var
    n: Integer;
    S: string;
  begin
    Result := TStringList.Create;
    for n := 0 to StrToIntDef(SectionText(O, 'Count'), 0) - 1 do
    begin
      S := SectionText(O, 'Item' + IntToStr(n));
      if (Trim(S) <> '') and (Result.IndexOf(S) < 0) then
        Result.AddObject(S, TObject(PtrInt(StrToInt64Def(SectionText(O, 'Time' + IntToStr(n)), 0))));
    end;
  end;

  // too old for the full list here, not removed
  function DroppedOut(Index: Integer): Boolean;
  begin
    Result := (M.Count >= MAX_RECENT) and (StampOf(B, Index) <= StampOf(M, M.Count - 1));
  end;

begin
  B := ListOf(Base);
  M := ListOf(Mine);
  L := ListOf(Theirs);
  try
    for i := 0 to B.Count - 1 do
      if (M.IndexOf(B[i]) < 0) and not DroppedOut(i) then
      begin
        k := L.IndexOf(B[i]);
        // opened again in another instance: it stays
        if (k >= 0) and (StampOf(L, k) <= StampOf(B, i)) then
          L.Delete(k);
      end;
    for i := M.Count - 1 downto 0 do
    begin
      k := B.IndexOf(M[i]);
      if (k >= 0) and (StampOf(M, i) <= StampOf(B, k)) then
        Continue;
      k := L.IndexOf(M[i]);
      if k >= 0 then
      begin
        if StampOf(L, k) >= StampOf(M, i) then
          Continue;
        L.Delete(k);
      end;
      k := 0;
      while (k < L.Count) and (StampOf(L, k) > StampOf(M, i)) do
        Inc(k);
      L.InsertObject(k, M[i], M.Objects[i]);
    end;
    Result := TJSONObject.Create;
    k := L.Count;
    if k > MAX_RECENT then
      k := MAX_RECENT;
    Result.Add('Count', IntToStr(k));
    for i := 0 to k - 1 do
    begin
      Result.Add('Item' + IntToStr(i), L[i]);
      Result.Add('Time' + IntToStr(i), IntToStr(StampOf(L, i)));
    end;
  finally
    B.Free;
    M.Free;
    L.Free;
  end;
end;

class function TRecentFiles.Name: string;
begin
  Result := 'recentfiles';
end;

class function TRecentFiles.OptionKey: string;
begin
  Result := 'USE_MRU';
end;

procedure TRecentFiles.Start;
begin
  FFiles := TStringList.Create;
  RecentFiles := Self;
end;

procedure TRecentFiles.Stop;
begin
  RecentFiles := nil;
  FreeAndNil(FFiles);
end;

procedure TRecentFiles.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Host.AddMenu(MENU_REOPEN, STR_REOPEN, 'FileOpen', mpBelow);
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_CLEANUP;
  Cmd.Caption := STR_CLEANUP;
  Cmd.Hint := STR_CLEANUP_HINT;
  Cmd.Beside := MENU_REOPEN;
  Cmd.Place := mpSubTop;
  Cmd.OnExecute := Cleanup;
  Host.AddCommand(Cmd);
  Host.AddLine(CMD_CLEANUP, mpBelow);
end;

procedure TRecentFiles.LoadList;
var
  i, Count: Integer;
  S: string;
begin
  FFiles.Clear;
  Count := LoadOptionInt(SECTION, 'Count', 0);
  if Count > MAX_RECENT then
    Count := MAX_RECENT;
  for i := 0 to Count - 1 do
  begin
    S := LoadConfigString(nil, 'Item' + IntToStr(i), '', SECTION);
    if Trim(S) <> '' then
      FFiles.AddObject(S, TObject(PtrInt(LoadOptionInt(SECTION, 'Time' + IntToStr(i), 0))));
  end;
end;

procedure TRecentFiles.SaveList;
var
  i: Integer;
begin
  DeleteConfigSection(nil, SECTION);
  SaveOptionInt(SECTION, 'Count', FFiles.Count);
  for i := 0 to FFiles.Count - 1 do
  begin
    SaveConfigString(nil, 'Item' + IntToStr(i), FFiles[i], SECTION);
    SaveOptionInt(SECTION, 'Time' + IntToStr(i), StampOf(FFiles, i));
  end;
end;

procedure TRecentFiles.Refresh;
var
  Items: array of TModuleItem;
  i: Integer;
begin
  Items := nil;
  if Shown then
    SetLength(Items, FFiles.Count);
  for i := 0 to High(Items) do
    with Items[i] do
    begin
      // no shortcut letter from a & in the name
      Caption := StringReplace(FFiles[i], '&', '&&', [rfReplaceAll]);
      Hint := Format(STR_REOPEN_HINT, [FFiles[i]]);
      Tag := i;
      OnExecute := Execute;
      NoMacro := True;
      IsContent := True;
    end;
  FHost.SetItems(Name, MENU_REOPEN, mpSubBottom, Items);
  FHost.ShowItem(CMD_CLEANUP, Shown);
  FHost.ShowItem(MENU_REOPEN, Shown);
end;

function TRecentFiles.CanClear: Boolean;
begin
  Result := FFiles.Count > 0;
end;

procedure TRecentFiles.Clear;
begin
  FFiles.Clear;
  SaveSettings;
  Refresh;
end;

procedure TRecentFiles.Cleanup(Sender: TObject);
var
  i, Count: Integer;
begin
  Count := FFiles.Count;
  for i := Count - 1 downto 0 do
    if not FileOrADSExists(FFiles[i]) then
      FFiles.Delete(i);
  if FFiles.Count < Count then
    Refresh;
end;

procedure TRecentFiles.Execute(Sender: TObject);
var
  FileName: string;
begin
  FileName := FFiles[(Sender as TAction).Tag];
  // with shift another file of the same folder
  if (GetAsyncKeyState(VK_SHIFT) < 0) and
    not FHost.AskOpenName('', '', FileName, ExtractFilePath(FileName)) then
    Exit;
  // the order stays when a file is chosen from the list
  FOpening := True;
  try
    FHost.OpenFile(FileName);
  finally
    FOpening := False;
  end;
end;

procedure TRecentFiles.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
var
  i: Integer;
begin
  if (AEvent <> meLoadSave) or not Shown or FOpening or (Editor = nil) or
    (Editor.FileName = '') then
    Exit;
  i := FFiles.IndexOf(Editor.FileName);
  if not FileOrADSExists(Editor.FileName) then // a name without a file
    Exit;
  if i = 0 then
  begin
    FFiles.Objects[0] := TObject(PtrInt(NowStamp));
    Exit;
  end;
  if i > 0 then
    FFiles.Delete(i);
  FFiles.InsertObject(0, Editor.FileName, TObject(PtrInt(NowStamp)));
  while FFiles.Count > MAX_RECENT do
    FFiles.Delete(MAX_RECENT);
  Refresh;
end;

initialization
  CmdAddMenu(CMD_CLEANUP, 'file',
    'Removes files that do not exist any more from the list of recent files.', 'ui');
  RegisterModule(TRecentFiles);
  MergeListWith(SECTION, MergeRecent);

end.
