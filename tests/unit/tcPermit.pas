(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the permission gate (uPermit): the rule for every actor and effect, the
  stack of actors, the question and the log }
unit tcPermit;

{$mode delphi}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, uCmdEffect, uCmdCatalog, uPermit, uPermitGates,
  THFileGate, THClipGate, Forms, Controls, Dialogs, LCLType, uVclDialogs, uUtils, uRun, uLog;

type
  TTestPermit = class(TTestCase)
  private
    FMem: TLogMemoryAppender;
    procedure UserCopies;
    procedure UserFails;
    function LastLog: string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure Strictness;
    procedure UnknownIsZero;
    procedure RuleTable;
    procedure ScriptAsksOnlyForDll;
    procedure AiNeverLoadsDll;
    procedure DllOncePerRun;
    procedure DllDeniedAsksAgain;
    procedure RegReadOncePerRunAndKey;
    procedure RegReadIsNoOtherGrant;
    procedure ScriptSettingsOncePerRun;
    procedure ScriptSettingsNoAskWithoutAi;
    procedure SharedSettingsOncePerRunAndName;
    procedure NoUserDeniesQuestions;
    procedure NetworkNeverForAi;
    procedure NetworkWithoutQuestion;
    procedure EmptyStackIsUser;
    procedure NobodyWithoutInputWarns;
    procedure OneQuestionPerCall;
    procedure GrantIsForThisTarget;
    procedure GrantWithoutTarget;
    procedure GrantKeepsFolder;
    procedure GrantEndsWithCall;
    procedure ProgramFolderInTheQuestion;
    procedure ProgramFolderOnTheNetwork;
    procedure GrantIsForTheProgramFolder;
    procedure GrantIsForTheRealProgramFolder;
    procedure EventGetsNoGrant;
    procedure DenialIsRemembered;
    procedure DeniedIsNotAskedAgain;
    procedure GatesAreConnected;
    procedure StackNests;
    procedure StackAfterException;
    procedure PopOfEmptyStack;
    procedure NoUserIsInherited;
    procedure CallerCounts;
    procedure OtherThreadIsUnknown;
    procedure Question;
    procedure NobodyToAskDenies;
    procedure NoQuestionInsideAQuestion;
    procedure FailedQuestionIsClosed;
    procedure UserInAQuestion;
    procedure UserInAQuestionFails;
    procedure CopyOfTheQuestion;
    procedure LogLine;
    procedure LogLevels;
    procedure LogTargetWithoutSecrets;
  end;

implementation

const
  PATH = 'C:\x\y.bin';

var
  Calls: Integer;
  Answer, Nested, NestedAnswer, RaiseInAsk, WasAsking: Boolean;
  LastActor: TActor;
  LastEffect: TCmdEffect;
  LastTarget, LastText: string;

function FakeAsk(const Actor: TActor; const Text: string;
  const ACalls: TCmdCalls; out Said: string): Boolean;
begin
  Inc(Calls);
  LastActor := Actor;
  LastText := Text;
  if ACalls <> nil then
  begin
    LastEffect := ACalls[0].Effect;
    LastTarget := ACalls[0].Target;
  end;
  WasAsking := PermitAsking;
  if RaiseInAsk then
    raise Exception.Create('no dialog');
  if Nested then
    NestedAnswer := Permit(ceFileWrite, 'nested');
  Result := Answer;
end;

type
  TPermitThread = class(TThread)
  public
    Kind: TActorKind;
    ReadOk, WriteOk, PushRaised: Boolean;
    procedure Execute; override;
  end;

procedure TPermitThread.Execute;
begin
  Kind := CurrentActor.Kind;
  ReadOk := Permit(ceEditorRead, '');
  WriteOk := Permit(ceFileWrite, PATH);
  try
    PushActor(akUser);
  except
    on EPermit do
      PushRaised := True;
  end;
end;

procedure TTestPermit.SetUp;
begin
  LogStopAsync;
  LogClearAppenders;
  LogResetLevels;
  LogSetLevel('Permit', llDebug);
  FMem := TLogMemoryAppender.Create(100);
  LogAddAppender(FMem);
  PermitAsk := FakeAsk;
  Calls := 0;
  Answer := False;
  Nested := False;
  NestedAnswer := False;
  RaiseInAsk := False;
  WasAsking := False;
end;

procedure TTestPermit.TearDown;
begin
  PermitAsk := nil;
  // a failed test must not leave its actors to the next one
  PopActors(0);
  UserInputActive := nil;
  LogClearAppenders;
  LogResetLevels;
end;

function TTestPermit.LastLog: string;
begin
  LogFlush;
  if FMem.Count = 0 then
    Result := ''
  else
    Result := FMem.Entry(FMem.Count - 1).Text;
end;

procedure TTestPermit.Strictness;
begin
  AssertTrue(StricterAnswer(paAllow, paAsk) = paAsk);
  AssertTrue(StricterAnswer(paDeny, paAsk) = paDeny);
  AssertTrue(StricterAnswer(paAllow, paAllow) = paAllow);
