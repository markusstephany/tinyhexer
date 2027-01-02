(*
  Tiny Hexer - the command catalog
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  every command once per name space, with category, description, effects and
  origin. the catalog describes; whether something may be done is decided by
  the gate (uPermit). an incomplete or ambiguous command is refused with
  ECmdCatalog, in every build.

  rules tell how an effect depends on the parameters of a call: which one is
  the target, and whether the effect happens at all. an effect without a rule
  counts for every call, also one that is only possible.
*)
unit uCmdCatalog;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, uCmdEffect;

type
  // names are unique within one of these
  TCmdSpace = (
    csScript,    // script commands
    csFunction,  // script functions, of the program
    csMenu       // menu commands, CMD.<name>
  );

  TCmdCategory = (ccNone, ccFile, ccEdit, ccView, ccCompare, ccDrive, ccProcess,
    ccTools, ccMacro, ccBookmark, ccWindow, ccHelp, ccScript, ccSystem);

  TCmdRuleKind = (
    crTarget,    // parameter Param is the target of the effect
    crSaves,     // and the editor saves it, with a backup if it makes one
    crIfGiven,   // and without this parameter the effect does not happen
    crInDialog   // only if the user confirms the dialog of the command
  );
  TCmdRule = record
    Effect: TCmdEffect;
    Kind: TCmdRuleKind;
    Param: Integer;          // from 1; 0 for crInDialog
  end;

  TCmdInfo = record
    Space: TCmdSpace;
    Name: string;            // without "CMD." and "ac"
    Category: TCmdCategory;
    Description: string;     // english, one sentence
    Always: TCmdEffects;     // at every call
    Possible: TCmdEffects;   // depends on the parameters
    Rules: array of TCmdRule; // at most one per effect
  end;

  // an effect of one call; Target is '' if it is not known
  TCmdCall = record
    Effect: TCmdEffect;
    Target: string;
    // ceFileWrite: the name an old file gets, '' without backup
    Backup: string;
    // ceRunProgram: the folder it runs in, '' for the current one
    Folder: string;
  end;
  TCmdCalls = array of TCmdCall;

  ECmdCatalog = class(Exception);

  TCmdCatalog = class
  private
    FKeys: TStringList;      // key -> index in FItems
    FItems: array of TCmdInfo;
    class function Key(ASpace: TCmdSpace; const AName: string): string;
  public
    // raises ECmdCatalog if something is missing or contradicts itself
    class procedure Check(const Info: TCmdInfo);
    constructor Create;
    destructor Destroy; override;
    { raises ECmdCatalog if something is missing or the name is taken; the
      catalog is unchanged then }
    procedure Add(const Info: TCmdInfo);
    // the name in any case
    function Find(ASpace: TCmdSpace; const AName: string; out Info: TCmdInfo): Boolean;
    function Count: Integer;
    function Item(Index: Integer): TCmdInfo; // in the order of Add
  end;

const
  CMD_SPACE_NAMES: array[TCmdSpace] of string =
    ('script command', 'script function', 'menu command');

var
  // the commands of the program
  CmdCatalog: TCmdCatalog = nil;
  { the backup the current editor makes of AFileName when it saves there and the
    file exists; '' for none. does not look at the disk }
  CmdBackupName: function(const AFileName: string): string = nil;

function CmdTarget(Effect: TCmdEffect; Param: Integer): TCmdRule;
// ceFileWrite: the current editor saves its data there
function CmdSaves(Param: Integer): TCmdRule;
function CmdIfGiven(Effect: TCmdEffect; Param: Integer): TCmdRule;
function CmdInDialog(Effect: TCmdEffect): TCmdRule;
{ the effects of a call with these parameters. a target of several lines
  (file names) gives one entry per line }
function CmdCalls(const Info: TCmdInfo; const Args: array of string): TCmdCalls;
// just one effect
function CmdCall(Effect: TCmdEffect; const Target: string;
  const Backup: string = ''; const Folder: string = ''): TCmdCalls;

implementation

function MakeRule(Effect: TCmdEffect; Kind: TCmdRuleKind; Param: Integer): TCmdRule;
begin
  Result.Effect := Effect;
  Result.Kind := Kind;
  Result.Param := Param;
end;

function CmdTarget(Effect: TCmdEffect; Param: Integer): TCmdRule;
begin
  Result := MakeRule(Effect, crTarget, Param);
end;

function CmdSaves(Param: Integer): TCmdRule;
begin
  Result := MakeRule(ceFileWrite, crSaves, Param);
end;

function CmdIfGiven(Effect: TCmdEffect; Param: Integer): TCmdRule;
begin
  Result := MakeRule(Effect, crIfGiven, Param);
end;

function CmdInDialog(Effect: TCmdEffect): TCmdRule;
begin
  Result := MakeRule(Effect, crInDialog, 0);
end;

function CmdCall(Effect: TCmdEffect; const Target, Backup, Folder: string): TCmdCalls;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Effect := Effect;
  Result[0].Target := Target;
  Result[0].Backup := Backup;
  Result[0].Folder := Folder;
