(*
  Tiny Hexer - what scripts and ai tools may do: the table of the user
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  each row is a group of effects with an answer for own scripts and one for ai
  tools. scripts from outside follow the own ones, but nothing that the user
  has relaxed counts for them. uPermit asks here, the settings page
  "Permissions" changes it.
*)
unit uPermitRules;

{$mode objfpc}{$H+}

interface

uses
  uCmdEffect;

type
  TRuleActor = (raOwn, raAi);

  // in the order of the table. pwFolders: the settings, the program and the scripts (uProtected)
  TPermitRow = (pwEditor, pwDiscard, pwReadFiles, pwWriteFiles, pwNetwork, pwFolders,
    pwReadMemory, pwWriteMemory, pwReadRegistry, pwWriteRegistry, pwSharedSettings,
    pwClipboard, pwPrograms, pwDlls, pwSettings);
  TPermitAnswers = array[TPermitRow] of TPermitAnswer;

  { ready-made columns. plStandard: that of own scripts at first; ai tools have
    plAsk for it. plCustom: none of them }
  TPermitLevel = (plReadOnly, plAsk, plStandard, plAll, plCustom);

  // as in the settings
  TPermitOptions = record
    Rules: array[TRuleActor] of string; // see PermitRulesText
    Folders: string;  // that ai tools read without a question, one per line
    Servers: string;  // that ai tools may reach, one per line
    Scripts: string;  // from outside, counted as own ones, one per line
  end;

const
  // whoever may do these may do everything in the end
  POWERFUL_ROWS = [pwFolders, pwPrograms, pwDlls];
  // in no row: always allowed
  FREE_EFFECTS = [ceCompute, ceEditorRead, ceUiControl];

function PermitRowTitle(Row: TPermitRow): string;
function PermitRowEffects(Row: TPermitRow): TCmdEffects;
function PermitLevelAnswers(Actor: TRuleActor; Level: TPermitLevel): TPermitAnswers;
function PermitLevelOf(Actor: TRuleActor; const Answers: TPermitAnswers): TPermitLevel;
function PermitStandard(Actor: TRuleActor): TPermitAnswers;

// what differs from the standard: 'dlls=ask programs=deny'
function PermitRulesText(Actor: TRuleActor; const Answers: TPermitAnswers): string;
// what it does not know keeps the standard
function PermitRulesOf(Actor: TRuleActor; const Text: string): TPermitAnswers;

procedure SetPermitOptions(const Value: TPermitOptions);

// Actor: scripts and ai tools only
function RowAnswer(Actor: TActorKind; Row: TPermitRow): TPermitAnswer;
function EffectAnswer(Actor: TActorKind; Effect: TCmdEffect): TPermitAnswer;

// the server of \\server\share, //server, \\?\UNC\server; '' for all else, also devices
function ServerOfPath(const Path: string): string;
// the path is on a server that ai tools may reach
function OnAllowedServer(const Path: string): Boolean;
// the user counts this script as an own one
function IsAddedScript(const FileName: string): Boolean;

implementation

uses
  Classes, SysUtils, THFileGate, uSafeFolders, uProtected;

resourcestring
  STR_ROW_EDITOR = 'Change data in editors';
  STR_ROW_DISCARD = 'Discard unsaved changes';
  STR_ROW_READ_FILES = 'Read files';
  STR_ROW_WRITE_FILES = 'Write and delete files';
  STR_ROW_NETWORK = 'Use network paths and devices';
  STR_ROW_FOLDERS = 'Change the files of Tiny Hexer itself';
  STR_ROW_READ_MEMORY = 'Read drives and process memory';
  STR_ROW_WRITE_MEMORY = 'Write to drives and process memory';
  STR_ROW_READ_REGISTRY = 'Read the registry';
  STR_ROW_WRITE_REGISTRY = 'Write to the registry and stored script values';
  STR_ROW_SHARED_SETTINGS = 'Shared script settings';
  STR_ROW_CLIPBOARD = 'Use the clipboard and print';
  STR_ROW_PROGRAMS = 'Start programs';
  STR_ROW_DLLS = 'Call functions of DLLs';
  STR_ROW_SETTINGS = 'Change settings';

type
  TRowInfo = record
    Id: string;    // in the settings
    Title: PResStringRec;
    Effects: TCmdEffects;
    Reads: Boolean; // changes nothing
    Standard: array[TRuleActor] of TPermitAnswer;
  end;