end;

procedure TTestPermit.UnknownIsZero;
begin
  AssertEquals(0, Ord(akUnknown));
end;

// every actor and effect, written down a second time: + allow, ? ask, - deny
procedure TTestPermit.RuleTable;
const
  //                       unknown user own foreign ai module
  EXPECTED: array[TCmdEffect] of string = (
    '++++++',   // ceCompute
    '++++++',   // ceEditorRead
    '++++++',   // ceEditorWrite
    '-+++?+',   // ceEditorDiscard
    '-+++?+',   // ceFileRead
    '-+++?+',   // ceFileWrite
    '-+++?+',   // ceFileDelete
    '-+++-+',   // ceNetRead
    '-+++?+',   // ceDriveRead
    '-+++?+',   // ceDriveWrite
    '-+++?+',   // ceProcessRead
    '-+++?+',   // ceProcessWrite
    '-+++?+',   // ceRegRead
    '-+++?+',   // ceRegWrite
    '-+++?+',   // ceScriptSettingsWrite
    '-+++?+',   // ceSharedSettingsRead
    '-+++?+',   // ceSharedSettingsWrite
    '-+++?+',   // ceClipRead
    '-+++?+',   // ceClipWrite
    '-+++?+',   // ceRunProgram
    '-+??-+',   // ceLoadDll
    '-+++?+',   // ceSettings
    '-+++?+',   // cePrint
    '-+++++');  // ceUiControl
  SIGNS: array[TPermitAnswer] of Char = ('+', '?', '-');
var
  K: TActorKind;
  E: TCmdEffect;
  S: string;
begin
  for E := Low(TCmdEffect) to High(TCmdEffect) do
  begin
    S := '';
    for K := Low(TActorKind) to High(TActorKind) do
      S := S + SIGNS[PermitRule(K, [], E, PATH)];
    AssertEquals(CMD_EFFECT_NAMES[E], EXPECTED[E], S);
  end;
end;

// unknown commands and all others run in a script as before
procedure TTestPermit.ScriptAsksOnlyForDll;
var
  K: TActorKind;
begin
  Answer := True;
  for K in [akOwnScript, akForeignScript] do
  begin
    Calls := 0;
    PushActor(K, [], 'x');
    AssertFalse('not limited', PermitLimited);
    PermitStep('Command X', nil);
    PermitCheck(ceFileWrite, PATH);
    AssertEquals('others', 0, Calls);
    PermitCheck(ceLoadDll, 'kernel32.dll, function MulDiv');
    AssertEquals('dll', 1, Calls);
    PopActor;
  end;
end;

procedure TTestPermit.AiNeverLoadsDll;
begin
  Answer := True;
  PushActor(akAi);
  PushActor(akOwnScript, [], 'x');
  try
    PermitCheck(ceLoadDll, 'kernel32.dll, function MulDiv');
    Fail('allowed');
  except
    on EPermitDenied do ;
  end;
  AssertEquals('not asked', 0, Calls);
end;

procedure TTestPermit.DllOncePerRun;
var
  Later: TActors;
  D: Integer;
begin
  Answer := True;
  D := RunBegin(akOwnScript, 'outer');
  AssertTrue(Permit(ceLoadDll, 'a.dll, function A'));
  AssertTrue(Permit(ceLoadDll, 'b.dll, function B'));
  AssertEquals('all dlls', 1, Calls);
  // a script that it runs
  RunBegin(akOwnScript, 'inner');
  AssertTrue(Permit(ceLoadDll, 'a.dll, function A'));
  AssertEquals('inner', 2, Calls);
  AssertEquals('inner', LastActor.Name);
  AssertTrue(Permit(ceLoadDll, 'a.dll, function A'));
  AssertEquals('inner once', 2, Calls);
  RunEnd(D + 1);
  AssertTrue(Permit(ceLoadDll, 'c.dll, function C'));
  AssertEquals('outer still', 2, Calls);
  Later := CurrentActors;
  RunEnd(D);
  // a form that is still there
  D := RunAgainBegin(Later);
  AssertTrue(Permit(ceLoadDll, 'a.dll, function A'));
  RunEnd(D);
  AssertEquals('later', 3, Calls);
  D := RunBegin(akOwnScript, 'outer');
  AssertTrue(Permit(ceLoadDll, 'a.dll, function A'));
  RunEnd(D);
  AssertEquals('next run', 4, Calls);
end;

// the inner script may, the outer one was never asked: no way for it
procedure TTestPermit.RegReadOncePerRunAndKey;
var
  D: Integer;
