(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ no input to the program while a script or an ai tool runs (uRunLock) }
unit tcRunLock;

{$mode delphi}

interface

uses
  Windows, Messages, SysUtils, Classes, Controls, Forms, StdCtrls, fpcunit, testregistry,
  uCmdEffect, uRun, uRunLock, uScript, uUtils;

type
  TTestRunLock = class(TTestCase)
  private
    FKeys: string;
    FSteps: Integer;
    FCloses: Integer;
    procedure CountClose(Sender: TObject; var CanClose: Boolean);
    procedure Step;
    procedure KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  published
    procedure OnlyLockedWindows;
    procedure ReleaseBelongsToThePress;
    procedure TaskBar;
    procedure WindowsOfTheProgram;
    procedure ClosedDuringTheRun;
    procedure WaitingInput;
    procedure CancelEndsTheScript;
  end;

implementation

procedure TTestRunLock.OnlyLockedWindows;
var
  F: TInputFilter;
begin
  F.Clear;
  F.Lock(1);
  AssertTrue('key', F.Drops(1, WM_KEYDOWN, VK_F5));
  AssertTrue('click of a screen reader', F.Drops(1, BM_CLICK, 0));
  AssertTrue('wheel', F.Drops(1, WM_MOUSEWHEEL, 0));
  AssertTrue('click', F.Drops(1, WM_LBUTTONDOWN, 0));
  AssertTrue('click on the frame', F.Drops(1, WM_NCLBUTTONDOWN, 0));
  AssertFalse('paint', F.Drops(1, WM_PAINT, 0));
  AssertFalse('move', F.Drops(1, WM_MOUSEMOVE, 0));
  AssertFalse('timer', F.Drops(1, WM_TIMER, 0));
  AssertFalse('window of the script', F.Drops(2, WM_KEYDOWN, VK_F5));
  F.Clear;
  AssertFalse('after the run', F.Drops(1, WM_KEYDOWN, VK_F5));
end;

// a release without its press would open the context menu; one whose press
// came before the run must arrive, or the control stays pressed
procedure TTestRunLock.ReleaseBelongsToThePress;
var
  F: TInputFilter;
begin
  F.Clear;
  F.Lock(1);
  AssertFalse('pressed before', F.Drops(1, WM_LBUTTONUP, 0));
  F.Drops(1, WM_RBUTTONDOWN, 0);
  AssertFalse('other button', F.Drops(1, WM_LBUTTONUP, 0));
  AssertTrue('release', F.Drops(1, WM_RBUTTONUP, 0));
  AssertFalse('only once', F.Drops(1, WM_RBUTTONUP, 0));
  F.Drops(1, WM_KEYDOWN, VK_APPS);
  AssertFalse('other key', F.Drops(1, WM_KEYUP, VK_F5));
  AssertTrue('key', F.Drops(1, WM_KEYUP, VK_APPS));
end;

procedure TTestRunLock.TaskBar;
var
  F: TInputFilter;
begin
  F.Clear;
  F.Lock(1);
  AssertTrue('close', F.Drops(1, WM_SYSCOMMAND, SC_CLOSE));
  AssertFalse('minimize', F.Drops(1, WM_SYSCOMMAND, SC_MINIMIZE));
  AssertFalse('restore', F.Drops(1, WM_SYSCOMMAND, SC_RESTORE));
end;

procedure TTestRunLock.KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  FKeys := FKeys + Char(Key);
end;

// with real windows, outside of the screen
procedure TTestRunLock.WindowsOfTheProgram;
var
  F, F2: TForm;
  D: Integer;

  function NewForm: TForm;
  begin
    Result := TForm.CreateNew(nil);
    Result.Position := poDesigned;
    Result.SetBounds(-5000, -5000, 100, 100);
    Result.KeyPreview := True;
    Result.OnKeyDown := KeyDown;
    ShowWindow(Result.Handle, SW_SHOWNOACTIVATE);
  end;

  procedure Press(AForm: TForm; Key: Char);
  begin
    PostMessage(AForm.Handle, WM_KEYDOWN, Ord(Key), 0);
    Application.ProcessMessages;
  end;