const
  ROWS: array[TPermitRow] of TRowInfo = (
    (Id: 'editor'; Title: @STR_ROW_EDITOR; Effects: [ceEditorWrite];
      Reads: False; Standard: (paAllow, paAllow)),
    (Id: 'discard'; Title: @STR_ROW_DISCARD; Effects: [ceEditorDiscard];
      Reads: False; Standard: (paAllow, paAsk)),
    (Id: 'readfiles'; Title: @STR_ROW_READ_FILES; Effects: [ceFileRead];
      Reads: True; Standard: (paAllow, paAsk)),
    (Id: 'writefiles'; Title: @STR_ROW_WRITE_FILES; Effects: [ceFileWrite, ceFileDelete];
      Reads: False; Standard: (paAllow, paAsk)),
    // already a look at \\server\share sends the windows logon to the server
    (Id: 'network'; Title: @STR_ROW_NETWORK; Effects: [ceNetRead];
      Reads: True; Standard: (paAllow, paDeny)),
    // own scripts may always change the scripts folder
    (Id: 'folders'; Title: @STR_ROW_FOLDERS; Effects: [];
      Reads: False; Standard: (paAsk, paDeny)),
    (Id: 'readmemory'; Title: @STR_ROW_READ_MEMORY; Effects: [ceDriveRead, ceProcessRead];
      Reads: True; Standard: (paAllow, paAsk)),
    (Id: 'writememory'; Title: @STR_ROW_WRITE_MEMORY; Effects: [ceDriveWrite, ceProcessWrite];
      Reads: False; Standard: (paAllow, paAsk)),
    (Id: 'readregistry'; Title: @STR_ROW_READ_REGISTRY; Effects: [ceRegRead];
      Reads: True; Standard: (paAllow, paAsk)),
    (Id: 'writeregistry'; Title: @STR_ROW_WRITE_REGISTRY;
      Effects: [ceRegWrite, ceScriptSettingsWrite];
      Reads: False; Standard: (paAllow, paAsk)),
    (Id: 'sharedsettings'; Title: @STR_ROW_SHARED_SETTINGS;
      Effects: [ceSharedSettingsRead, ceSharedSettingsWrite];
      Reads: False; Standard: (paAllow, paAsk)),
    (Id: 'clipboard'; Title: @STR_ROW_CLIPBOARD; Effects: [ceClipRead, ceClipWrite, cePrint];
      Reads: False; Standard: (paAllow, paAsk)),
    (Id: 'programs'; Title: @STR_ROW_PROGRAMS; Effects: [ceRunProgram];
      Reads: False; Standard: (paAllow, paAsk)),
    // a function of a dll may do anything, past all gates
    (Id: 'dlls'; Title: @STR_ROW_DLLS; Effects: [ceLoadDll];
      Reads: False; Standard: (paAsk, paDeny)),
    (Id: 'settings'; Title: @STR_ROW_SETTINGS; Effects: [ceSettings];
      Reads: False; Standard: (paAllow, paAsk)));

  ANSWER_IDS: array[TPermitAnswer] of string = ('allow', 'ask', 'deny');

var
  Rules: array[TRuleActor] of TPermitAnswers;
  Servers, Scripts: TStringList;

function PermitRowTitle(Row: TPermitRow): string;
begin
  Result := LoadResString(ROWS[Row].Title);
end;

function PermitRowEffects(Row: TPermitRow): TCmdEffects;
begin
  Result := ROWS[Row].Effects;
end;

function PermitStandard(Actor: TRuleActor): TPermitAnswers;
var
  R: TPermitRow;
begin
  for R in TPermitRow do
    Result[R] := ROWS[R].Standard[Actor];
end;

function PermitLevelAnswers(Actor: TRuleActor; Level: TPermitLevel): TPermitAnswers;
var
  R: TPermitRow;
begin
  Result := PermitStandard(Actor);
  for R in TPermitRow do
    case Level of
      plReadOnly:
        if not ROWS[R].Reads then
          Result[R] := paDeny;
      plAsk:
        if (Actor = raOwn) and not ROWS[R].Reads then
          Result[R] := paAsk;
      plAll:
        Result[R] := paAllow;
    end;
end;

function SameAnswers(const A, B: TPermitAnswers): Boolean;
var
  R: TPermitRow;
begin
  for R in TPermitRow do
    if A[R] <> B[R] then
      Exit(False);
  Result := True;