begin
  Answer := True;
  D := RunBegin(akAi, 'outer');
  AssertTrue(Permit(ceRegRead, 'HKCU\a'));
  AssertTrue(Permit(ceRegRead, 'hkcu\A'));
  AssertEquals('same key', 1, Calls);
  AssertTrue(Permit(ceRegRead, 'HKCU\a\b'));
  AssertEquals('key below', 2, Calls);
  // a script that it runs
  RunBegin(akAi, 'inner');
  AssertTrue(Permit(ceRegRead, 'HKCU\a'));
  AssertEquals('inner', 3, Calls);
  RunEnd(D + 1);
  AssertTrue(Permit(ceRegRead, 'HKCU\a'));
  AssertEquals('outer still', 3, Calls);
  // a module that is told about something
  PushActor(akModule, [rfEvent], 'm');
  AssertTrue(Permit(ceRegRead, 'HKCU\a'));
  AssertEquals('event', 4, Calls);
  PopActor;
  RunEnd(D);
  D := RunBegin(akAi, 'outer');
  AssertTrue(Permit(ceRegRead, 'HKCU\a'));
  AssertEquals('next run', 5, Calls);
  RunEnd(D);
end;

procedure TTestPermit.ScriptSettingsOncePerRun;
var
  D: Integer;
  Later: TActors;
begin
  D := RunBegin(akAi, 'outer');
  Answer := False;
  AssertFalse('no', Permit(ceScriptSettingsWrite, 'HKS\a'));
  Answer := True;
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
  AssertEquals('a no is not kept as a yes', 2, Calls);
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\b'));
  AssertEquals('any key', 2, Calls);
  AssertTrue(Permit(ceRegWrite, 'HKCU\a'));
  AssertEquals('the registry asks', 3, Calls);
  // an own script started by the ai
  RunBegin(akOwnScript, 'inner');
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
  AssertEquals('inner', 4, Calls);
  AssertTrue(LastActor.Kind = akAi);
  RunEnd(D + 1);
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
  AssertEquals('outer still', 4, Calls);
  PushActor(akModule, [rfEvent], 'm');
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
  AssertEquals('event', 5, Calls);
  PopActor;
  Later := CurrentActors;
  RunEnd(D);
  D := RunAgainBegin(Later);
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
  AssertEquals('later', 6, Calls);
  RunEnd(D);
  D := RunBegin(akAi, 'outer');
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
  AssertEquals('next run', 7, Calls);
  RunEnd(D);
end;

procedure TTestPermit.SharedSettingsOncePerRunAndName;
var
  D, Inner: Integer;
begin
  D := RunBegin(akAi, 'outer');
  Answer := False;
  AssertFalse('no', Permit(ceSharedSettingsRead, 'HKSS\a'));
  Answer := True;
  AssertTrue(Permit(ceSharedSettingsRead, 'HKSS\a'));
  AssertEquals('a no is not kept as a yes', 2, Calls);
  AssertTrue(Permit(ceSharedSettingsRead, 'hkss\A'));
  AssertEquals('same name', 2, Calls);
  AssertTrue(Permit(ceSharedSettingsWrite, 'HKSS\a'));
  AssertEquals('reading is not writing', 3, Calls);
  AssertTrue(Permit(ceSharedSettingsWrite, 'HKSS\a'));
  AssertEquals('same name', 3, Calls);
  AssertTrue(Permit(ceSharedSettingsRead, 'HKSS\b'));
  AssertEquals('another name', 4, Calls);
  AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
  AssertEquals('its own values', 5, Calls);
  // an own script started by the ai
  Inner := RunBegin(akOwnScript, 'inner');
  AssertTrue(Permit(ceSharedSettingsRead, 'HKSS\a'));
  AssertEquals('inner', 6, Calls);
  AssertTrue(LastActor.Kind = akAi);
  RunEnd(Inner);
  RunEnd(D);
  D := RunBegin(akAi, 'outer');
  AssertTrue(Permit(ceSharedSettingsRead, 'HKSS\a'));
  AssertEquals('next run', 7, Calls);
  RunEnd(D);
end;

procedure TTestPermit.ScriptSettingsNoAskWithoutAi;
var
  K: TActorKind;
begin
  Answer := False;
  for K in [akOwnScript, akForeignScript] do
  begin
    PushActor(K, [rfNoUser], 'x');
    AssertTrue(Permit(ceScriptSettingsWrite, 'HKS\a'));
    AssertTrue(Permit(ceSharedSettingsRead, 'HKSS\a'));
    AssertTrue(Permit(ceSharedSettingsWrite, 'HKSS\a'));
    PopActor;
  end;
  AssertEquals('not asked', 0, Calls);
end;

procedure TTestPermit.RegReadIsNoOtherGrant;
var
  D: Integer;
  Later: TActors;