begin
  InstallRunLock;
  FKeys := '';
  F := NewForm;
  F2 := nil;
  try
    Press(F, 'A');
    D := RunBegin(akOwnScript, 'x');
    try
      Press(F, 'B');
      F2 := NewForm;
      Press(F2, 'C');
    finally
      RunEnd(D);
    end;
    Press(F, 'D');
    AssertEquals('ACD', FKeys);
  finally
    F2.Free;
    F.Free;
  end;
end;

procedure TTestRunLock.CountClose(Sender: TObject; var CanClose: Boolean);
begin
  Inc(FCloses);
  CanClose := False;
end;

// the x of the frame and "Close" of the task bar: once, after the run
procedure TTestRunLock.ClosedDuringTheRun;
var
  F: TForm;

  procedure Run(AMessage: UINT; AParam: WPARAM; ATime, AExpected: Integer);
  var
    D: Integer;
  begin
    FCloses := 0;
    D := RunBegin(akOwnScript, 'x');
    try
      PostMessage(F.Handle, AMessage, AParam, 0);
      PostMessage(F.Handle, AMessage, AParam, 0);
      if ATime > 0 then
        Sleep(ATime)
      else
        Application.ProcessMessages;
      AssertEquals('not during the run', 0, FCloses);
    finally
      RunEnd(D);
    end;
    Application.ProcessMessages;
    AssertEquals(Format('message %x, %d ms', [AMessage, ATime]), AExpected, FCloses);
  end;

begin
  InstallRunLock;
  F := TForm.CreateNew(nil);
  try
    F.Position := poDesigned;
    F.SetBounds(-5000, -5000, 100, 100);
    F.OnCloseQuery := CountClose;
    ShowWindow(F.Handle, SW_SHOWNOACTIVATE);
    Run(WM_NCLBUTTONDOWN, HTCLOSE, 0, 1);
    Run(WM_SYSCOMMAND, SC_CLOSE, 0, 1);
    // a long run that does not look at its messages
    Run(WM_NCLBUTTONDOWN, HTCLOSE, 550, 1);
    Run(WM_NCLBUTTONDOWN, HTMAXBUTTON, 0, 0);
  finally
    F.Free;
  end;
end;

// a tool window with the focus in a control of its own; the run does not look
// at its messages. after a long one the keys are dropped, after a short one
// they are typed ahead
procedure TTestRunLock.WaitingInput;
var
  F: TForm;
  E: TEdit;

  procedure Run(ATime: Integer);
  var
    D: Integer;
  begin
    D := RunBegin(akOwnScript, 'x');
    try
      PostMessage(E.Handle, WM_CHAR, Ord('b'), 0);
      Sleep(ATime);
    finally
      RunEnd(D);
    end;
    Application.ProcessMessages;
  end;

begin
  InstallRunLock;
  F := TForm.CreateNew(nil);
  try
    F.Position := poDesigned;
    F.SetBounds(-5000, -5000, 100, 100);
    E := TEdit.Create(F);
    E.Parent := F;
    E.HandleNeeded;
    ShowWindow(F.Handle, SW_SHOWNOACTIVATE);
    Run(550);
    AssertEquals('long', '', E.Text);
    Run(0);
    AssertEquals('short', 'b', E.Text);
  finally
    F.Free;
  end;
end;

procedure TTestRunLock.Step;
begin
  Inc(FSteps);
  if FSteps = 100 then
    RunCancelled := True;
end;

// not before the loop but in it: a short one was never asked
procedure TTestRunLock.CancelEndsTheScript;
var
  S: TScript;
  D: Integer;
  Seen: Boolean;
  Old: procedure of object;
begin
  S := TScript.Create;
  try
    S.LoadFromString('var a dword'#13#10'while 1 == 1'#13#10'a = a + 1'#13#10'endwhile'#13#10'end', 'unittest');
    D := RunBegin(akOwnScript, 'x');
    try
      Old := OnRunStep;
      FSteps := 0;
      OnRunStep := Step;
      try
        S.Run;
      finally
        OnRunStep := Old;
      end;
      Seen := RunInterrupted;
    finally
      RunEnd(D);
    end;
  finally
    S.Free;
  end;
  AssertTrue('for the ai tool', Seen);
  AssertFalse('not for the next one', IsEscOrMenuPressed);
end;

initialization
  RegisterTest(TTestRunLock);
end.
