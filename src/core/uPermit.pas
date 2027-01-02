(*
  Tiny Hexer - the permission gate
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Permit is called where an effect really happens. who acts comes from a
  stack: whoever starts something pushes its actor and pops it in a finally
  block. every actor on the stack counts and the strictest answer wins, so a
  module called by an ai script may not do more than the ai. nobody on the
  stack is the user, another thread than the main thread is akUnknown.

  the gates (files, registry, drives, processes, programs, dlls, clipboard,
  printer) call PermitCheck. a command says before it runs what it is going to
  do (PermitStep between PermitCallBegin and PermitCallEnd), so the question
  does not come in the middle of the work: what the user allowed there, the
  gates do not ask again.
*)
unit uPermit;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, uCmdEffect, uCmdCatalog, uLog;

type
  TActor = record
    Kind: TActorKind;
    Flags: TRunFlags;
    Name: string;      // the script or module, for the question and the log
    Connection: string; // akAi: the client (uMcpConnection), '' if not known
    // a script: what the user allowed until it ends
    DllsAllowed: Boolean;           // ceLoadDll, any dll
    KeysAllowed: TCmdCalls;         // KEY_EFFECTS, these keys
    ScriptSettingsAllowed: Boolean; // ceScriptSettingsWrite, any key
    FilesChosen: array of string;   // ceFileWrite, these files (RealFileName)
    AllAllowed: Boolean;            // all but dlls and the folders of tiny hexer
  end;

  TActors = array of TActor;

  { asks the user; True if allowed. Text: the whole question in one line;
    Calls: the effects in it, may be empty; Answer: for the log, '' for just
    allowed or denied by the user }
  TPermitAsk = function(const Actor: TActor; const Text: string;
    const Calls: TCmdCalls; out Answer: string): Boolean;

  // a mistake of the program
  EPermit = class(Exception);
  // not allowed. a script cannot catch it
  EPermitDenied = class(EKnown)
    constructor Create(const Msg: string);
  end;

var
  { asks the user; unset means deny. it has to be a dialog for the person at the
    screen: an ai tool must never be able to answer it, not even with full
    control over the program (see PermitAsking) }
  PermitAsk: TPermitAsk = nil;
  { True while the main thread works on a key, the mouse or a menu (uUserInput).
    set: something that nobody is registered for and that no input caused is
    logged as a warning, it may have lost its actor }
  UserInputActive: function: Boolean = nil;

// main thread only; every push needs its pop in a finally block
procedure PushActor(AKind: TActorKind; AFlags: TRunFlags = [];
  const AName: string = '');
procedure PopActor;
// for the innermost actor. an ai below it hands its own one on
procedure SetActorConnection(const AConnection: string);
// of the ai that acts; '' if it has none, or if several with different ones act
function AiConnection: string;
function ActorDepth: Integer;
// back to a depth of before
procedure PopActors(ADepth: Integer);
// a copy of the stack, for what the same actors do later
function CurrentActors: TActors;
// True if one of the actors on the stack is of this kind
function ActorActs(AKind: TActorKind): Boolean;
function HasActor(const AActors: TActors; AKind: TActorKind): Boolean;
// True if a module is told about something since the innermost AKind came
function InEventOf(AKind: TActorKind): Boolean;
// the innermost actor; the user for an empty stack, akUnknown in another thread
function CurrentActor: TActor;
// True if one of the actors on the stack has to ask for what commands do or may not do it
function PermitLimited: Boolean;
// True while an ai tool acts
function AiActive: Boolean;

function StricterAnswer(A, B: TPermitAnswer): TPermitAnswer;
// the rule for one actor, without questions or state
function PermitRule(Kind: TActorKind; Flags: TRunFlags; Effect: TCmdEffect;
  const Target: string): TPermitAnswer;
// the strictest rule of all actors, without questions
function PermitAnswer(const Call: TCmdCall): TPermitAnswer;
{ may the current actors do this? asks the user if a rule says so, and logs
  the decision (category Permit). Target: path, drive, process ...; never
  contents of files or of the clipboard }
function Permit(Effect: TCmdEffect; const Target: string): Boolean;
{ the user chose AFileName in a dialog to save: the script that opened it writes
  this file without a question until it ends. what is denied stays denied }
procedure PermitChosen(const AFileName: string);
{ for PermitAsk: the user allows the script everything else until it ends. dlls and
  the folders of tiny hexer (IsPowerful) still ask. not under an ai tool }
