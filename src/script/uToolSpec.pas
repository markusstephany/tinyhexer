(*
  Tiny Hexer - what a script says about itself as a tool of the ai
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  option tool, "<name>"
  option tooltext, "<what it does>"
  option toolparam, "<name>, <text|number|yesno>[, optional]: <what it is>"
*)
unit uToolSpec;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpjson;

type
  TToolParamKind = (tpText, tpNumber, tpYesNo);

  TToolParam = record
    Name, Text: string;
    Kind: TToolParamKind;
    Optional: Boolean;
  end;

  TToolSpec = record
    Name, Text: string; // Name '': no tool
    Params: array of TToolParam;
  end;

const
  // in the list of the ai: apart from the tools of the program
  USER_TOOL_PREFIX = 'user_';
  // every tool has it: the window that becomes the current one
  TOOL_ARG_EDITOR = 'editor';

// a letter, then letters, digits and _, at most 32; S becomes lower case
function TakeToolName(var S: string): Boolean;
// S without the quotes; False: not understood, or the name is there already
function AddToolParam(var Spec: TToolSpec; const S: string): Boolean;

// the entry for tools/list
function ToolToJson(const Spec: TToolSpec): TJSONObject;
// Args as the parameters of a script: all of them in their order, '' for what
// is not given, 1 and 0 for yes and no. raises if they do not fit
function ToolScriptParams(const Spec: TToolSpec; Args: TJSONObject): string;

implementation

uses
  StrUtils;

const
  KIND_NAMES: array[TToolParamKind] of string = ('text', 'number', 'yesno');
  JSON_NAMES: array[TToolParamKind] of string = ('string', 'integer', 'boolean');

function TakeToolName(var S: string): Boolean;
var
  i: Integer;
begin
  S := LowerCase(Trim(S));
  Result := (S <> '') and (Length(S) <= 32) and (S[1] in ['a'..'z']);
  for i := 2 to Length(S) do
    Result := Result and (S[i] in ['a'..'z', '0'..'9', '_']);
end;

function IndexOfParam(const Spec: TToolSpec; const Name: string): Integer;
begin
  for Result := 0 to High(Spec.Params) do
    if Spec.Params[Result].Name = Name then
      Exit;
  Result := -1;
end;

function AddToolParam(var Spec: TToolSpec; const S: string): Boolean;
var
  P: TToolParam;
  Parts: TStringArray;
  i, Colon: Integer;
begin
  Result := False;
  P := Default(TToolParam);
  Colon := Pos(':', S);
  if Colon = 0 then
    Exit;
  P.Text := Trim(Copy(S, Colon + 1, MaxInt));
  Parts := Copy(S, 1, Colon - 1).Split([',']);
  if (P.Text = '') or not (Length(Parts) in [2, 3]) then
    Exit;
  P.Name := Parts[0];
  if not TakeToolName(P.Name) or (P.Name = TOOL_ARG_EDITOR) or (IndexOfParam(Spec, P.Name) >= 0) then
    Exit;
  i := AnsiIndexText(Trim(Parts[1]), KIND_NAMES);
  if i < 0 then
    Exit;
  P.Kind := TToolParamKind(i);
  if Length(Parts) = 3 then
  begin
    P.Optional := SameText(Trim(Parts[2]), 'optional');
    if not P.Optional then
      Exit;
  end;
  SetLength(Spec.Params, Length(Spec.Params) + 1);
  Spec.Params[High(Spec.Params)] := P;
  Result := True;
end;

function PropertyOf(const Kind, Text: string): TJSONObject;
begin
  Result := TJSONObject.Create(['type', Kind, 'description', Text]);
end;

function ToolToJson(const Spec: TToolSpec): TJSONObject;
var
  Schema, Props: TJSONObject;
  Needed: TJSONArray;
  P: TToolParam;
begin
  Props := TJSONObject.Create;
  Needed := TJSONArray.Create;
  for P in Spec.Params do
  begin
    Props.Add(P.Name, PropertyOf(JSON_NAMES[P.Kind], P.Text));
    if not P.Optional then
      Needed.Add(P.Name);
  end;
  Props.Add(TOOL_ARG_EDITOR, PropertyOf('integer',
    'Editor id: this window becomes the active one, the script works with it (default: the active window)'));
  Schema := TJSONObject.Create(['type', 'object', 'properties', Props]);
  if Needed.Count > 0 then
    Schema.Add('required', Needed)
  else
    Needed.Free;
  Result := TJSONObject.Create(['name', USER_TOOL_PREFIX + Spec.Name,
    'description', Spec.Text + ' (a script of the user)', 'inputSchema', Schema]);
end;

function ArgText(const P: TToolParam; D: TJSONData): string;
begin
  case P.Kind of
    tpText:
      if D.JSONType = jtString then
        Exit(D.AsString);
    tpYesNo:
      if D.JSONType = jtBoolean then
        Exit(IntToStr(Ord(D.AsBoolean)));
  else
    if (D.JSONType = jtNumber) and (TJSONNumber(D).NumberType in [ntInteger, ntInt64]) then
      Exit(IntToStr(D.AsInt64));
  end;
  raise Exception.CreateFmt('%s has to be of the type %s', [P.Name, JSON_NAMES[P.Kind]]);
end;

function ToolScriptParams(const Spec: TToolSpec; Args: TJSONObject): string;
var
  L: TStringList;
  P: TToolParam;
  D: TJSONData;
  i: Integer;
begin
  if Args <> nil then
    for i := 0 to Args.Count - 1 do
      if (Args.Names[i] <> TOOL_ARG_EDITOR) and (IndexOfParam(Spec, Args.Names[i]) < 0) then
        raise Exception.Create('Unknown argument: ' + Args.Names[i]);
  L := TStringList.Create;
  try
    for P in Spec.Params do
    begin
      D := nil;
      if Args <> nil then
        D := Args.Find(P.Name);
      if (D <> nil) and (D.JSONType <> jtNull) then
        L.Add(ArgText(P, D))
      else if P.Optional then
        L.Add('')
      else
        raise Exception.Create(P.Name + ' missing');
    end;
    Result := L.CommaText;
  finally
    L.Free;
  end;
end;

end.
