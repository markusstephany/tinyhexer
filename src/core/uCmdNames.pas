(*
  Tiny Hexer - which command a name means
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the only place that resolves "CMD.<name>" and "CMD.<window>.<name>". the
  question to the user (uCmdPermit) and the execution (Plugin_Proc of the main
  window) both ask here, so what is judged is what runs. a name means one
  command or none, there is no "first match".

  nothing is listed here: the main window (uCmdMenu) and the windows
  (CmdAddWindow) register their commands in the command catalog, entries
  that modules make while the program runs are in CmdItemNames.
*)
unit uCmdNames;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, uCmdCatalog;

type
  TCmdRefKind = (
    crkUnknown,
    crkProgram,     // the action of the main window
    crkItem,        // Item is the action of an entry a module made (SetItems)
    crkWindow       // the action Name of the window Window
  );

  TCmdRef = record
    Kind: TCmdRefKind;
    Name: string;       // without "CMD." and the window
    Window: string;     // without "fm"
    Item: TObject;
    Info: TCmdInfo;     // empty for crkUnknown
  end;

  // the script names of the entries that modules make while the program runs
  TCmdItemNames = class
  private
    FItems: array of record
      Item: TObject;
      Info: TCmdInfo;
    end;
    FPrefixes: array of string;
    function IndexOf(const AName: string): Integer;
  public
    // neither an entry nor the program has it
    function IsFree(const AName: string): Boolean;
    // AInfo describes the command (CmdDescribe). raises ECmdCatalog if its name is not free
    procedure Add(AItem: TObject; const AInfo: TCmdInfo);
    procedure Remove(AItem: TObject);
    function Count: Integer;
    { names that begin so belong to files (scripts): there may be one or not. a
      module that makes such entries registers it }
    procedure AddPrefix(const Prefix: string);
    function HasPrefix(const AName: string): Boolean;
  end;

var
  CmdItemNames: TCmdItemNames = nil;

// Name without "CMD."
function CmdResolve(const Name: string): TCmdRef;

implementation

function TCmdItemNames.IndexOf(const AName: string): Integer;
begin
  Result := High(FItems);
  while (Result >= 0) and not SameText(FItems[Result].Info.Name, AName) do
    Dec(Result);
end;

function TCmdItemNames.IsFree(const AName: string): Boolean;
var
  Info: TCmdInfo;
begin
  Result := (IndexOf(AName) < 0) and not CmdCatalog.Find(csMenu, AName, Info);
end;

procedure TCmdItemNames.Add(AItem: TObject; const AInfo: TCmdInfo);
begin
  if not IsFree(AInfo.Name) then
    raise ECmdCatalog.CreateFmt('%s "%s": the name is already used',
      [CMD_SPACE_NAMES[csMenu], AInfo.Name]);
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)].Item := AItem;
  FItems[High(FItems)].Info := AInfo;
end;

procedure TCmdItemNames.Remove(AItem: TObject);
var
  i: Integer;
begin
  for i := High(FItems) downto 0 do
    if FItems[i].Item = AItem then
      Delete(FItems, i, 1);
end;

function TCmdItemNames.Count: Integer;
begin
  Result := Length(FItems);
end;

procedure TCmdItemNames.AddPrefix(const Prefix: string);
begin
  SetLength(FPrefixes, Length(FPrefixes) + 1);
  FPrefixes[High(FPrefixes)] := Prefix;
end;

function TCmdItemNames.HasPrefix(const AName: string): Boolean;
var
  P: string;
begin
  for P in FPrefixes do
    if (Length(AName) > Length(P)) and SameText(Copy(AName, 1, Length(P)), P) then
      Exit(True);
  Result := False;
end;

function CmdResolve(const Name: string): TCmdRef;
var
  i, p: Integer;
begin
  Result := Default(TCmdRef);
  if CmdCatalog.Find(csMenu, Name, Result.Info) then
  begin
    p := Pos('.', Result.Info.Name);
    Result.Window := Copy(Result.Info.Name, 1, p - 1);
    Result.Name := Copy(Result.Info.Name, p + 1, MaxInt);
    if p > 0 then
      Result.Kind := crkWindow
    else
      Result.Kind := crkProgram;
    Exit;
  end;
  Result.Name := Name;
  i := CmdItemNames.IndexOf(Name);
  if i < 0 then
    Exit;
  Result.Kind := crkItem;
  Result.Item := CmdItemNames.FItems[i].Item;
  Result.Info := CmdItemNames.FItems[i].Info;
end;

initialization
  CmdItemNames := TCmdItemNames.Create;

finalization
  FreeAndNil(CmdItemNames);

end.