begin
  D := RunBegin(akAi, 'outer');
  Answer := False;
  AssertFalse('no', Permit(ceRegRead, 'HKCU\a'));
  Answer := True;
  AssertTrue(Permit(ceRegRead, 'HKCU\a'));
  AssertEquals('a no is not kept as a yes', 2, Calls);
  AssertTrue(Permit(ceRegWrite, 'HKCU\a'));
  AssertTrue(Permit(ceRegWrite, 'HKCU\a'));
  AssertEquals('every write asks', 4, Calls);
  Later := CurrentActors;
  RunEnd(D);
  // a form that is still there
  D := RunAgainBegin(Later);
  AssertTrue(Permit(ceRegRead, 'HKCU\a'));
  AssertEquals('later', 5, Calls);
  RunEnd(D);
end;

procedure TTestPermit.DllDeniedAsksAgain;
var
  D: Integer;
begin
  D := RunBegin(akOwnScript, 'outer');
  Answer := True;
  RunBegin(akOwnScript, 'inner');
  AssertTrue(Permit(ceLoadDll, 'a.dll, function A'));
  RunEnd(D + 1);
  Answer := False;
  AssertFalse('not from inner', Permit(ceLoadDll, 'a.dll, function A'));
  AssertEquals(2, Calls);
  Answer := True;
  AssertTrue(Permit(ceLoadDll, 'a.dll, function A'));
  AssertEquals('a no is not kept as a yes', 3, Calls);
  RunEnd(D);
end;

procedure TTestPermit.NoUserDeniesQuestions;
var
  K: TActorKind;
  E: TCmdEffect;
  A, B: TPermitAnswer;
begin
  for K := Low(TActorKind) to High(TActorKind) do
    for E := Low(TCmdEffect) to High(TCmdEffect) do
    begin
      A := PermitRule(K, [], E, PATH);
      B := PermitRule(K, [rfNoUser], E, PATH);
      if A = paAsk then
        A := paDeny;
      AssertTrue(ACTOR_NAMES[K] + ', ' + CMD_EFFECT_NAMES[E], A = B);
    end;
end;

procedure TTestPermit.NetworkNeverForAi;
const
  PATHS: array[0..5] of string = ('\\server\share\x', '//server/share/x', ' \\server\share\x',
    '\\?\UNC\server\share\x', '\??\UNC\server\share\x', '\\.\PhysicalDrive0');
var
  E: TCmdEffect;
  P: string;
