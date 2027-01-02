(*
  Tiny Hexer - the formats of File/Export and File/Import
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the scripts in scripts\export and scripts\import
*)
unit uFormats;

{$mode delphi}

interface

uses
  SysUtils, uFormatSettings;

type
  TFormatUse = (fwExport, fwImport);

  TFormatKind = record
    Name: string;         // as in commands: the script file
    Title: string;
    Group: string;        // its heading in the list; '': none
    Filter, Ext: string;  // for the save dialog; import: all extensions (a,b)
    Script: string;       // with path
    CanSelection, CanClipboard: Boolean;
    Settings: TFormatSettingList;
    Values: TStringArray; // of the settings, the defaults first
  end;
  TFormatKinds = array of TFormatKind;

var
  ScriptTypes: array[TFormatUse] of Integer = (-1, -1); // of OPTION TARGET, ...

// by group (none: at the end) and title; scripts of another kind or with errors are left out
function FormatKinds(Use: TFormatUse): TFormatKinds;
// Name of a kind, or a script with its path
function FindFormatKind(Use: TFormatUse; const Name: string;
  out Kind: TFormatKind): Boolean;
// -1 if there is none
function IndexOfFormatKind(const Kinds: TFormatKinds; const Name: string): Integer;
// the first that knows the extension
function IndexOfExt(const Kinds: TFormatKinds; const Ext: string): Integer;

implementation

uses
  Classes, THFileGate, THScriptFiles, uScript;

resourcestring
  STR_EXPORT_FILTER_ALL = 'All files (*.*)|*.*';

const
  // in OPTION OPT3 of a script: what it cannot do
  NO_SELECTION = 'noselection';
  NO_CLIPBOARD = 'noclipboard';
  FOLDERS: array[TFormatUse] of string = (SCRIPTS_EXPORT, SCRIPTS_IMPORT);

// False: no script for this; Kind can be used nevertheless
function OfScript(Use: TFormatUse; const FileName: string; out Kind: TFormatKind): Boolean;
var
  O: TScriptOptions;
  Err: string;

begin
  O := ScriptGetOptions(FileName, Err);
  Kind := Default(TFormatKind);
  Kind.Name := ExtractFileName(FileName);
  Kind.Script := FileName;
  Kind.Title := O.Title;
  Kind.Group := O.Group;
  Kind.Filter := OptionText(O.Opt1);
  Kind.Ext := OptionText(O.Opt2);
  Kind.CanSelection := Pos(NO_SELECTION, LowerCase(O.Opt3)) = 0;
  Kind.CanClipboard := Pos(NO_CLIPBOARD, LowerCase(O.Opt3)) = 0;
  Kind.Settings := O.Settings;
  Kind.Values := DefaultSettingValues(O.Settings);
  Result := (Err = '') and (O.Target = ScriptTypes[Use]) and (Kind.Ext <> '') and
    ((Kind.Filter <> '') or (Use = fwImport));
  if not Result then
  begin
    Kind.Filter := STR_EXPORT_FILTER_ALL;
    Kind.Ext := '';
  end;
end;

function ComesAfter(const A, B: TFormatKind): Boolean;
var
  n: Integer;
begin
  if (A.Group = '') <> (B.Group = '') then
    Exit(A.Group = '');
  n := AnsiCompareText(A.Group, B.Group);
  if n = 0 then
    n := AnsiCompareText(A.Title, B.Title);
  Result := n > 0;
end;

procedure Insert(var Kinds: TFormatKinds; const Kind: TFormatKind);
var
  i: Integer;
begin
  SetLength(Kinds, Length(Kinds) + 1);
  i := High(Kinds);
  while (i > 0) and ComesAfter(Kinds[i - 1], Kind) do
  begin
    Kinds[i] := Kinds[i - 1];
    Dec(i);
  end;
  Kinds[i] := Kind;
end;

function FormatKinds(Use: TFormatUse): TFormatKinds;
var
  R: TSearchRec;
  Folder: string;
  Kind: TFormatKind;
begin
  Result := nil;
  Folder := ScriptsSubFolder(FOLDERS[Use]);
  if FindFirst(Folder + '*', faAnyFile - faDirectory, R) = 0 then
  try
    repeat
      if IsScriptFileName(R.Name) and OfScript(Use, Folder + R.Name, Kind) then
        Insert(Result, Kind);
    until FindNext(R) <> 0;
  finally
    FindClose(R);
  end;
end;

function IndexOfFormatKind(const Kinds: TFormatKinds; const Name: string): Integer;
begin
  for Result := 0 to High(Kinds) do
    if SameText(Kinds[Result].Name, Name) then
      Exit;
  Result := -1;
end;

function IndexOfExt(const Kinds: TFormatKinds; const Ext: string): Integer;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    for Result := 0 to High(Kinds) do
    begin
      L.CommaText := Kinds[Result].Ext;
      if L.IndexOf(Copy(Ext, 2, MaxInt)) >= 0 then
        Exit;
    end;
  finally
    L.Free;
  end;
  Result := -1;
end;

function FindFormatKind(Use: TFormatUse; const Name: string;
  out Kind: TFormatKind): Boolean;
var
  Kinds: TFormatKinds;
  i: Integer;
begin
  Kinds := FormatKinds(Use);
  i := IndexOfFormatKind(Kinds, Name);
  Result := i >= 0;
  if Result then
    Kind := Kinds[i]
  else if FileExists(Name) then
  begin
    OfScript(Use, Name, Kind); // whatever it is, it was named
    Result := True;
  end;
end;

end.