end;

function CmdCalls(const Info: TCmdInfo; const Args: array of string): TCmdCalls;
var
  E: TCmdEffect;
  i, r: Integer;

  procedure AddCall(E: TCmdEffect; const ATarget: string);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Effect := E;
    Result[High(Result)].Target := ATarget;
    Result[High(Result)].Backup := '';
    if (r >= 0) and (Info.Rules[r].Kind = crSaves) and (ATarget <> '') and
      Assigned(CmdBackupName) then
      Result[High(Result)].Backup := CmdBackupName(ATarget);
  end;

  procedure AddLines(E: TCmdEffect; const ATarget: string);
  var
    L: TStringList;
    i, n: Integer;
  begin
    n := Length(Result);
    L := TStringList.Create;
    try
      L.Text := ATarget;
      for i := 0 to L.Count - 1 do
        if Trim(L[i]) <> '' then
          AddCall(E, Trim(L[i]));
    finally
      L.Free;
    end;
    if Length(Result) = n then
      AddCall(E, '');
  end;

begin
  Result := nil;
  for E in Info.Always + Info.Possible do
  begin
    r := -1;
    for i := 0 to High(Info.Rules) do
      if Info.Rules[i].Effect = E then
        r := i;
    if r < 0 then
      AddCall(E, '')
    else if Info.Rules[r].Kind = crInDialog then
      Continue
    else if Info.Rules[r].Param <= Length(Args) then
      AddLines(E, Args[Info.Rules[r].Param - 1])
    else if Info.Rules[r].Kind in [crTarget, crSaves] then
      AddCall(E, '');
  end;
end;

constructor TCmdCatalog.Create;
begin
  inherited Create;
  FKeys := TStringList.Create;
  // ordinal: the rules of a locale treat some different names as equal
  FKeys.UseLocale := False;
  FKeys.CaseSensitive := True;
  FKeys.Sorted := True;
end;

destructor TCmdCatalog.Destroy;
begin
  FKeys.Free;
  inherited Destroy;
end;

class function TCmdCatalog.Key(ASpace: TCmdSpace; const AName: string): string;
begin
  Result := IntToStr(Ord(ASpace)) + ':' + UpperCase(AName);
end;

class procedure TCmdCatalog.Check(const Info: TCmdInfo);
var
  i: Integer;
  R: TCmdRule;
  Seen: TCmdEffects;

  procedure Fail(const Reason: string);
  begin
    raise ECmdCatalog.CreateFmt('%s "%s": %s',
      [CMD_SPACE_NAMES[Info.Space], Info.Name, Reason]);
  end;

begin
  if Info.Name = '' then
    Fail('no name');
  for i := 1 to Length(Info.Name) do
    if Info.Name[i] <= ' ' then
      Fail('blank or control character in the name');
  if Info.Category = ccNone then
    Fail('no category');
  if Trim(Info.Description) = '' then
    Fail('no description');
  if Info.Always + Info.Possible = [] then
    Fail('no effects');
  if Info.Always * Info.Possible <> [] then
    Fail('an effect is both certain and possible');
  Seen := [];
  for R in Info.Rules do
  begin
    if R.Effect in Seen then
      Fail('two rules for an effect');
    Include(Seen, R.Effect);
    if not (R.Effect in Info.Always + Info.Possible) then
      Fail('a rule for an effect it does not have');
    // a certain effect cannot depend on a parameter or a dialog
    if not (R.Kind in [crTarget, crSaves]) and (R.Effect in Info.Always) then
      Fail('a condition for a certain effect');
    if (R.Param < 1) <> (R.Kind = crInDialog) then
      Fail('a rule with a wrong parameter number');
  end;
end;

procedure TCmdCatalog.Add(const Info: TCmdInfo);
var
  K: string;
  i: Integer;
begin
  Check(Info);
  K := Key(Info.Space, Info.Name);
  if FKeys.Find(K, i) then
    raise ECmdCatalog.CreateFmt('%s "%s": the name is already used',
      [CMD_SPACE_NAMES[Info.Space], Info.Name]);
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := Info;
  FKeys.AddObject(K, TObject(PtrInt(High(FItems))));
end;

function TCmdCatalog.Find(ASpace: TCmdSpace; const AName: string;
  out Info: TCmdInfo): Boolean;
var
  i: Integer;
begin
  Info := Default(TCmdInfo);
  Result := FKeys.Find(Key(ASpace, AName), i);
  if Result then
    Info := FItems[PtrInt(FKeys.Objects[i])];
end;

function TCmdCatalog.Count: Integer;
begin
  Result := Length(FItems);
end;

function TCmdCatalog.Item(Index: Integer): TCmdInfo;
begin
  if (Index < 0) or (Index > High(FItems)) then
    raise ECmdCatalog.CreateFmt('command %d out of range', [Index]);
  Result := FItems[Index];
end;

initialization
  CmdCatalog := TCmdCatalog.Create;

finalization
  FreeAndNil(CmdCatalog);

end.