procedure PermitRestOfScript;
{ the folder that the user can allow an ai tool for this call: the real one of the file,
  without links. '' if there is none to allow: only reading and writing files on this
  computer (or an allowed server), not the folders of tiny hexer }
function PermitFolder(const Call: TCmdCall): string;
// asks each time, whatever the user has allowed the script
function IsPowerful(const Call: TCmdCall): Boolean;
// the same for a gate: raises EPermitDenied
procedure PermitCheck(Effect: TCmdEffect; const Target: string;
  const Backup: string = ''; const Folder: string = '');
{ the same for a command, with one question for all of it. What: its name.
  without Calls it is not known what it does: whoever may not do everything
  has to ask }
procedure PermitStep(const What: string; const Calls: TCmdCalls);

{ a call of a command: what the user allows inside is not asked again until its
  end, for the same effect and target. a script that it runs starts with
  Inherit False and knows nothing of it }
function PermitCallBegin(Inherit: Boolean = True): Integer;
{ raises EPermitDenied if something in this call was denied, also if somebody
  caught that; the caller of a command does not go on then }
procedure PermitCallCheck;
function PermitCallDenied: Boolean;
// a call that remembers what was allowed is under way
function PermitInCall: Boolean;
procedure PermitCallEnd(ADepth: Integer);

{ what the user does in a window that only the user answers: AProc runs without the
  actors that wait for the answer, and leaves nothing to them }
procedure PermitAsUser(AProc: TThreadMethod);
// True while a question of the gate is open
function PermitAsking: Boolean;
// Target as the log has it: one line, no parameters of programs or urls
function PermitLogTarget(Effect: TCmdEffect; const Target: string): string;
// the text of a question
function PermitText(const What: string; const Calls: TCmdCalls): string;

{ False for a path that leaves this computer or the file system: \\server\share, //server,
  devices (\\.\) and other \\?\ or \??\ forms than a local drive; already testing whether such a
  file exists sends the windows logon of the user to the server }
function IsLocalPath(const Path: string): Boolean;

implementation

uses
  THFileGate, uMcpText, uMcpConnection, uSafeFolders, uProtected, uPermitRules;

const
  LOG_CATEGORY = 'Permit';

  ALL_EFFECTS = [Low(TCmdEffect)..High(TCmdEffect)];
  { what a command of the program may do. none loads a dll for its caller, only
    a script does that itself (uDllGate) }
  COMMAND_EFFECTS = ALL_EFFECTS - [ceLoadDll];

  // the table of the user says what they may do (uPermitRules)
  GUARDED = [akOwnScript, akForeignScript, akAi];

  // there is only one, so there is no target to compare
  ONE_TARGET = [ceClipRead, ceClipWrite, cePrint];
  // one question for a key and a run
  KEY_EFFECTS = [ceRegRead, ceSharedSettingsRead, ceSharedSettingsWrite];

type
  TPermitCall = record
    Depth: Integer;      // of the actors when it began
    Inherit: Boolean;
    Granted: TCmdCalls;
    Denied: string;      // the first thing that was not allowed
  end;
  TPermitCalls = array of TPermitCall;

var
  Actors: TActors;
  Calls: TPermitCalls;
  Asking: Boolean = False;
  LastNobody: string = '';

function InMainThread: Boolean;
begin
  Result := GetCurrentThreadId = MainThreadID;
end;

procedure PushActor(AKind: TActorKind; AFlags: TRunFlags; const AName: string);
var
  Connection: string;
  A: TActor;
begin
  if not InMainThread then
    raise EPermit.Create('PushActor outside the main thread');
  // without a user around the caller, there is none inside either
  if Length(Actors) > 0 then
    AFlags := AFlags + Actors[High(Actors)].Flags * [rfNoUser];
  Connection := '';
  if AKind = akAi then
    for A in Actors do
      if A.Kind = akAi then
        Connection := A.Connection;
  SetLength(Actors, Length(Actors) + 1);
  Actors[High(Actors)].Connection := Connection;
  with Actors[High(Actors)] do
  begin
    Kind := AKind;
    Flags := AFlags;
    Name := AName;
    DllsAllowed := False;
    KeysAllowed := nil;
    ScriptSettingsAllowed := False;
    FilesChosen := nil;
    AllAllowed := False;
  end;
end;

