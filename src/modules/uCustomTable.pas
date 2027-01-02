(*
  Tiny Hexer - module: the user defined character table
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uCustomTable;

{$mode delphi}

interface

uses
  THCharTables, uModules;

type
  TCustomTable = class(TModule)
  private
    FHost: IModuleHost;
  public
    class function Name: string; override;
    procedure AddMenus(const Host: IModuleHost); override;
    procedure LoadSettings; override;
    procedure Start; override;
    procedure Stop; override;
    procedure SaveSettings; override;
    // the table of all editors
    procedure TakeTable(const Table: TTHCharTable);
    property Host: IModuleHost read FHost;
  end;

var
  CustomTable: TCustomTable = nil; // nil: not started

// *.tbl (uDataFile)
procedure SaveCharTable(const Table: TTHCharTable; const FileName: string);
function LoadCharTable(const FileName: string): TTHCharTable;

implementation

uses
  SysUtils, Classes, fpjson, uDataFile, uPersistence;

const
  SECTION = 'Character table';
  KEY = 'Characters';
  KIND = 'character table';
  // the character of each byte ("41": "A", a control character "07": "U+0007")
  KEY_CHARS = 'characters';

procedure SaveCharTable(const Table: TTHCharTable; const FileName: string);
var
  D: TDataFile;
  O: TJSONObject;
  b: Byte;
  S: string;
begin
  D := TDataFile.Create(KIND);
  try
    O := TJSONObject.Create;
    D.Root.Add(KEY_CHARS, O);
    for b := 0 to 255 do
    begin
      if (Table[b] < 32) or ((Table[b] >= 127) and (Table[b] < 160)) then
        S := 'U+' + IntToHex(Table[b], 4)
      else
        S := UTF8Encode(UnicodeString(WideChar(Table[b])));
      O.Add(IntToHex(b, 2), S);
    end;
    D.Save(FileName);
  finally
    D.Free;
  end;
end;

function LoadCharTable(const FileName: string): TTHCharTable;
var
  D: TDataFile;
  O: TJSONObject;
  S: string;
  W: UnicodeString;
  b: Byte;
  n: Integer;
begin
  D := TDataFile.Load(FileName, KIND);
  try
    O := D.Section(D.Root, KEY_CHARS);
    for b := 0 to 255 do
    begin
      S := D.Text(O, IntToHex(b, 2));
      if (Length(S) = 6) and (Copy(S, 1, 2) = 'U+') and TryStrToInt('$' + Copy(S, 3, 4), n) then
        W := WideChar(n)
      else
        W := UTF8Decode(S);
      if (Length(W) <> 1) or ((Ord(W[1]) >= $D800) and (Ord(W[1]) <= $DFFF)) then
        D.Bad(IntToHex(b, 2));
      Result[b] := Ord(W[1]);
    end;
  finally
    D.Free;
  end;
end;

class function TCustomTable.Name: string;
begin
  Result := 'customtable';
end;

procedure TCustomTable.AddMenus(const Host: IModuleHost);
begin
  FHost := Host;
end;

procedure TCustomTable.TakeTable(const Table: TTHCharTable);
var
  i: Integer;
begin
  THCustomChars := Table;
  for i := 0 to FHost.EditorCount - 1 do
    FHost.EditorAt(i).Invalidate;
end;

procedure TCustomTable.Start;
begin
  CustomTable := Self;
end;

procedure TCustomTable.Stop;
begin
  CustomTable := nil;
end;

procedure TCustomTable.LoadSettings;
var
  M: TMemoryStream;
begin
  M := TMemoryStream.Create;
  try
    LoadConfigData(nil, M, KEY, SECTION);
    if M.Size = SizeOf(THCustomChars) then
      Move(M.Memory^, THCustomChars, SizeOf(THCustomChars));
  finally
    M.Free;
  end;
end;

procedure TCustomTable.SaveSettings;
var
  M: TMemoryStream;
begin
  M := TMemoryStream.Create;
  try
    M.WriteBuffer(THCustomChars, SizeOf(THCustomChars));
    M.Position := 0;
    SaveConfigData(nil, M, KEY, SECTION);
  finally
    M.Free;
  end;
end;

initialization
  RegisterModule(TCustomTable);

end.