begin
  for E in [ceFileRead, ceFileWrite, ceFileDelete, ceNetRead, ceRunProgram, ceLoadDll] do
    for P in PATHS do
    begin
      AssertTrue('ai ' + CMD_EFFECT_NAMES[E] + P, PermitRule(akAi, [], E, P) = paDeny);
      AssertTrue('user ' + P, PermitRule(akUser, [], E, P) = paAllow);
      if E <> ceLoadDll then
        AssertTrue('script ' + P, PermitRule(akOwnScript, [], E, P) = paAllow);
    end;
  AssertTrue('program', PermitRule(akAi, [], ceRunProgram, '"\\server\s\x.exe" /a') = paDeny);
  AssertTrue('url', PermitRule(akAi, [], ceRunProgram, 'file://server/s/x.exe') = paDeny);
  AssertTrue('local', PermitRule(akAi, [], ceFileRead, PATH) = paAsk);
  AssertTrue('long local', PermitRule(akAi, [], ceFileWrite, '\\?\' + PATH) = paAsk);
  AssertTrue('local program', PermitRule(akAi, [], ceRunProgram, '"C:\x.exe" /a') = paAsk);
  // what is open stays usable, wherever it came from
  AssertTrue('editor', PermitRule(akAi, [], ceEditorWrite, '\\server\share\x') = paAllow);
end;

// a user who says yes to everything does not help either
procedure TTestPermit.NetworkWithoutQuestion;
begin
  Answer := True;
  PushActor(akAi);
  AssertFalse('read', Permit(ceFileRead, '\\server\share\x'));
  AssertFalse('write', Permit(ceFileWrite, '\\server\share\x'));
  AssertFalse('look', Permit(ceNetRead, '\\server\share\x'));
  AssertEquals('not asked', 0, Calls);
  // a script of the user inside does not change it
  PushActor(akOwnScript);
  AssertFalse('own script of the ai', Permit(ceFileRead, '\\server\share\x'));
end;

procedure TTestPermit.EmptyStackIsUser;
begin
  AssertTrue(CurrentActor.Kind = akUser);
  AssertTrue('editor', Permit(ceEditorWrite, ''));
  AssertTrue('file', Permit(ceFileWrite, PATH));
  AssertEquals('not asked', 0, Calls);
  AssertFalse('not limited', PermitLimited);
end;

var
  Input: Boolean;

function FakeInput: Boolean;
begin
  Result := Input;
end;

// allowed all the same, but it can be seen in the log
procedure TTestPermit.NobodyWithoutInputWarns;
const
  MSG = 'nobody registered and no input, taken for the user: write a file, "C:\x\y.bin"';
begin
  UserInputActive := FakeInput;
  Input := True;
  AssertTrue(Permit(ceFileWrite, PATH));
  LogFlush;
  AssertFalse('input', FMem.Entry(0).Level = llWarn);
  Input := False;
  AssertTrue(Permit(ceFileWrite, PATH));
  LogFlush;
  AssertEquals(MSG, FMem.Entry(FMem.Count - 2).Text);
  AssertTrue('warning', FMem.Entry(FMem.Count - 2).Level = llWarn);
  // somebody is registered
  PushActor(akOwnScript);
  FMem.Clear;
  Permit(ceFileDelete, PATH);
  LogFlush;
  AssertEquals(1, FMem.Count);
end;

function TwoCalls: TCmdCalls;
begin
  Result := CmdCall(ceFileWrite, PATH);
  SetLength(Result, 2);
  Result[1].Effect := ceEditorDiscard;
  Result[1].Target := 'a';
end;

// asked before it begins, not again inside
procedure TTestPermit.OneQuestionPerCall;
var
  D: Integer;
begin
  PushActor(akAi);
  Answer := True;
  D := PermitCallBegin;
  PermitStep('Command X', TwoCalls);
  AssertEquals('Command X: write a file "C:\x\y.bin", discard editor data "a"', LastText);
  PermitCheck(ceFileWrite, 'c:\X\z\..\y.bin');
  // a module does the work
  PushActor(akModule);
  PermitCheck(ceFileWrite, PATH);
  PopActor;
  AssertEquals('one question', 1, Calls);
  // asked inside: once
  PermitCheck(ceFileDelete, PATH);
  PermitCheck(ceFileDelete, PATH);
  AssertEquals('two questions', 2, Calls);
  PermitCallCheck;
  PermitCallEnd(D);
end;

procedure TTestPermit.GrantIsForThisTarget;
var
  D: Integer;
begin
  PushActor(akAi);
  Answer := True;
  D := PermitCallBegin;
  PermitCheck(ceFileWrite, PATH);
  PermitCheck(ceFileWrite, PATH + '2');
  AssertEquals('other file', 2, Calls);
  PermitCheck(ceFileDelete, PATH);
  AssertEquals('other effect', 3, Calls);
  PermitCallEnd(D);
end;

// "write a file" does not say which one: the gate asks for every file
procedure TTestPermit.GrantWithoutTarget;
const
  EFFECTS: array[0..9] of TCmdEffect = (ceFileRead, ceFileWrite, ceFileDelete,
    ceRegRead, ceRegWrite, ceDriveRead, ceDriveWrite, ceProcessRead,
    ceProcessWrite, ceRunProgram);
var
  D, n: Integer;
  E: TCmdEffect;
begin
  PushActor(akAi);
  Answer := True;
  for E in EFFECTS do
  begin
    D := PermitCallBegin;
    PermitStep('Command X', CmdCall(E, ''));
    n := Calls;
    PermitCheck(E, PATH);
    PermitCheck(E, PATH + '2');
    if PermitRule(akAi, [], E, PATH) = paAsk then
      AssertEquals(CMD_EFFECT_NAMES[E], n + 2, Calls);
    PermitCallEnd(D);
  end;
  // these have no target
  D := PermitCallBegin;
  PermitStep('Command X', CmdCall(ceClipWrite, ''));
  n := Calls;
  PermitCheck(ceClipWrite, '');
  AssertEquals('clipboard', n, Calls);
  PermitCallEnd(D);
end;

procedure TTestPermit.GrantKeepsFolder;
var
  D: Integer;
  Old: string;
begin
  PushActor(akAi);
  Answer := True;
  Old := GetCurrentDir;
  D := PermitCallBegin;
  try
    // not in the folder of the program (uProtected)
    AssertTrue(SetCurrentDir(GetTempDir + '..'));
    PermitCheck(ceFileWrite, 'x.bin');
    PermitCheck(ceFileWrite, ExpandFileName('x.bin'));
    AssertEquals('same file', 1, Calls);
    AssertTrue(SetCurrentDir(GetTempDir));
    PermitCheck(ceFileWrite, 'x.bin');
    AssertEquals('another folder', 2, Calls);
  finally
    SetCurrentDir(Old);
    PermitCallEnd(D);
  end;
end;

procedure TTestPermit.GrantEndsWithCall;
var
  D, D2: Integer;
begin
  PushActor(akAi);
  Answer := True;
  D := PermitCallBegin;
  PermitCheck(ceFileWrite, PATH);
  // a script that the command runs
  D2 := PermitCallBegin(False);
  PermitCheck(ceFileWrite, PATH);
  PermitCheck(ceFileWrite, PATH);
  AssertEquals('the script asks for every step', 3, Calls);
  PermitCallEnd(D2);
  PermitCheck(ceFileWrite, PATH);
  AssertEquals('still granted', 3, Calls);
  PermitCallEnd(D);
  PermitCheck(ceFileWrite, PATH);
  AssertEquals('over', 4, Calls);
end;

// there is no such program: nothing starts when it is allowed
procedure RunNothing(const ADir: string);
begin
  AppExec('th_no_such_program.exe', '/x', ADir, 0, True);
end;

procedure TTestPermit.ProgramFolderInTheQuestion;
var
  Denied: Boolean;
  Output: string;
begin
  PushActor(akAi);
  Denied := False;
  try
    RunNothing('C:\th_folder');
  except
    on EPermitDenied do
      Denied := True;
  end;
  AssertTrue(Denied);
  AssertEquals('Start a program in "C:\th_folder": "th_no_such_program.exe /x"', LastText);
  AssertEquals('ai, start a program in "C:\th_folder", "th_no_such_program.exe ...": denied by the user', LastLog);
  // the other way to start one
  Answer := True;
  AppExec('th_no_such_program.exe', '/x', 'C:\th_other', 0, Output);
  AssertTrue(LastText, Pos('"C:\th_other"', LastText) > 0);
end;

// like a program that is there: ai tools are not even asked
procedure TTestPermit.ProgramFolderOnTheNetwork;
begin
  Answer := True;
  PushActor(akAi);
  try
    RunNothing('\\127.0.0.1\th_share');
    Fail('started');
  except
    on EPermitDenied do;
  end;
  AssertEquals('asked', 0, Calls);
end;

// no folder is another one, too
procedure TTestPermit.GrantIsForTheProgramFolder;
const
  DIRS: array[0..2] of string = ('C:\th_folder', 'C:\th_other', '');
var
  i, k, D: Integer;
begin
  Answer := True;
  PushActor(akAi);
  for i := 0 to High(DIRS) do
  begin
    Calls := 0;
    D := PermitCallBegin;
    try
      RunNothing(DIRS[i]);
      RunNothing(DIRS[i]);
      AssertEquals('remembered "' + DIRS[i] + '"', 1, Calls);
      for k := 1 to High(DIRS) do
      begin
        RunNothing(DIRS[(i + k) mod Length(DIRS)]);
        AssertEquals('"' + DIRS[i] + '", then "' + DIRS[(i + k) mod Length(DIRS)] + '"', k + 1, Calls);
      end;
    finally
      PermitCallEnd(D);
    end;
  end;
end;

// the same words are another folder when the current one has changed
procedure TTestPermit.GrantIsForTheRealProgramFolder;
var
  D: Integer;
  Old: string;
begin
  Answer := True;
  PushActor(akAi);
  Old := GetCurrentDir;
  D := PermitCallBegin;
  try
    AssertTrue(SetCurrentDir(GetTempDir));
    RunNothing('th_sub');
    AssertTrue(LastText, Pos(LowerCase(GetCurrentDir), LowerCase(LastText)) > 0);
    AssertTrue(SetCurrentDir(GetTempDir + '..'));
    RunNothing('th_sub');
    AssertEquals('another folder', 2, Calls);
  finally
    SetCurrentDir(Old);
    PermitCallEnd(D);
  end;
end;

procedure TTestPermit.EventGetsNoGrant;
var
  D: Integer;
begin
  PushActor(akAi);
  Answer := True;
  D := PermitCallBegin;
  PermitCheck(ceFileWrite, PATH);
  PushActor(akModule, [rfEvent]);
  Answer := False;
  AssertFalse(Permit(ceFileWrite, PATH));
  AssertEquals('asked', 2, Calls);
  PopActor;
  AssertFalse('no matter for the command', PermitCallDenied);
  PermitCallEnd(D);
end;

// somebody catches it: the command and the one around it are not done
procedure TTestPermit.DenialIsRemembered;
var
  D, D2: Integer;
begin
  PushActor(akAi);
  D := PermitCallBegin;
  D2 := PermitCallBegin;
  AssertFalse(Permit(ceFileWrite, PATH));
  AssertTrue('inside', PermitCallDenied);
  PermitCallEnd(D2);
  AssertTrue('around', PermitCallDenied);
  try
    PermitCallCheck;
    Fail('not raised');
  except
    on E: EPermitDenied do
      AssertEquals('The user did not allow it: Write a file "C:\x\y.bin"', E.Message);
  end;
  PermitCallEnd(D);
  AssertFalse('over', PermitCallDenied);
end;

procedure TTestPermit.DeniedIsNotAskedAgain;
var
  D: Integer;
begin
  PushActor(akAi);
  D := PermitCallBegin;
  AssertFalse(Permit(ceFileWrite, PATH));
  AssertFalse(Permit(ceFileWrite, PATH));
  AssertEquals('one question', 1, Calls);
  AssertFalse(Permit(ceFileWrite, PATH + '2'));
  AssertEquals('another file', 2, Calls);
  PermitCallEnd(D);
end;

procedure TTestPermit.GatesAreConnected;
begin
  PushActor(akAi);
  try
    FileGate(fuDelete, PATH);
    Fail('not raised');
  except
    on EPermitDenied do ;
  end;
  AssertEquals('Delete a file "C:\x\y.bin"', LastText);
  FileGate(fuProbe, PATH);
  AssertEquals('looking is free', 1, Calls);
end;

procedure TTestPermit.StackNests;
begin
  PushActor(akUser);
  PushActor(akOwnScript, [], 'a.ths');
  AssertTrue(CurrentActor.Kind = akOwnScript);
  AssertEquals('a.ths', CurrentActor.Name);
  PopActor;
  AssertTrue(CurrentActor.Kind = akUser);
  PopActor;
  AssertEquals(0, ActorDepth);
end;

procedure TTestPermit.StackAfterException;
begin
  PushActor(akUser);
  try
    PushActor(akAi);
    try
      raise EAbort.Create('');
    finally
      PopActor;
    end;
  except
    on EAbort do
      ;
  end;
  AssertTrue(CurrentActor.Kind = akUser);
end;

procedure TTestPermit.PopOfEmptyStack;
var
  Raised: Boolean;
begin
  Raised := False;
  try
    PopActor;
  except
    on EPermit do
      Raised := True;
  end;
  AssertTrue(Raised);
end;

procedure TTestPermit.NoUserIsInherited;
begin
  PushActor(akOwnScript, [rfNoUser, rfEvent]);
  PushActor(akAi);
  AssertTrue('only this flag', CurrentActor.Flags = [rfNoUser]);
  Answer := True;
  AssertFalse(Permit(ceFileWrite, PATH));
  AssertEquals('not asked', 0, Calls);
end;

// a module called by the ai does not get around the question, and the
// question names the ai
procedure TTestPermit.CallerCounts;
begin
  PushActor(akUser);
  PushActor(akAi, [], 'run_script');
  PushActor(akModule, [], 'x');
  AssertFalse(Permit(ceFileWrite, PATH));
  AssertEquals('asked', 1, Calls);
  AssertTrue('the ai is named', LastActor.Kind = akAi);
  AssertEquals('run_script', LastActor.Name);
  PopActor;
  PopActor;
  AssertTrue('the user alone', Permit(ceFileWrite, PATH));
  AssertEquals('not asked again', 1, Calls);
end;

procedure TTestPermit.OtherThreadIsUnknown;
var
  T: TPermitThread;
begin
  PushActor(akUser);
  T := TPermitThread.Create(True);
  try
    T.Start;
    T.WaitFor;
    AssertTrue('unknown', T.Kind = akUnknown);
    AssertTrue('editor', T.ReadOk);
    AssertFalse('file', T.WriteOk);
    AssertTrue('push refused', T.PushRaised);
  finally
    T.Free;
  end;
  AssertTrue('stack untouched', CurrentActor.Kind = akUser);
end;

procedure TTestPermit.Question;
begin
  PushActor(akAi, [], 'run_script');
  Answer := True;
  AssertTrue('allowed', Permit(ceFileWrite, PATH));
  AssertEquals('asked', 1, Calls);
  AssertTrue('effect', LastEffect = ceFileWrite);
  AssertEquals('target', PATH, LastTarget);
  AssertTrue('asking', WasAsking);
  AssertFalse('closed', PermitAsking);
  Answer := False;
  AssertFalse('denied', Permit(ceFileWrite, PATH));
  AssertTrue('no question', Permit(ceEditorWrite, ''));
  AssertEquals('asked twice', 2, Calls);
end;

procedure TTestPermit.NobodyToAskDenies;
begin
  PermitAsk := nil;
  PushActor(akAi);
  AssertFalse(Permit(ceFileWrite, PATH));
end;

procedure TTestPermit.NoQuestionInsideAQuestion;
begin
  PushActor(akAi);
  Answer := True;
  Nested := True;
  NestedAnswer := True;
  AssertTrue(Permit(ceFileDelete, PATH));
  AssertFalse('nested', NestedAnswer);
  AssertEquals('one question', 1, Calls);
end;

procedure TTestPermit.FailedQuestionIsClosed;
var
  Raised: Boolean;
begin
  PushActor(akAi);
  RaiseInAsk := True;
  Raised := False;
  try
    Permit(ceFileWrite, PATH);
  except
    Raised := True;
  end;
  AssertTrue('not allowed silently', Raised);
  AssertFalse('closed', PermitAsking);
end;

procedure TTestPermit.UserCopies;
begin
  AssertTrue('the user', CurrentActor.Kind = akUser);
  AssertFalse('no ai', ActorActs(akAi));
  AssertTrue('still open', PermitAsking);
  AssertTrue('copies', Permit(ceClipWrite, ''));
end;

procedure TTestPermit.UserFails;
begin
  PushActor(akUser);
  raise EAbort.Create('');
end;

// the code of the question, called by the fake
type
  TInQuestion = (iqNone, iqCopy, iqFail, iqDialog);

var
  InQuestion: TInQuestion;
  Test: TTestPermit;
  Copied: string;

function AskWithUser(const Actor: TActor; const Text: string;
  const ACalls: TCmdCalls; out Said: string): Boolean;
var
  F: TForm;
  Key: Word;
begin
  Inc(Calls);
  case InQuestion of
    iqCopy:
      PermitAsUser(Test.UserCopies);
    iqFail:
      try
        PermitAsUser(Test.UserFails);
      except
        on EAbort do;
      end;
    iqDialog:
      begin
        F := CreateMessageDialog(Text, mtWarning, [mbYes, mbNo]);
        try
          TTHSimpleDialog(F).OnlyForUser := True;
          Key := VK_C;
          F.OnKeyDown(F, Key, [ssCtrl]);
        finally
          F.Free;
        end;
      end;
  end;
  // what else comes from the message loop is not the user
  NestedAnswer := ActorActs(akAi) and (ActorDepth = 1) and PermitInCall;
  Result := True;
end;

procedure TTestPermit.UserInAQuestion;
var
  D: Integer;
begin
  Test := Self;
  PermitAsk := AskWithUser;
  InQuestion := iqCopy;
  PushActor(akAi);
  D := PermitCallBegin;
  try
    AssertTrue('allowed', Permit(ceFileWrite, PATH));
    AssertTrue('the ai is back', NestedAnswer);
    AssertFalse('nothing denied', PermitCallDenied);
    AssertEquals('one question', 1, Calls);
    // the ai got nothing of it
    InQuestion := iqNone;
    Permit(ceClipWrite, '');
    AssertEquals('asked for the ai', 2, Calls);
  finally
    PermitCallEnd(D);
  end;
end;

procedure TTestPermit.UserInAQuestionFails;
var
  D: Integer;
begin
  Test := Self;
  PermitAsk := AskWithUser;
  InQuestion := iqFail;
  PushActor(akAi);
  D := PermitCallBegin;
  try
    AssertTrue('allowed', Permit(ceFileWrite, PATH));
    AssertTrue('the ai is back', NestedAnswer);
  finally
    PermitCallEnd(D);
  end;
end;

// ctrl+c in the real message window
procedure TTestPermit.CopyOfTheQuestion;
var
  D: Integer;
begin
  SetClipText('before');
  PermitAsk := AskWithUser;
  InQuestion := iqDialog;
  PushActor(akAi);
  D := PermitCallBegin;
  try
    AssertTrue('allowed', Permit(ceFileWrite, PATH));
    AssertFalse('nothing denied', PermitCallDenied);
    PermitCallCheck;
  finally
    PermitCallEnd(D);
  end;
  PopActor;
  Copied := ClipText;
  AssertTrue(Copied, Pos(PATH, Copied) > 0);
end;

procedure TTestPermit.LogLine;
begin
  PushActor(akAi, [], 'run_script');
  Permit(ceFileWrite, PATH);
  AssertEquals('ai "run_script", write a file, "C:\x\y.bin": denied by the user',
    LastLog);
  AssertEquals('Permit', FMem.Entry(0).Category);
end;

procedure TTestPermit.LogLevels;
begin
  PushActor(akAi);
  Permit(ceEditorRead, PATH);
  Answer := True;
  Permit(ceFileWrite, PATH);
  Answer := False;
  Permit(ceFileWrite, PATH);
  LogFlush;
  AssertEquals('entries', 3, FMem.Count);
  AssertTrue('allowed', FMem.Entry(0).Level = llDebug);
  AssertTrue('by the user', FMem.Entry(1).Level = llInfo);
  AssertTrue('denied', FMem.Entry(2).Level = llInfo);
end;

procedure TTestPermit.LogTargetWithoutSecrets;
begin
  AssertEquals('path', 'C:\a b\c.bin', PermitLogTarget(ceFileWrite, 'C:\a b\c.bin'));
  AssertEquals('one line', 'a b', PermitLogTarget(ceFileWrite, 'a'#13#10'b'));
  AssertEquals('program', 'tool.exe', PermitLogTarget(ceRunProgram, 'tool.exe'));
  AssertEquals('parameters', 'tool.exe ...',
    PermitLogTarget(ceRunProgram, 'tool.exe -p secret'));
  AssertEquals('quoted', '"C:\a b\t.exe" ...',
    PermitLogTarget(ceRunProgram, '"C:\a b\t.exe" -p secret'));
  AssertEquals('open quote', ' ...', PermitLogTarget(ceRunProgram, '"C:\a secret'));
  AssertEquals('url', 'https://host ...',
    PermitLogTarget(ceRunProgram, 'https://host/p?token=secret'));
  AssertEquals('url without path', 'https://host',
    PermitLogTarget(ceRunProgram, 'https://host'));
  AssertEquals('user in the url', 'https:// ...',
    PermitLogTarget(ceNetRead, 'https://me:secret@host/x'));
end;

initialization
  RegisterTest(TTestPermit);
end.
