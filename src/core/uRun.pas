(*
  Tiny Hexer - runs of scripts, and whether the program is busy
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  everything that runs script code does it between RunBegin and RunEnd: they
  say who acts (uPermit) and that the program is busy. a call into a script
  that has ended (a link or a form it left) is a run of its own, with the
  actors of the script (RunAgainBegin).

    Depth := RunBegin(akOwnScript, FileName);
    try ... finally RunEnd(Depth) end;
*)
unit uRun;

{$mode objfpc}{$H+}

interface

uses
  uCmdEffect, uPermit;

var
  // /BATCH: nobody is there to answer
  RunNoUser: Boolean = False;
  // the program is not busy any more
  OnBusyEnded: procedure of object = nil;
  // the outermost run (uRunLock)
  OnRunStarted: procedure of object = nil;
  OnRunEnded: procedure of object = nil;
  OnRunStep: procedure of object = nil;
  // the user wants the run to end; reset with the end of the outermost one
  RunCancelled: Boolean = False;
  // a step of the run was told so; also with the ESC key
  RunInterrupted: Boolean = False;
  // the script and line where it stopped, for a message; '' if not known
  RunInterruptedAt: string = '';

function RunBegin(AKind: TActorKind; const AName: string): Integer;
function RunAgainBegin(const AActors: TActors): Integer;
procedure RunEnd(ADepth: Integer);
// everything that can be cancelled comes by here from time to time
procedure RunStep;

{ also a system dialog makes the program busy: other instances, ai tools and
  reloading of files have to wait. nests }
procedure BusyBegin;
procedure BusyEnd;
function ProgramBusy: Boolean;
// a script or an ai tool runs
function RunActive: Boolean;

implementation

var
  Busy: Integer = 0;
  Runs: Integer = 0;

function RunFlags: TRunFlags;
begin
  Result := [];
  if RunNoUser then
    Include(Result, rfNoUser);
end;

procedure Enter;
begin
  BusyBegin;
  Inc(Runs);
  if (Runs = 1) and Assigned(OnRunStarted) then
    OnRunStarted;
end;

procedure RunStep;
begin
  if (Runs > 0) and Assigned(OnRunStep) then
    OnRunStep;
end;

function RunBegin(AKind: TActorKind; const AName: string): Integer;
begin
  Result := ActorDepth;
  PushActor(AKind, RunFlags, AName);
  Enter;
end;

function RunAgainBegin(const AActors: TActors): Integer;
var
  i: Integer;
begin
  Result := ActorDepth;
  for i := 0 to High(AActors) do
  begin
    PushActor(AActors[i].Kind, AActors[i].Flags + RunFlags, AActors[i].Name);
    SetActorConnection(AActors[i].Connection);
  end;
  Enter;
end;

procedure RunEnd(ADepth: Integer);
begin
  PopActors(ADepth);
  Dec(Runs);
  if Runs = 0 then
  begin
    RunCancelled := False;
    RunInterrupted := False;
    RunInterruptedAt := '';
    if Assigned(OnRunEnded) then
      OnRunEnded;
  end;
  BusyEnd;
end;

procedure BusyBegin;
begin
  Inc(Busy);
end;

procedure BusyEnd;
begin
  if Busy > 0 then
    Dec(Busy);
  if (Busy = 0) and Assigned(OnBusyEnded) then
    OnBusyEnded;
end;

function ProgramBusy: Boolean;
begin
  Result := Busy > 0;
end;

function RunActive: Boolean;
begin
  Result := Runs > 0;
end;

end.
