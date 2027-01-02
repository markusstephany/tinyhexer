(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ runs of scripts (uRun): who acts meanwhile, and the busy state }
unit tcRun;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, uCmdEffect, uPermit, uRun, uScript;

type
  TTestRun = class(TTestCase)
  private
    FEnded: Integer;
    procedure Ended;
  protected
    procedure TearDown; override;
  published
    procedure ActorAndBusy;
    procedure EndAfterException;
    procedure EndCleansUp;
    procedure BusyNests;
    procedure BatchHasNoUser;
    procedure ScriptKeepsItsActors;
    procedure AiStaysInARunOfItsOwn;
  end;

implementation

procedure TTestRun.TearDown;
begin
  RunNoUser := False;
  OnBusyEnded := nil;
  AssertEquals('stack', 0, ActorDepth);
  AssertFalse('busy', ProgramBusy);
end;

procedure TTestRun.Ended;
begin
  Inc(FEnded);
end;

procedure TTestRun.ActorAndBusy;
var
  D: Integer;
begin
  D := RunBegin(akForeignScript, 'x.ths');
  AssertTrue('kind', CurrentActor.Kind = akForeignScript);
  AssertEquals('x.ths', CurrentActor.Name);
  AssertTrue('busy', ProgramBusy);
  RunEnd(D);
  AssertTrue('nobody is the user', CurrentActor.Kind = akUser);
end;

procedure TTestRun.EndAfterException;
var
  D: Integer;
begin
  try
    D := RunBegin(akOwnScript, 'a');
    try
      raise Exception.Create('x');
    finally
      RunEnd(D);
    end;
  except
  end;
  AssertEquals(0, ActorDepth);
end;

// also what somebody inside forgot
procedure TTestRun.EndCleansUp;
var
  D: Integer;
begin
  D := RunBegin(akOwnScript, 'a');
  PushActor(akModule);
  RunEnd(D);
  AssertEquals(0, ActorDepth);
end;

procedure TTestRun.BusyNests;
var
  D: Integer;
begin
  OnBusyEnded := Ended;
  FEnded := 0;
  D := RunBegin(akOwnScript, 'a');
  BusyBegin;
  BusyEnd;
  AssertTrue('still busy', ProgramBusy);
  AssertEquals('not told yet', 0, FEnded);
  RunEnd(D);
  AssertEquals('told once', 1, FEnded);
end;

procedure TTestRun.BatchHasNoUser;
var
  D: Integer;
begin
  RunNoUser := True;
  D := RunBegin(akOwnScript, 'a');
  AssertTrue(rfNoUser in CurrentActor.Flags);
  RunEnd(D);
end;

// a form or a link of a script that has ended calls into it
procedure TTestRun.ScriptKeepsItsActors;
var
  S: TScript;
  D: Integer;
begin
  S := TScript.Create;
  try
    S.LoadFromString('option globalvars, 1'#13#10'end'#13#10'@@l'#13#10'end', 'unittest');
    D := RunBegin(akForeignScript, 'f.ths');
    S.Run;
    RunEnd(D);
    AssertEquals('one actor', 1, Length(S.Actors));
    AssertTrue('the same one', HasActor(S.Actors, akForeignScript));
    S.InjectCall('l');
    AssertEquals('gone again', 0, ActorDepth);
  finally
    S.Free;
  end;
end;

// what a script of an ai tool starts later is still the ai
procedure TTestRun.AiStaysInARunOfItsOwn;
var
  D: Integer;
  A: TActors;
begin
  D := RunBegin(akAi, 'run_script');
  PushActor(akOwnScript, [], 'inner');
  A := CurrentActors;
  RunEnd(D);
  D := RunAgainBegin(A);
  AssertTrue('ai', ActorActs(akAi));
  AssertEquals('inner', CurrentActor.Name);
  RunEnd(D);
end;

initialization
  RegisterTest(TTestRun);
end.
