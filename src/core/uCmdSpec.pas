(*
  Tiny Hexer - commands described in text
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  how modules and windows describe their commands: category, description and
  effects as text. what the program does not know is refused, not ignored.

  the effects are separated by commas:
    write-file        at every call
    write-file=1      at every call, parameter 1 is the target
    write-file?       possible, counts for every call
    write-file?=2     possible, counts for every call, parameter 2 is the target
    write-file?1      only if parameter 1 is given, which is the target
    settings?dialog   only if the user confirms the dialog of the command
*)
unit uCmdSpec;

{$mode objfpc}{$H+}

interface

uses
  uCmdEffect, uCmdCatalog;

const
  CMD_EFFECT_IDS: array[TCmdEffect] of string = (
    'compute', 'read-editor', 'change-editor', 'discard-editor',
    'read-file', 'write-file', 'delete-file', 'read-network',
    'read-drive', 'write-drive', 'read-process', 'write-process',
    'read-registry', 'write-registry', 'write-script-settings',
    'read-shared-settings', 'write-shared-settings',
    'read-clipboard', 'write-clipboard', 'run-program', 'load-dll', 'settings', 'print', 'ui');
  CMD_CATEGORY_IDS: array[TCmdCategory] of string = (
    '', 'file', 'edit', 'view', 'compare', 'drive', 'process', 'tools', 'macro',
    'bookmark', 'window', 'help', 'script', 'system');

// raises ECmdCatalog for anything missing or unknown
function CmdDescribe(Space: TCmdSpace; const Name, Category, Description,
  Effects: string): TCmdInfo;
{ registers a command of a window (without "fm") of the program: a script calls
  it as CMD.<Window>.<Name>. done by the unit of the window }
procedure CmdAddWindow(const Window, Name, Category, Description, Effects: string);
{ registers a menu command of a module: CMD.<Name>. done by the unit of the
  module }
procedure CmdAddMenu(const Name, Category, Description, Effects: string);

implementation

uses
  SysUtils;

function CmdDescribe(Space: TCmdSpace; const Name, Category, Description,
  Effects: string): TCmdInfo;
var
  Info: TCmdInfo;

  procedure Fail(const Reason: string);
  begin
    raise ECmdCatalog.CreateFmt('%s "%s": %s', [CMD_SPACE_NAMES[Space], Name, Reason]);
  end;

  procedure AddRule(const Rule: TCmdRule);
  begin
    SetLength(Info.Rules, Length(Info.Rules) + 1);
    Info.Rules[High(Info.Rules)] := Rule;
  end;

  function ParamNumber(const S: string): Integer;
  begin
    if not TryStrToInt(S, Result) or (Result < 1) then
      Fail('wrong parameter number "' + S + '"');
  end;

  procedure AddEffect(const Spec: string);
  var
    p: Integer;
    Id, Rest: string;
    E: TCmdEffect;
  begin
    p := 1;
    while (p <= Length(Spec)) and (Spec[p] in ['a'..'z', '-']) do
      Inc(p);
    Id := Copy(Spec, 1, p - 1);
    Rest := Copy(Spec, p, MaxInt);
    E := Low(TCmdEffect);
    while CMD_EFFECT_IDS[E] <> Id do
    begin
      if E = High(TCmdEffect) then
        Fail('unknown effect "' + Spec + '"');
      Inc(E);
    end;
    if E in Info.Always + Info.Possible then
      Fail('the effect "' + Id + '" twice');
    if Copy(Rest, 1, 1) = '?' then
    begin
      Delete(Rest, 1, 1);
      Include(Info.Possible, E);
      if Rest = 'dialog' then
        AddRule(CmdInDialog(E))
      else if Copy(Rest, 1, 1) = '=' then
        AddRule(CmdTarget(E, ParamNumber(Copy(Rest, 2, MaxInt))))
      else if Rest <> '' then
        AddRule(CmdIfGiven(E, ParamNumber(Rest)));
    end
    else
    begin
      Include(Info.Always, E);
      if Copy(Rest, 1, 1) = '=' then
        AddRule(CmdTarget(E, ParamNumber(Copy(Rest, 2, MaxInt))))
      else if Rest <> '' then
        Fail('unknown effect "' + Spec + '"');
    end;
  end;

var
  C: TCmdCategory;
  S: string;
begin
  Info := Default(TCmdInfo);
  Info.Space := Space;
  Info.Name := Name;
  Info.Description := Description;
  for C := Succ(ccNone) to High(TCmdCategory) do
    if CMD_CATEGORY_IDS[C] = Category then
      Info.Category := C;
  if (Info.Category = ccNone) and (Category <> '') then
    Fail('unknown category "' + Category + '"');
  if Trim(Effects) <> '' then
    for S in Effects.Split([',']) do
      AddEffect(Trim(S));
  TCmdCatalog.Check(Info);
  Result := Info;
end;

procedure CmdAddWindow(const Window, Name, Category, Description, Effects: string);
begin
  CmdCatalog.Add(CmdDescribe(csMenu, Window + '.' + Name, Category, Description,
    Effects));
end;

procedure CmdAddMenu(const Name, Category, Description, Effects: string);
begin
  CmdCatalog.Add(CmdDescribe(csMenu, Name, Category, Description, Effects));
end;

end.