procedure PopActor;
begin
  if not InMainThread then
    raise EPermit.Create('PopActor outside the main thread');
  if Length(Actors) = 0 then
    raise EPermit.Create('PopActor without PushActor');
  SetLength(Actors, Length(Actors) - 1);
end;

procedure SetActorConnection(const AConnection: string);
begin
  if InMainThread and (Actors <> nil) then
    Actors[High(Actors)].Connection := AConnection;
end;

function AiConnection: string;
var
  A: TActor;
  First: Boolean;
begin
  Result := '';
  First := True;
  if InMainThread then
    for A in Actors do
      if A.Kind = akAi then
      begin
        if not First and (A.Connection <> Result) then
          Exit('');
        Result := A.Connection;
        First := False;
      end;
end;

function ActorDepth: Integer;
begin
  Result := Length(Actors);
end;

procedure PopActors(ADepth: Integer);
begin
  if not InMainThread then
    raise EPermit.Create('PopActors outside the main thread');
  if ADepth > Length(Actors) then
    raise EPermit.Create('PopActors without PushActor');
  SetLength(Actors, ADepth);
end;

function CurrentActors: TActors;
var
  i: Integer;
begin
  Result := nil;
  if InMainThread then
    Result := Copy(Actors);
  for i := 0 to High(Result) do
  begin
    Result[i].DllsAllowed := False;
    Result[i].KeysAllowed := nil;
    Result[i].ScriptSettingsAllowed := False;
    Result[i].FilesChosen := nil;
    Result[i].AllAllowed := False;
  end;
end;

function HasActor(const AActors: TActors; AKind: TActorKind): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(AActors) do
    if AActors[i].Kind = AKind then
      Exit(True);
  Result := False;
end;

function ActorActs(AKind: TActorKind): Boolean;
begin
  Result := InMainThread and HasActor(Actors, AKind);
end;

function InEventOf(AKind: TActorKind): Boolean;
var
  i: Integer;
begin
  Result := False;
  if InMainThread then
    for i := High(Actors) downto 0 do
    begin
      if Actors[i].Kind = AKind then
        Exit;
      if rfEvent in Actors[i].Flags then
        Exit(True);
    end;
end;

function CurrentActor: TActor;
begin
  Result := Default(TActor);
  if InMainThread then
    if Length(Actors) > 0 then
      Result := Actors[High(Actors)]
    else
      Result.Kind := akUser;
end;

{ one effect, without its target. another thread: only what stays in the editor
  and can be undone }
function KindAnswer(Kind: TActorKind; Effect: TCmdEffect): TPermitAnswer;
begin
  if Kind in GUARDED then
    Result := EffectAnswer(Kind, Effect)
  else if (Kind <> akUnknown) or (Effect in [ceCompute, ceEditorRead, ceEditorWrite]) then
    Result := paAllow
  else
    Result := paDeny;
end;

// everything that a command of the program can do
function MayAll(Kind: TActorKind): Boolean;
var
  E: TCmdEffect;
begin
  for E in COMMAND_EFFECTS do
    if KindAnswer(Kind, E) <> paAllow then
      Exit(False);
  Result := True;
end;

function PermitLimited: Boolean;
var
  A: TActor;
begin
  if not InMainThread then
    Exit(True);
  for A in Actors do
    if not MayAll(A.Kind) then
      Exit(True);
  Result := False;
end;

function AiActive: Boolean;
begin
  Result := ActorActs(akAi);
end;

function IsLocalPath(const Path: string): Boolean;
var
  P: string;