end;

function PermitLevelOf(Actor: TRuleActor; const Answers: TPermitAnswers): TPermitLevel;
var
  L: TPermitLevel;
begin
  for L := plReadOnly to plAll do
    if SameAnswers(Answers, PermitLevelAnswers(Actor, L)) then
      Exit(L);
  Result := plCustom;
end;

function PermitRulesText(Actor: TRuleActor; const Answers: TPermitAnswers): string;
var
  R: TPermitRow;
begin
  Result := '';
  for R in TPermitRow do
    if Answers[R] <> ROWS[R].Standard[Actor] then
      Result := Result + ' ' + ROWS[R].Id + '=' + ANSWER_IDS[Answers[R]];
  Result := Trim(Result);
end;

function PermitRulesOf(Actor: TRuleActor; const Text: string): TPermitAnswers;
var
  Part: string;
  R: TPermitRow;
  A: TPermitAnswer;
begin
  Result := PermitStandard(Actor);
  for Part in Text.Split([' ']) do
    for R in TPermitRow do
      for A in TPermitAnswer do
        if SameText(Part, ROWS[R].Id + '=' + ANSWER_IDS[A]) then
          Result[R] := A;
end;

procedure SetLines(List: TStringList; const Text: string);
var
  i: Integer;
begin
  List.Text := Text;
  for i := List.Count - 1 downto 0 do
  begin
    List[i] := Trim(List[i]);
    if List[i] = '' then
      List.Delete(i);
  end;
end;

procedure SetPermitOptions(const Value: TPermitOptions);
var
  A: TRuleActor;
begin
  for A in TRuleActor do
    Rules[A] := PermitRulesOf(A, Value.Rules[A]);
  SetSafeFolders(Value.Folders);
  SetLines(Servers, Value.Servers);
  SetLines(Scripts, Value.Scripts);
  ProtectFiles(Scripts.ToStringArray);
end;

function RowAnswer(Actor: TActorKind; Row: TPermitRow): TPermitAnswer;
begin
  case Actor of
    akAi:
      Result := Rules[raAi][Row];
    akOwnScript:
      Result := Rules[raOwn][Row];
    akForeignScript:
      begin
        Result := Rules[raOwn][Row];
        if ROWS[Row].Standard[raOwn] > Result then
          Result := ROWS[Row].Standard[raOwn];
      end;
  else
    Result := paDeny;
  end;
end;

function EffectAnswer(Actor: TActorKind; Effect: TCmdEffect): TPermitAnswer;
var
  R: TPermitRow;
begin
  if Effect in FREE_EFFECTS then
    Exit(paAllow);
  for R in TPermitRow do
    if Effect in ROWS[R].Effects then
      Exit(RowAnswer(Actor, R));
  Result := paDeny;
end;

function ServerOfPath(const Path: string): string;
var
  P: string;
  i: Integer;
begin
  Result := '';
  P := StringReplace(Trim(Path), '/', '\', [rfReplaceAll]);
  if SameText(Copy(P, 1, 8), '\\?\UNC\') or SameText(Copy(P, 1, 8), '\??\UNC\') then
    Delete(P, 1, 8)
  else if Copy(P, 1, 2) = '\\' then
    Delete(P, 1, 2)
  else
    Exit;
  i := Pos('\', P);
  if i > 0 then
    P := Copy(P, 1, i - 1);
  // \\.\ and \\?\ are devices
  if (P <> '.') and (P <> '?') then
    Result := P;
end;

function OnAllowedServer(const Path: string): Boolean;
var
  Server, S: string;
begin
  Server := ServerOfPath(Path);
  Result := False;
  if Server <> '' then
    for S in Servers do
      if SameText(S, Server) then
        Exit(True);
end;

function IsAddedScript(const FileName: string): Boolean;
var
  Name, S: string;
begin
  Result := False;
  // a stream of a file is not the file
  if (Scripts.Count = 0) or (LastDelimiter(':', FileName) > 2) then
    Exit;
  Name := RealFileName(FileName, True);
  if Name <> '' then
    for S in Scripts do
      if SameText(RealFileName(S, True), Name) then
        Exit(True);
end;

initialization
  Servers := TStringList.Create;
  Scripts := TStringList.Create;
  Rules[raOwn] := PermitStandard(raOwn);
  Rules[raAi] := PermitStandard(raAi);

finalization
  Scripts.Free;
  Servers.Free;

end.
