(*
  Tiny Hexer - unit tests: the table of what scripts and ai tools may do
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit tcPermitRules;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, uCmdEffect, uCmdCatalog, uPermit, uPermitRules,
  uMcpGuard;

type
  TTestPermitRules = class(TTestCase)
  private
    FOptions: TPermitOptions;
    FOldAsk: TPermitAsk;
    FDir: string;
    procedure Take(const AOwn, AAi: string);
    // ai tools may write files then
    procedure AddScript(const AName: string);
    // of own, foreign and ai: + allowed, ? asks, - denied
    function Who(AEffect: TCmdEffect; const ATarget: string = ''): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EveryEffectHasOneRow;
    procedure Levels;
    procedure TextAndBack;
    procedure UnknownTextIsStandard;
    procedure RowsCount;
    procedure ForeignGetsNothingRelaxed;
    procedure SharedSettingsRow;
    procedure UnknownCommands;
    procedure FoldersOfTinyHexer;
    procedure WithoutUser;
    procedure ReasonInTheMessage;
    procedure ServerNames;
    procedure AllowedServer;
    procedure AddedScript;
    procedure AddedScriptIsProtected;
    procedure AddedScriptFoldersAbove;
    procedure AddedScriptMissing;
    procedure AddedScriptOtherNames;
    procedure AddedScriptHardLink;
    procedure AddedScriptNeighbours;
    procedure AddedScriptRemoved;
    procedure RestOfScript;
    procedure RestIsNotForPowerful;
    procedure RestEndsWithScript;
    procedure AiNeverGetsTheRest;
    procedure AiDllsOncePerScript;
  end;

implementation

uses
  uProtected, uRun;

const
  SIGNS: array[TPermitAnswer] of Char = ('+', '?', '-');

var
  Asked: Integer;
  Offered: Boolean;
  Answer: TMcpAnswer;

function FakePerson(const ATitle, AText: string; OfferAll: Boolean): TMcpAnswer;
begin
  Inc(Asked);
  Offered := OfferAll;
  Result := Answer;
end;

procedure TTestPermitRules.Take(const AOwn, AAi: string);
begin
  FOptions.Rules[raOwn] := AOwn;
  FOptions.Rules[raAi] := AAi;
  SetPermitOptions(FOptions);
end;

function TTestPermitRules.Who(AEffect: TCmdEffect; const ATarget: string): string;
var
  K: TActorKind;
  C: TCmdCall;
begin
  Result := '';
  C := Default(TCmdCall);
  C.Effect := AEffect;
  C.Target := ATarget;
  for K in [akOwnScript, akForeignScript, akAi] do
  begin
    PushActor(K, [], 'x');
    Result := Result + SIGNS[PermitAnswer(C)];
    PopActor;
  end;
end;

procedure TTestPermitRules.SetUp;
begin
  FOptions := Default(TPermitOptions);
  SetPermitOptions(FOptions);
  FOldAsk := PermitAsk;
  PermitAsk := @McpPermitAsk;
  ScriptAskUser := @FakePerson;
  McpAskUser := @FakePerson;
  Asked := 0;
  Answer := maDeny;
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'thunit-rules\';
  ForceDirectories(FDir + 'app');
  ProtectFolder(FDir + 'app', prProgram);
end;

procedure TTestPermitRules.TearDown;
begin
  // the runs that a test has left open
  while ProgramBusy do
    RunEnd(ActorDepth - 1);
  PopActors(0);
  McpGuardEnd;
  SetPermitOptions(Default(TPermitOptions));
  PermitAsk := FOldAsk;
  ScriptAskUser := nil;
  McpAskUser := nil;
  UnprotectFolder(FDir + 'app');
  DeleteFile(FDir + 'a.ths');
  DeleteFile(FDir + 'link.txt');
  DeleteFile(FDir + 'own\sub\tool.ths');
  RemoveDir(FDir + 'own\sub');
  RemoveDir(FDir + 'own');
  RemoveDir(FDir + 'app');
  RemoveDir(FDir);
end;

procedure TTestPermitRules.EveryEffectHasOneRow;
var
  E: TCmdEffect;
  R: TPermitRow;
  n: Integer;
begin
  for E in TCmdEffect do
  begin
    n := Ord(E in FREE_EFFECTS);
    for R in TPermitRow do
      Inc(n, Ord(E in PermitRowEffects(R)));
    AssertEquals(CMD_EFFECT_NAMES[E], 1, n);
  end;
end;

procedure TTestPermitRules.Levels;
var
  A: TRuleActor;
  L: TPermitLevel;
  R: TPermitRow;
  Answers: TPermitAnswers;
begin
  for A in TRuleActor do
    for L := plReadOnly to plAll do
      if (A = raOwn) or (L <> plStandard) then
        AssertEquals(Ord(L), Ord(PermitLevelOf(A, PermitLevelAnswers(A, L))));
  AssertEquals('ai: standard is ask', Ord(plAsk), Ord(PermitLevelOf(raAi, PermitStandard(raAi))));
  Answers := PermitStandard(raOwn);
  Answers[pwPrograms] := paDeny;
  AssertEquals(Ord(plCustom), Ord(PermitLevelOf(raOwn, Answers)));
  Answers := PermitLevelAnswers(raAi, plReadOnly);
  AssertTrue('reading asks', Answers[pwReadFiles] = paAsk);
  for R in [pwEditor, pwWriteFiles, pwPrograms, pwDlls, pwFolders, pwSettings, pwClipboard] do
    AssertTrue(PermitRowTitle(R), Answers[R] = paDeny);
  Answers := PermitLevelAnswers(raOwn, plAsk);
  AssertTrue('reading is free', Answers[pwReadFiles] = paAllow);
  AssertTrue('writing asks', Answers[pwWriteFiles] = paAsk);
end;

procedure TTestPermitRules.TextAndBack;
var
  A: TRuleActor;
  L: TPermitLevel;
  Answers: TPermitAnswers;
begin
  Answers := PermitStandard(raAi);
  AssertEquals('', PermitRulesText(raAi, Answers));
  Answers[pwDlls] := paAsk;
  Answers[pwEditor] := paDeny;
  AssertEquals('editor=deny dlls=ask', PermitRulesText(raAi, Answers));
  for A in TRuleActor do
    for L := plReadOnly to plAll do
    begin
      Answers := PermitLevelAnswers(A, L);
      AssertEquals(PermitRulesText(A, Answers),
        PermitRulesText(A, PermitRulesOf(A, PermitRulesText(A, Answers))));
    end;
end;

procedure TTestPermitRules.UnknownTextIsStandard;
begin
  AssertEquals('programs=deny', PermitRulesText(raAi,
    PermitRulesOf(raAi, '  x=allow dlls=perhaps dlls programs=deny')));
end;

procedure TTestPermitRules.RowsCount;
begin
  AssertEquals('++?', Who(ceRunProgram, 'C:\x.exe'));
  Take('programs=deny', 'programs=allow');
  AssertEquals('--+', Who(ceRunProgram, 'C:\x.exe'));
  AssertEquals('others stay', '++?', Who(ceFileWrite, 'C:\x\y'));
  Take('', 'editor=deny');
  AssertEquals('++-', Who(ceEditorWrite));
end;

// a row of its own, for reading and writing
procedure TTestPermitRules.SharedSettingsRow;
var
  E: TCmdEffect;
begin
  for E in [ceSharedSettingsRead, ceSharedSettingsWrite] do
  begin
    Take('', '');
    AssertEquals('++?', Who(E, 'x'));
    Take('sharedsettings=ask', 'sharedsettings=allow');
    AssertEquals('??+', Who(E, 'x'));
    Take('sharedsettings=deny', 'sharedsettings=deny');
    AssertEquals('---', Who(E, 'x'));
    Take('writeregistry=deny', 'writeregistry=deny');
    AssertEquals('++?', Who(E, 'x'));
  end;
end;

procedure TTestPermitRules.ForeignGetsNothingRelaxed;
begin
  AssertEquals('??-', Who(ceLoadDll, 'a.dll'));
  Take('dlls=allow writefiles=ask', '');
  AssertEquals('+?-', Who(ceLoadDll, 'a.dll'));
  AssertEquals('??-', Copy(Who(ceFileWrite, 'C:\x\y'), 1, 2) + '-');
end;

// asked, unless everything is allowed
procedure TTestPermitRules.UnknownCommands;
begin
  PushActor(akOwnScript, [], 'x');
  AssertFalse('own scripts', PermitLimited);
  Take('settings=deny', '');
  AssertTrue(PermitLimited);
  PopActor;
  Take('', PermitRulesText(raAi, PermitLevelAnswers(raAi, plAll)));
  PushActor(akAi, [], 'x');
  AssertFalse('ai', PermitLimited);
  PermitStep('Command X', nil);
  AssertEquals(0, Asked);
end;

procedure TTestPermitRules.FoldersOfTinyHexer;
var
  F: string;
begin
  F := FDir + 'app\settings.json';
  AssertEquals('?--', Who(ceFileWrite, F));
  Take('folders=allow', 'folders=ask');
  AssertEquals('foreign never', '+-?', Who(ceFileWrite, F));
  // the row for all files counts as well
  Take('', 'folders=allow');
  AssertEquals('?-?', Who(ceFileDelete, F));
  Take('folders=deny', 'folders=allow writefiles=allow');
  AssertEquals('--+', Who(ceFileDelete, F));
end;

procedure TTestPermitRules.WithoutUser;
begin
  Take('writefiles=ask folders=ask', '');
  PushActor(akOwnScript, [rfNoUser], 'x');
  AssertFalse(Permit(ceFileWrite, 'C:\x\y'));
  AssertFalse(Permit(ceFileWrite, FDir + 'app\a'));
  AssertEquals(0, Asked);
end;

// the settings, nobody there, the user: an ai tool tells it on
procedure TTestPermitRules.ReasonInTheMessage;
const
  F = 'C:\x\y';

  function Message: string;
  begin
    Result := '';
    try
      PermitCheck(ceFileWrite, F);
    except
      on E: EPermitDenied do
        Result := E.Message;
    end;
  end;

begin
  Take('writefiles=ask', 'writefiles=deny');
  PushActor(akAi, [], 'x');
  AssertEquals('settings', 'Not allowed by the settings (Tools/Settings, Permissions): Write a file "' + F + '"', Message);
  PopActor;
  AssertEquals('nobody was asked', 0, Asked);
  PushActor(akOwnScript, [rfNoUser], 'x');
  AssertEquals('no user', 'Not allowed, because nobody can be asked: Write a file "' + F + '"', Message);
  PopActor;
  AssertEquals('still nobody', 0, Asked);
  Take('writefiles=deny', 'writefiles=ask');
  PushActor(akOwnScript, [rfNoUser], 'x');
  AssertEquals('both: the settings', 1, Pos('Not allowed by the settings', Message));
  PopActor;
  Answer := maDeny;
  PushActor(akAi, [], 'x');
  AssertEquals('user', 'The user did not allow it: Write a file "' + F + '"', Message);
  PopActor;
  AssertEquals('asked', 1, Asked);
end;

procedure TTestPermitRules.ServerNames;
begin
  AssertEquals('nas', ServerOfPath('\\nas\share\x'));
  AssertEquals('nas', ServerOfPath(' //nas/share'));
  AssertEquals('nas', ServerOfPath('\\nas'));
  AssertEquals('nas', ServerOfPath('\\?\UNC\nas\share'));
  AssertEquals('nas', ServerOfPath('\??\unc\nas\share'));
  AssertEquals('nas@SSL@443', ServerOfPath('\\nas@SSL@443\share'));
  AssertEquals('', ServerOfPath('\\.\PhysicalDrive0'));
  AssertEquals('', ServerOfPath('\\?\C:\x'));
  AssertEquals('', ServerOfPath('\??\C:\x'));
  AssertEquals('', ServerOfPath('C:\x'));
  AssertEquals('', ServerOfPath(''));
end;

procedure TTestPermitRules.AllowedServer;
const
  F = '\\nas\share\x';
begin
  AssertEquals('++-', Who(ceFileRead, F));
  FOptions.Servers := 'other' + LineEnding + ' NAS ';
  Take('', '');
  AssertEquals('as on this computer', '++?', Who(ceFileRead, F));
  AssertEquals('++?', Who(ceFileWrite, F));
  AssertEquals('look', '+++', Who(ceNetRead, F));
  AssertEquals('program', '++?', Who(ceRunProgram, '"\\nas\share\x.exe" /a'));
  AssertEquals('other name', '++-', Who(ceFileRead, '\\nas2\share\x'));
  AssertEquals('other port', '++-', Who(ceFileRead, '\\nas@8080\share\x'));
  AssertEquals('device', '++-', Who(ceFileRead, '\\.\PhysicalDrive0'));
  Take('', 'readfiles=deny');
  AssertEquals('++-', Who(ceFileRead, F));
end;

procedure TTestPermitRules.AddedScript;
begin
  with TFileStream.Create(FDir + 'a.ths', fmCreate) do
    Free;
  AssertFalse(IsAddedScript(FDir + 'a.ths'));
  FOptions.Scripts := UpperCase(FDir + 'a.ths');
  Take('', '');
  AssertTrue(IsAddedScript(FDir + 'a.ths'));
  AssertTrue('same file', IsAddedScript(FDir + 'app\..\a.ths'));
  AssertFalse('stream', IsAddedScript(FDir + 'a.ths:x'));
  AssertFalse(IsAddedScript(FDir + 'b.ths'));
end;

function CreateHardLinkW(NewName, OldName: PWideChar; Security: Pointer): LongBool; stdcall; external 'kernel32.dll';

procedure TTestPermitRules.AddScript(const AName: string);
begin
  ForceDirectories(FDir + 'own\sub');
  FileClose(FileCreate(FDir + 'own\sub\tool.ths'));
  FOptions.Scripts := AName;
  Take('', 'writefiles=allow');
end;

// like the scripts folder
procedure TTestPermitRules.AddedScriptIsProtected;
begin
  AddScript(FDir + 'own\sub\tool.ths');
  AssertEquals('write', '+--', Who(ceFileWrite, FDir + 'own\sub\tool.ths'));
  AssertEquals('delete', '+--', Who(ceFileDelete, FDir + 'own\sub\tool.ths'));
  AssertEquals('read', '++?', Who(ceFileRead, FDir + 'own\sub\tool.ths'));
end;

// renamed, another one with a script of its own could take its place
procedure TTestPermitRules.AddedScriptFoldersAbove;
begin
  AddScript(FDir + 'own\sub\tool.ths');
  AssertEquals('folder', '+--', Who(ceFileWrite, FDir + 'own\sub'));
  AssertEquals('above', '+--', Who(ceFileWrite, FDir + 'own'));
end;

procedure TTestPermitRules.AddedScriptMissing;
begin
  AddScript(FDir + 'own\sub\missing.ths');
  AssertEquals('file', '+--', Who(ceFileWrite, FDir + 'own\sub\missing.ths'));
  AssertEquals('folder', '+--', Who(ceFileWrite, FDir + 'own'));
end;

procedure TTestPermitRules.AddedScriptOtherNames;
begin
  AddScript(FDir + 'own\sub\tool.ths');
  AssertEquals('capitals', '+--', Who(ceFileWrite, UpperCase(FDir + 'own\sub\tool.ths')));
  AssertEquals('..', '+--', Who(ceFileWrite, FDir + 'own\sub\..\sub\tool.ths'));
  AssertEquals('stream', '+--', Who(ceFileWrite, FDir + 'own\sub\tool.ths:data'));
end;

procedure TTestPermitRules.AddedScriptHardLink;
begin
  AddScript(FDir + 'own\sub\tool.ths');
  AssertTrue('made', CreateHardLinkW(PWideChar(UnicodeString(FDir + 'link.txt')),
    PWideChar(UnicodeString(FDir + 'own\sub\tool.ths')), nil));
  AssertEquals('+--', Who(ceFileWrite, FDir + 'link.txt'));
end;

procedure TTestPermitRules.AddedScriptNeighbours;
begin
  AddScript(FDir + 'own\sub\tool.ths');
  AssertEquals('beside it', '+++', Who(ceFileWrite, FDir + 'own\sub\data.bin'));
  AssertEquals('longer name', '+++', Who(ceFileWrite, FDir + 'own\sub\tool.ths.bak'));
  AssertEquals('another folder', '+++', Who(ceFileWrite, FDir + 'other'));
end;

procedure TTestPermitRules.AddedScriptRemoved;
begin
  AddScript(FDir + 'own\sub\tool.ths');
  AddScript('');
  AssertEquals('file', '+++', Who(ceFileWrite, FDir + 'own\sub\tool.ths'));
  AssertEquals('folder', '+++', Who(ceFileWrite, FDir + 'own'));
end;

procedure TTestPermitRules.RestOfScript;
begin
  Take('writefiles=ask programs=ask', '');
  RunBegin(akOwnScript, 'x');
  Answer := maAllow;
  AssertTrue(Permit(ceFileWrite, 'C:\x\a'));
  AssertTrue('offered', Offered);
  AssertTrue(Permit(ceFileWrite, 'C:\x\b'));
  AssertEquals('each asks', 2, Asked);
  Answer := maAllowAll;
  AssertTrue(Permit(ceFileWrite, 'C:\x\c'));
  Answer := maDeny;
  AssertTrue(Permit(ceFileWrite, 'C:\x\d'));
  AssertTrue('also others', Permit(ceRunProgram, 'C:\x.exe'));
  AssertEquals(3, Asked);
  // a script that it runs
  RunBegin(akOwnScript, 'y');
  AssertFalse(Permit(ceFileWrite, 'C:\x\d'));
  AssertEquals(4, Asked);
end;

procedure TTestPermitRules.RestIsNotForPowerful;
begin
  Take('writefiles=ask', '');
  RunBegin(akOwnScript, 'x');
  Answer := maAllowAll;
  AssertTrue(Permit(ceFileWrite, 'C:\x\a'));
  AssertFalse('no such answer', Permit(ceLoadDll, 'a.dll'));
  AssertFalse('not offered', Offered);
  AssertFalse(Permit(ceFileWrite, FDir + 'app\a'));
  AssertFalse('not offered', Offered);
  AssertEquals(3, Asked);
  Take('writefiles=ask programs=deny', '');
  AssertFalse('denied stays', Permit(ceRunProgram, 'C:\x.exe'));
end;

procedure TTestPermitRules.RestEndsWithScript;
var
  Later: TActors;
  D: Integer;
begin
  Take('writefiles=ask', '');
  D := RunBegin(akOwnScript, 'x');
  Answer := maAllowAll;
  AssertTrue(Permit(ceFileWrite, 'C:\x\a'));
  Later := CurrentActors;
  RunEnd(D);
  Answer := maDeny;
  // a form that is still there
  D := RunAgainBegin(Later);
  AssertFalse(Permit(ceFileWrite, 'C:\x\a'));
  RunEnd(D);
  RunBegin(akOwnScript, 'x');
  AssertFalse(Permit(ceFileWrite, 'C:\x\a'));
end;

procedure TTestPermitRules.AiNeverGetsTheRest;
begin
  Take('', 'dlls=ask folders=ask');
  McpGuardBegin(True);
  RunBegin(akAi, 'run_script');
  Answer := maAllowAll;
  AssertFalse(Permit(ceFileWrite, 'C:\x\a'));
  AssertFalse(Permit(ceRunProgram, 'C:\x.exe'));
  Answer := maAllowFolder;
  AssertFalse(Permit(ceFileWrite, FDir + 'app\a'));
  AssertFalse(Offered);
  AssertFalse(Permit(ceLoadDll, 'a.dll'));
  AssertEquals(4, Asked);
end;

procedure TTestPermitRules.AiDllsOncePerScript;
begin
  Take('', 'dlls=ask');
  McpGuardBegin(True);
  RunBegin(akAi, 'run_script');
  Answer := maAllow;
  AssertTrue(Permit(ceLoadDll, 'a.dll'));
  AssertTrue(Permit(ceLoadDll, 'b.dll'));
  AssertEquals(1, Asked);
end;

initialization
  RegisterTest(TTestPermitRules);

end.
