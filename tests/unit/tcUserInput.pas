(*
  Tiny Hexer - unit tests: whether the user is doing something just now
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit tcUserInput;

{$mode objfpc}{$H+}

interface

uses
  Windows, Messages, fpcunit, testregistry, uPermit, uUserInput;

type
  TTestUserInput = class(TTestCase)
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure KeyIsInput;
    procedure LoopInsideKeepsIt;
  end;

implementation

const
  WM_TEST = WM_APP + 77;

// as a message loop does it
procedure Take(AMsg: UINT);
var
  M: TMsg;
begin
  PostThreadMessage(GetCurrentThreadId, AMsg, 0, 0);
  while not PeekMessage(M, HWND(-1), AMsg, AMsg, PM_REMOVE) do
    Sleep(1);
end;

// further down on the stack
procedure TakeInside(AMsg: UINT);
var
  Room: array[0..4095] of Byte;
begin
  FillChar(Room, SizeOf(Room), 1);
  Take(AMsg);
  if Room[AMsg and 1023] = 0 then
    Halt(1);
end;

procedure TTestUserInput.SetUp;
begin
  UserInputStart;
  AssertTrue('hook', Assigned(UserInputActive));
end;

procedure TTestUserInput.TearDown;
begin
  UserInputStop;
end;

procedure TTestUserInput.KeyIsInput;
begin
  Take(WM_TEST);
  AssertFalse('something else', UserInputActive());
  Take(WM_KEYDOWN);
  AssertTrue('key', UserInputActive());
  Take(WM_TEST);
  AssertFalse('done with it', UserInputActive());
end;

// a dialog or a long command that a key has started
procedure TTestUserInput.LoopInsideKeepsIt;
begin
  Take(WM_KEYDOWN);
  TakeInside(WM_TEST);
  AssertTrue('still at it', UserInputActive());
  Take(WM_TEST);
  AssertFalse('done with it', UserInputActive());
end;

initialization
  RegisterTest(TTestUserInput);
end.
