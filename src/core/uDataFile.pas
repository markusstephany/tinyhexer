(*
  Tiny Hexer - the own files of the program
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

(* position lists, highlighted values, character tables, file groups and lists of
  infos: json in utf-8. each file names its kind and a version first:

    {
      "TinyHexer": "position list",
      "version": 1,
      ...
    }

  a file of another kind, a damaged one and one of a newer version are refused
  with a message for the user. *)
unit uDataFile;

{$mode delphi}

interface

uses
  Classes, SysUtils, fpjson, uLog;

type
  EDataFile = class(EKnown);

  TDataFile = class
  private
    FRoot: TJSONObject;
    FName: string;
    function Member(AObject: TJSONObject; const AKey: string; AType: TJSONtype;
      AOptional: Boolean): TJSONData;
  public
    constructor Create(const AKind: string);
    constructor Load(const AFileName, AKind: string);
    destructor Destroy; override;
    procedure Save(const AFileName: string);
    // raises: AWhat in the file is missing or wrong
    procedure Bad(const AWhat: string);
    // these raise if there is something else or nothing; with a default nothing is ok
    function Text(AObject: TJSONObject; const AKey: string): string; overload;
    function Text(AObject: TJSONObject; const AKey, ADefault: string): string; overload;
    function Flag(AObject: TJSONObject; const AKey: string; ADefault: Boolean): Boolean;
    function List(AObject: TJSONObject; const AKey: string): TJSONArray;
    function Section(AObject: TJSONObject; const AKey: string): TJSONObject;
    // parts of the list AKey
    function ObjectAt(AList: TJSONArray; AIndex: Integer; const AKey: string): TJSONObject;
    function NumberAt(AList: TJSONArray; AIndex: Integer; const AKey: string): Int64;
    function TextAt(AList: TJSONArray; AIndex: Integer; const AKey: string): string;
    property Root: TJSONObject read FRoot;
  end;

const
  DATA_FILE_VERSION = 1;

implementation

uses
  jsonparser, jsonscanner, THFileGate;

resourcestring
  STR_DF_OTHER = '"%s" is not a %s of Tiny Hexer.';
  STR_DF_NEWER = '"%s" was saved by a newer version of Tiny Hexer.';
  STR_DF_BAD = '"%s" is damaged: "%s" is missing or wrong.';

const
  KEY_KIND = 'TinyHexer';
  KEY_VERSION = 'version';

{ the parser calls itself for each level: a file with very many of them would end
  the program }
function TooDeep(const S: RawByteString): Boolean;
const
  MAX_DEPTH = 32;
var
  i, Depth: Integer;
  InText: Boolean;
begin
  Depth := 0;
  InText := False;
  i := 1;
  while i <= Length(S) do
  begin
    case S[i] of
      '"': InText := not InText;
      '\': if InText then Inc(i);
      '{', '[': if not InText then Inc(Depth);
      '}', ']': if not InText then Dec(Depth);
    end;
    if Depth > MAX_DEPTH then
      Exit(True);
    Inc(i);
  end;
  Result := False;
end;

{ a member and an object of a list each on a line, lists of plain values on one:
  easy to read and to compare }
procedure Put(AData: TJSONData; const AIndent: string; AStream: TStream);

  procedure Add(const S: string);
  begin
    if S <> '' then
      AStream.WriteBuffer(S[1], Length(S));
  end;

  function Plain(AList: TJSONData): Boolean;
  var
    i: Integer;
  begin
    for i := 0 to AList.Count - 1 do
      if AList.Items[i].JSONType in [jtArray, jtObject] then
        Exit(False);
    Result := True;
  end;

var
  i: Integer;
  Lines: Boolean;
begin
  if not (AData.JSONType in [jtArray, jtObject]) then
  begin
    Add(AData.AsJSON);
    Exit;
  end;
  Lines := (AData.Count > 0) and ((AData.JSONType = jtObject) or not Plain(AData));
  if AData.JSONType = jtObject then
    Add('{')
  else
    Add('[');
  for i := 0 to AData.Count - 1 do
  begin
    if i > 0 then
      Add(',');
    if Lines then
      Add(#13#10 + AIndent + '  ')
    else if i > 0 then
      Add(' ');
    if AData.JSONType = jtObject then
      Add('"' + StringToJSONString(TJSONObject(AData).Names[i], False) + '": ');
    Put(AData.Items[i], AIndent + '  ', AStream);
  end;
  if Lines then
    Add(#13#10 + AIndent);
  if AData.JSONType = jtObject then
    Add('}')
  else
    Add(']');
end;

constructor TDataFile.Create(const AKind: string);
begin
  FRoot := TJSONObject.Create;
  FRoot.Add(KEY_KIND, AKind);
  FRoot.Add(KEY_VERSION, DATA_FILE_VERSION);
end;

constructor TDataFile.Load(const AFileName, AKind: string);
const
  // more than any of these files; a wrong one is not read into memory first
  MAX_SIZE = 256 * 1024 * 1024;
  UTF8_BOM = #$EF#$BB#$BF;
var
  F: TGateFileStream;
  S: RawByteString;
  P: TJSONParser;
  D: TJSONData;

  procedure Other;
  begin
    raise EDataFile.CreateFmt(STR_DF_OTHER, [AFileName, AKind]);
  end;

begin
  FName := AFileName;
  F := TGateFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    if F.Size > MAX_SIZE then
      Other;
    SetLength(S, F.Size);
    if S <> '' then
      F.ReadBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
  if Copy(S, 1, 3) = UTF8_BOM then
    Delete(S, 1, 3);
  if (Copy(TrimLeft(Copy(S, 1, 100)), 1, 1) <> '{') or TooDeep(S) then
    Other;
  D := nil;
  P := TJSONParser.Create(S, [joUTF8, joStrict]);
  try
    try
      D := P.Parse;
    except
      // what the parser says is about json, not about the file
      on Exception do
        Other;
    end;
  finally
    P.Free;
  end;
  if not (D is TJSONObject) then
  begin
    D.Free;
    Other;
  end;
  FRoot := TJSONObject(D);
  if Text(FRoot, KEY_KIND, '') <> AKind then
    Other;
  D := Member(FRoot, KEY_VERSION, jtNumber, False);
  if D.AsInt64 > DATA_FILE_VERSION then
    raise EDataFile.CreateFmt(STR_DF_NEWER, [AFileName]);
end;

destructor TDataFile.Destroy;
begin
  FRoot.Free;
  inherited;
end;

procedure TDataFile.Save(const AFileName: string);
var
  S: TGateSave;
  M: TMemoryStream;
begin
  M := TMemoryStream.Create;
  try
    Put(FRoot, '', M);
    M.WriteBuffer(PChar(#13#10)^, 2);
    S := TGateSave.Create(AFileName);
    try
      S.Stream.WriteBuffer(M.Memory^, M.Size);
      S.Commit('');
    finally
      S.Free;
    end;
  finally
    M.Free;
  end;
end;

procedure TDataFile.Bad(const AWhat: string);
begin
  raise EDataFile.CreateFmt(STR_DF_BAD, [FName, AWhat]);
end;

function TDataFile.Member(AObject: TJSONObject; const AKey: string; AType: TJSONtype;
  AOptional: Boolean): TJSONData;
begin
  Result := AObject.Find(AKey);
  if (Result = nil) and AOptional then
    Exit;
  if (Result = nil) or (Result.JSONType <> AType) then
    Bad(AKey);
end;

function TDataFile.Text(AObject: TJSONObject; const AKey: string): string;
begin
  Result := Member(AObject, AKey, jtString, False).AsString;
end;

function TDataFile.Text(AObject: TJSONObject; const AKey, ADefault: string): string;
var
  D: TJSONData;
begin
  D := Member(AObject, AKey, jtString, True);
  if D = nil then
    Result := ADefault
  else
    Result := D.AsString;
end;

function TDataFile.Flag(AObject: TJSONObject; const AKey: string; ADefault: Boolean): Boolean;
var
  D: TJSONData;
begin
  D := Member(AObject, AKey, jtBoolean, True);
  if D = nil then
    Result := ADefault
  else
    Result := D.AsBoolean;
end;

function TDataFile.List(AObject: TJSONObject; const AKey: string): TJSONArray;
begin
  Result := TJSONArray(Member(AObject, AKey, jtArray, False));
end;

function TDataFile.Section(AObject: TJSONObject; const AKey: string): TJSONObject;
begin
  Result := TJSONObject(Member(AObject, AKey, jtObject, False));
end;

function TDataFile.ObjectAt(AList: TJSONArray; AIndex: Integer; const AKey: string): TJSONObject;
begin
  if (AIndex >= AList.Count) or (AList.Types[AIndex] <> jtObject) then
    Bad(AKey);
  Result := AList.Objects[AIndex];
end;

function TDataFile.NumberAt(AList: TJSONArray; AIndex: Integer; const AKey: string): Int64;
begin
  if (AIndex >= AList.Count) or not (AList.Items[AIndex] is TJSONNumber) or
    (AList.Items[AIndex] is TJSONFloatNumber) then
    Bad(AKey);
  Result := AList.Items[AIndex].AsInt64;
end;

function TDataFile.TextAt(AList: TJSONArray; AIndex: Integer; const AKey: string): string;
begin
  if (AIndex >= AList.Count) or (AList.Types[AIndex] <> jtString) then
    Bad(AKey);
  Result := AList.Strings[AIndex];
end;

end.