begin
  P := StringReplace(Path, '/', '\', [rfReplaceAll]);
  if Copy(P, 1, 4) = '\??\' then
    Exit(False);
  if Copy(P, 1, 2) <> '\\' then
    Exit(True);
  // \\?\C:\... is a local long path
  Result := (Length(P) >= 7) and (Copy(P, 1, 4) = '\\?\') and
    (UpCase(P[5]) in ['A'..'Z']) and (P[6] = ':') and (P[7] = '\');
end;

function StricterAnswer(A, B: TPermitAnswer): TPermitAnswer;
begin
  if A > B then
    Result := A
  else
    Result := B;
end;

{ the target is on another computer or a device. already a look at
  \\server\share sends the windows logon to the server }
function OnNetwork(Kind: TActorKind; Effect: TCmdEffect; const Target: string): Boolean;

  // for an ai tool a server that the user has allowed is like this computer
  function Away(const Path: string): Boolean;
  begin
    Result := not IsLocalPath(Path) and not ((Kind = akAi) and OnAllowedServer(Path));
  end;

var
  P: string;
begin
  Result := False;
  P := Trim(Target);
  if P = '' then
    Exit;
  case Effect of
    ceFileRead, ceFileWrite, ceFileDelete:
      // the current folder may be there
      Result := Away(P) or Away(ExpandFileName(P));
    ceRunProgram, ceLoadDll:
      begin
        // may be quoted, a program with parameters
        if P[1] = '"' then
          Delete(P, 1, 1);
        if SameText(Copy(P, 1, 5), 'file:') then
          Delete(P, 1, 5);
        Result := Away(P);
      end;
  end;
end;

function PermitRule(Kind: TActorKind; Flags: TRunFlags; Effect: TCmdEffect;
  const Target: string): TPermitAnswer;
begin
  Result := KindAnswer(Kind, Effect);
  if (Effect = ceNetRead) and (Kind = akAi) and OnAllowedServer(Target) then
    Result := paAllow;
  if (Result = paAsk) and (rfNoUser in Flags) then
    Result := paDeny;
  if OnNetwork(Kind, Effect, Target) then
    Result := StricterAnswer(Result, PermitRule(Kind, Flags, ceNetRead, Target));
end;

function PermitLogTarget(Effect: TCmdEffect; const Target: string): string;
var
  i, n: Integer;
begin
  Result := Trim(McpGuardText(Target));
  n := Length(Result);
  i := Pos('://', Result);
  if i > 0 then
  begin
    // only scheme and host: user, path and query may hold secrets
    Inc(i, 3);
    n := i;
    while (n <= Length(Result)) and not (Result[n] in ['/', '\', '?', '#', ' ', '"']) do
      Inc(n);
    Dec(n);
    if Pos('@', Copy(Result, i, n - i + 1)) > 0 then
      n := i - 1;
  end
  else if Effect = ceRunProgram then
  begin
    // only the program, not its parameters
    if Copy(Result, 1, 1) = '"' then
    begin
      i := Pos('"', Copy(Result, 2, MaxInt));
      if i > 0 then
        n := i + 1
      else
        n := 0;
    end
    else
    begin
      i := Pos(' ', Result);
      if i > 0 then
        n := i - 1;
    end;
  end;
  if n < Length(Result) then
    Result := Copy(Result, 1, n) + ' ...';
end;

// a file on another computer is a question about the network. the gate names a
// folder with the backslash at the end
function EffectName(const Call: TCmdCall): string;
var
  Folder: Boolean;
begin
  Folder := (Call.Target <> '') and (Call.Target[Length(Call.Target)] in AllowDirectorySeparators);
  if (Call.Effect = ceFileRead) and not IsLocalPath(Call.Target) then
    Result := CMD_EFFECT_NAMES[ceNetRead]
  else if Folder and (Call.Effect = ceFileRead) then
    Result := 'read a folder'
  else if Folder and (Call.Effect = ceFileWrite) then
    Result := 'create a folder'
  else
    Result := CMD_EFFECT_NAMES[Call.Effect];
end;

constructor EPermitDenied.Create(const Msg: string);
begin
  inherited Create(Msg);
  // by Decide
  Logged := True;
end;

procedure LogDecision(Level: TLogLevel; const Actor: TActor; const What: string;
  const Calls: TCmdCalls; const Answer: string);
var
  Who, S: string;
  i: Integer;
begin
  if not LogEnabled(LOG_CATEGORY, Level) then
    Exit;
  Who := ACTOR_NAMES[Actor.Kind];
  if Actor.Name <> '' then
    Who := Who + ' "' + McpGuardText(Actor.Name) + '"';
  if What <> '' then
    Who := Who + ', ' + McpGuardText(What);
  for i := 0 to High(Calls) do
  begin
    S := Who + ', ' + EffectName(Calls[i]);
    if Calls[i].Folder <> '' then
      S := S + ' in "' + PermitLogTarget(ceFileRead, Calls[i].Folder) + '"';
    S := S + ', "' + PermitLogTarget(Calls[i].Effect, Calls[i].Target) + '": ' + Answer;
    Log(Level, LOG_CATEGORY, S);
  end;
  if Calls = nil then
    Log(Level, LOG_CATEGORY, Who + ': ' + Answer);
end;

function PermitText(const What: string; const Calls: TCmdCalls): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Calls) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + EffectName(Calls[i]);
    // before the target: McpGuardText cuts long parameters off at the end
    if Calls[i].Folder <> '' then
      Result := Result + ' in "' + Calls[i].Folder + '":';
    if Calls[i].Target <> '' then
      Result := Result + ' "' + Calls[i].Target + '"';
  end;
  if What = '' then
    Result := UpperCase(Copy(Result, 1, 1)) + Copy(Result, 2, MaxInt)
  else if Result = '' then
    Result := What
  else
    Result := What + ': ' + Result;
  Result := McpGuardText(Result);
end;

function PermitCallBegin(Inherit: Boolean): Integer;
begin
  if not InMainThread then
    raise EPermit.Create('PermitCallBegin outside the main thread');
  Result := Length(Calls);
  SetLength(Calls, Result + 1);
  Calls[Result] := Default(TPermitCall);
  Calls[Result].Depth := ActorDepth;
  Calls[Result].Inherit := Inherit;
end;

function PermitCallDenied: Boolean;
begin
  Result := InMainThread and (Calls <> nil) and (Calls[High(Calls)].Denied <> '');
end;

procedure PermitCallCheck;
begin
  if PermitCallDenied then
    raise EPermitDenied.Create(Calls[High(Calls)].Denied);
end;

// a module was told about something after the call had begun: not part of it
function EventSince(ADepth: Integer): Boolean;
var
  i: Integer;
begin
  for i := ADepth to High(Actors) do
    if rfEvent in Actors[i].Flags then
      Exit(True);
  Result := False;
end;

procedure PermitCallEnd(ADepth: Integer);
var
  Denied: string;
begin
  // the call around it was not done either
  Denied := '';
  if Calls[ADepth].Inherit then
    Denied := Calls[ADepth].Denied;
  SetLength(Calls, ADepth);
  if (ADepth > 0) and (Denied <> '') and (Calls[ADepth - 1].Denied = '') and
    not EventSince(Calls[ADepth - 1].Depth) then
    Calls[ADepth - 1].Denied := Denied;
end;

// the call that a question belongs to, nil without
function CallNow: Pointer;
begin
  Result := nil;
  if InMainThread and (Calls <> nil) and not EventSince(Calls[High(Calls)].Depth) then
    Result := @Calls[High(Calls)];
end;

function PermitInCall: Boolean;
var
  P: ^TPermitCall;
begin
  P := CallNow;
  Result := (P <> nil) and P^.Inherit;
end;

// the current folder may change during a call
function FullTarget(const Call: TCmdCall): string;
begin
  Result := Call.Target;
  if (Result <> '') and
    (Call.Effect in [ceFileRead, ceFileWrite, ceFileDelete, ceNetRead]) then
    Result := ExpandFileName(Result);
end;

function SameTarget(Effect: TCmdEffect; const A, B: string): Boolean;
begin
  // a question that did not name the target is no permission for any target
  Result := (Effect in ONE_TARGET) or SameText(A, B);
end;

// the innermost script, also one of an ai tool, -1 without: it is the one that calls a dll
function ScriptNow: Integer;
begin
  Result := High(Actors);
  while (Result >= 0) and not (Actors[Result].Kind in GUARDED) do
    Dec(Result);
end;

{ the innermost script, also one of an ai tool, -1 without. what a module does
  because of an event is not part of the script }
function RunNow: Integer;
begin
  if not InMainThread then
    Exit(-1);
  Result := High(Actors);
  while (Result >= 0) and not (Actors[Result].Kind in GUARDED) do
    Dec(Result);
  if (Result >= 0) and EventSince(Result) then
    Result := -1;
end;

procedure PermitChosen(const AFileName: string);
var
  i: Integer;
  Name: string;
begin
  i := RunNow;
  // the ai could have led the user there; its dialogs are cancelled anyway
  if (i < 0) or AiActive or (Trim(AFileName) = '') then
    Exit;
  Name := RealFileName(ExpandFileName(AFileName), True);
  if Name <> '' then
    Insert(Name, Actors[i].FilesChosen, MaxInt);
end;

procedure PermitRestOfScript;
var
  i: Integer;
begin
  i := RunNow;
  if (i >= 0) and not AiActive then
    Actors[i].AllAllowed := True;
end;

function IsPowerful(const Call: TCmdCall): Boolean;
begin
  Result := (Call.Effect = ceLoadDll) or ((Call.Effect in [ceFileWrite, ceFileDelete]) and
    (ProtectionOf(Call.Target) <> prNone));
end;

function PermitFolder(const Call: TCmdCall): string;
var
  Name: string;
begin
  Result := '';
  Name := FullTarget(Call);
  if not (Call.Effect in [ceFileRead, ceFileWrite]) or (Trim(Name) = '') or
    OnNetwork(akAi, Call.Effect, Name) or IsPowerful(Call) then
    Exit;
  // a folder that is created is not a file of it, a stream of a file neither
  if (Call.Effect = ceFileWrite) and (Name[Length(Name)] in AllowDirectorySeparators) or
    (LastDelimiter(':', Name) > 2) then
    Exit;
  Result := RealFileName(Name, True);
  if (Result <> '') and (Name[Length(Name)] in AllowDirectorySeparators) then
    Result := IncludeTrailingPathDelimiter(Result);
  Result := ExtractFilePath(Result);
  // behind a link may be something else than a file
  if (Result = '') or (Result[Length(Result)] <> PathDelim) or
    (LastDelimiter(':', Result) > 2) or OnNetwork(akAi, Call.Effect, Result) then
    Result := '';
end;

// the user has allowed the ai tool the folder until it disconnects
function InAllowedFolder(const Call: TCmdCall): Boolean;
var
  Id: string;
begin
  Id := AiConnection;
  Result := (Id <> '') and not InEventOf(akAi) and
    McpFolderAllowed(Id, Call.Effect, PermitFolder(Call));
end;

function IsChosen(const AFileName: string): Boolean;
var
  i: Integer;
  Name, Chosen: string;
begin
  Result := False;
  i := RunNow;
  if (i < 0) or AiActive or (Actors[i].FilesChosen = nil) or (Trim(AFileName) = '') then
    Exit;
  // what windows opens now, not what the name meant in the dialog
  Name := RealFileName(ExpandFileName(AFileName), True);
  for Chosen in Actors[i].FilesChosen do
    if SameText(Chosen, Name) then
      Exit(True);
end;

function IsGranted(const Call: TCmdCall): Boolean;
var
  G: TCmdCall;
  P: ^TPermitCall;
  i: Integer;
begin
  Result := False;
  { one function of a dll can do everything, so more questions protect nobody.
    not for the scripts that this one runs }
  if Call.Effect = ceLoadDll then
  begin
    if not InMainThread then
      Exit;
    i := ScriptNow;
    Exit((i >= 0) and Actors[i].DllsAllowed);
  end;
  i := RunNow;
  if (i >= 0) and Actors[i].AllAllowed and not IsPowerful(Call) then
    Exit(True);
  if Call.Effect = ceScriptSettingsWrite then
  begin
    Exit((i >= 0) and Actors[i].ScriptSettingsAllowed);
  end;
  // a script reads its settings value by value: one question for the key. not
  // for keys below it, and never for writing to the registry
  if (Call.Effect in KEY_EFFECTS) and (Call.Target <> '') and (i >= 0) then
    for G in Actors[i].KeysAllowed do
      if (G.Effect = Call.Effect) and SameText(G.Target, Call.Target) then
        Exit(True);
  if (Call.Effect = ceFileWrite) and IsChosen(Call.Target) then
    Exit(True);
  if InAllowedFolder(Call) then
    Exit(True);
  P := CallNow;
  // nothing else is granted to a whole script, it asks for every step
  if (P <> nil) and P^.Inherit then
    for G in P^.Granted do
      if (G.Effect = Call.Effect) and SameText(G.Folder, Call.Folder) and
        SameTarget(G.Effect, G.Target, FullTarget(Call)) then
        Exit(True);
end;

{ the strictest answer of all actors, with the one who gave it. AllOf: not one
  effect but everything }
function AnswerFor(const Call: TCmdCall; AllOf: Boolean; var Actor: TActor): TPermitAnswer;
var
  Protection: TProtection = prNone;
  Known: Boolean = False;

  { settings, program and scripts: never for scripts from outside. own scripts
    keep their folder }
  function Guard(const A: TActor): TPermitAnswer;
  begin
    if not Known then
      Protection := ProtectionOf(Call.Target);
    Known := True;
    Result := paAllow;
    if Protection = prNone then
      Exit;
    if A.Kind = akForeignScript then
      Exit(paDeny);
    if (A.Kind = akOwnScript) and (Protection = prScripts) then
      Exit;
    Result := RowAnswer(A.Kind, pwFolders);
    if (Result = paAsk) and (rfNoUser in A.Flags) then
      Result := paDeny;
  end;

  function RuleOf(const A: TActor): TPermitAnswer;
  begin
    if not AllOf then
    begin
      if (A.Kind = akAi) and (Call.Effect = ceFileRead) and
        IsLocalPath(ExpandFileName(Trim(Call.Target))) and InSafeFolder(Call.Target) then
        Exit(paAllow);
      Result := PermitRule(A.Kind, A.Flags, Call.Effect, Call.Target);
      // windows also looks for dlls there
      if OnNetwork(A.Kind, ceFileRead, Call.Folder) then
        Result := StricterAnswer(Result, PermitRule(A.Kind, A.Flags, ceNetRead, Call.Folder));
      if (Call.Effect in [ceFileWrite, ceFileDelete]) and (A.Kind in GUARDED) and
        (Result <> paDeny) then
        Result := StricterAnswer(Result, Guard(A));
      Exit;
    end;
    Result := paAllow;
    if MayAll(A.Kind) then
      Exit;
    if A.Kind in GUARDED then
      Result := paAsk
    else
      Result := paDeny;
    if (Result = paAsk) and (rfNoUser in A.Flags) then
      Result := paDeny;
  end;

var
  A: TPermitAnswer;
  i: Integer;
begin
  Actor := CurrentActor;
  Result := RuleOf(Actor);
  if InMainThread then
    for i := High(Actors) - 1 downto 0 do
    begin
      A := RuleOf(Actors[i]);
      if StricterAnswer(A, Result) <> Result then
      begin
        Result := A;
        Actor := Actors[i];
      end;
    end;
end;

function PermitAnswer(const Call: TCmdCall): TPermitAnswer;
var
  A: TActor;
begin
  A := Default(TActor);
  Result := AnswerFor(Call, False, A);
end;

{ nobody is registered and the user did not do anything: something delayed has
  lost its actor. it still counts as the user }
procedure WarnNobody(const Call: TCmdCall);
var
  S: string;
begin
  if not Assigned(UserInputActive) or not InMainThread or (Actors <> nil) or
    (KindAnswer(akUnknown, Call.Effect) = paAllow) or UserInputActive() then
    Exit;
  S := 'nobody registered and no input, taken for the user: ' +
    CMD_EFFECT_NAMES[Call.Effect] + ', "' +
    PermitLogTarget(Call.Effect, Call.Target) + '"';
  // a drive is read again and again
  if S = LastNobody then
    Exit;
  LastNobody := S;
  Log(llWarn, LOG_CATEGORY, S);
end;

const
  NOT_ALLOWED = 'The user did not allow it: ';
  // the row of the page Permissions says no: nobody was asked
  NOT_BY_SETTINGS = 'Not allowed by the settings (Tools/Settings, Permissions): ';
  NOT_WITHOUT_USER = 'Not allowed, because nobody can be asked: ';

// why it is denied without a question. AAnswer: without regard to who can be asked
function DeniedText(const A: TActor; AAnswer: TPermitAnswer): string;
begin
  if not (A.Kind in GUARDED) then
    Result := 'Not allowed: '
  else if (rfNoUser in A.Flags) and (AAnswer <> paDeny) then
    Result := NOT_WITHOUT_USER
  else
    Result := NOT_BY_SETTINGS;
end;

// '' if allowed, otherwise why not
function Decide(const What: string; const ACalls: TCmdCalls): string;

  function Refuse(const Actor: TActor; const Asked: TCmdCalls;
    const Why, Msg: string): string;
  var
    P: ^TPermitCall;
  begin
    LogDecision(llInfo, Actor, What, Asked, Why);
    Result := Msg + PermitText(What, Asked);
    P := CallNow;
    if (P <> nil) and (P^.Denied = '') then
      P^.Denied := Result;
  end;

var
  Actor, A: TActor;
  Asked: TCmdCalls;
  Answer: TPermitAnswer;
  Said: string;
  C: TCmdCall;
  Ok: Boolean;
  P: ^TPermitCall;
  i: Integer;
begin
  Result := '';
  Asked := nil;
  Answer := paAllow;
  if ACalls = nil then
    Answer := AnswerFor(Default(TCmdCall), True, Actor);
  for C in ACalls do
  begin
    WarnNobody(C);
    case AnswerFor(C, False, A) of
      paDeny:
        if (C.Effect in [ceFileWrite, ceFileDelete]) and (A.Kind in GUARDED) and
          (PermitRule(A.Kind, A.Flags, C.Effect, C.Target) <> paDeny) then
          Exit(Refuse(A, TCmdCalls.Create(C), 'denied, protected',
            'Not allowed in the folders of Tiny Hexer: '))
        else
          Exit(Refuse(A, TCmdCalls.Create(C), 'denied',
            DeniedText(A, PermitRule(A.Kind, A.Flags - [rfNoUser], C.Effect, C.Target))));
      paAsk:
        if IsGranted(C) then
          LogDecision(llDebug, A, What, TCmdCalls.Create(C), 'allowed before')
        else
        begin
          Answer := paAsk;
          Actor := A;
          SetLength(Asked, Length(Asked) + 1);
          Asked[High(Asked)] := C;
        end;
    else
      LogDecision(llDebug, A, What, TCmdCalls.Create(C), 'allowed');
    end;
  end;
  if Answer = paAllow then
    Exit;
  if Answer = paDeny then
    // not one effect but everything
    Exit(Refuse(Actor, Asked, 'denied', DeniedText(Actor, paAsk)));
  if Asking then
    // from the message loop of the open question
    Exit(Refuse(Actor, Asked, 'denied, another question is open',
      'Not allowed, because another question is open: '));
  if not Assigned(PermitAsk) then
    Exit(Refuse(Actor, Asked, 'denied, nobody to ask', NOT_WITHOUT_USER));
  // somebody in this call caught it and tries again
  P := CallNow;
  if (P <> nil) and P^.Inherit and
    (P^.Denied = NOT_ALLOWED + PermitText(What, Asked)) then
    Exit(P^.Denied);
  Asking := True;
  try
    Ok := PermitAsk(Actor, PermitText(What, Asked), Asked, Said);
  finally
    Asking := False;
  end;
  if not Ok then
  begin
    if Said = '' then
      Said := 'denied by the user';
    Exit(Refuse(Actor, Asked, Said, NOT_ALLOWED));
  end;
  if Said = '' then
    Said := 'allowed by the user';
  LogDecision(llInfo, Actor, What, Asked, Said);
  if ScriptNow >= 0 then
    for C in Asked do
      if C.Effect = ceLoadDll then
        Actors[ScriptNow].DllsAllowed := True;
  i := RunNow;
  if i >= 0 then
    for C in Asked do
      if (C.Effect in KEY_EFFECTS) and (C.Target <> '') then
        Insert(C, Actors[i].KeysAllowed, MaxInt)
      else if C.Effect = ceScriptSettingsWrite then
        Actors[i].ScriptSettingsAllowed := True;
  P := CallNow;
  if (P <> nil) and P^.Inherit then
    for i := 0 to High(Asked) do
    begin
      SetLength(P^.Granted, Length(P^.Granted) + 1);
      P^.Granted[High(P^.Granted)] := Asked[i];
      P^.Granted[High(P^.Granted)].Target := FullTarget(Asked[i]);
    end;
end;

function Permit(Effect: TCmdEffect; const Target: string): Boolean;
begin
  Result := Decide('', CmdCall(Effect, Target)) = '';
end;

procedure PermitCheck(Effect: TCmdEffect; const Target, Backup, Folder: string);
var
  S: string;
begin
  S := Decide('', CmdCall(Effect, Target, Backup, Folder));
  if S <> '' then
    raise EPermitDenied.Create(S);
end;

procedure PermitStep(const What: string; const Calls: TCmdCalls);
var
  S: string;
begin
  S := Decide(What, Calls);
  if S <> '' then
    raise EPermitDenied.Create(S);
end;

procedure PermitAsUser(AProc: TThreadMethod);
var
  Waiting: TActors;
  WaitingCalls: TPermitCalls;
begin
  if not InMainThread then
    raise EPermit.Create('PermitAsUser outside the main thread');
  Waiting := Actors;
  WaitingCalls := Calls;
  Actors := nil;
  Calls := nil;
  try
    PushActor(akUser);
    AProc();
  finally
    Actors := Waiting;
    Calls := WaitingCalls;
  end;
end;

function PermitAsking: Boolean;
begin
  Result := Asking;
end;

end.
