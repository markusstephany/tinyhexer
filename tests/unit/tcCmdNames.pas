(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ which command a name means (uCmdNames), and the question for ai tools about
  just this command (uCmdPermit) }
unit tcCmdNames;

{$mode delphi}

interface

uses
  SysUtils, Classes, fpcunit, testregistry, uCmdCatalog, uCmdSpec, uCmdNames,
  uCmdPermit, uCmdEffect, uPermit;

type
  TTestCmdNames = class(TTestCase)
  private
    // actions of entries, never used as what they stand for
    FAction, FAction2: TObject;
    procedure Add(const Name, Effects: string; Action: TObject);
    function Resolve(const Name: string): TCmdRefKind;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure ProgramCommand;
    procedure ItemCommand;
    procedure TakenNames;
    procedure RemovedNameIsFree;
    procedure WindowCommands;
    procedure ItemAsksByEffect;
    procedure FunctionRisk;
  end;

implementation

var
  Asked: string;

function TestAsk(const Actor: TActor; const Text: string; const Calls: TCmdCalls; out Said: string): Boolean;
begin
  Asked := Text;
  Result := True;
end;

// what an ai tool is asked for before the command runs
function CmdAiQuestion(const Name: string; const Args: array of string): string;
begin
  Asked := '';
  PermitAsk := TestAsk;
  PushActor(akAi);
  try
    CmdPermit(Name, Args);
  finally
    PopActor;
    PermitAsk := nil;
  end;
  Result := Asked;
end;

procedure TTestCmdNames.SetUp;
begin
  FAction := TObject.Create;
  FAction2 := TObject.Create;
end;

procedure TTestCmdNames.TearDown;
begin
  CmdItemNames.Remove(FAction);
  CmdItemNames.Remove(FAction2);
  FreeAndNil(FAction);
  FreeAndNil(FAction2);
  AssertEquals('names left', 0, CmdItemNames.Count);
end;

procedure TTestCmdNames.Add(const Name, Effects: string; Action: TObject);
begin
  CmdItemNames.Add(Action, CmdDescribe(csMenu, Name, 'file', 'Only for the test.', Effects));
end;

function TTestCmdNames.Resolve(const Name: string): TCmdRefKind;
begin
  Result := CmdResolve(Name).Kind;
end;

procedure TTestCmdNames.ProgramCommand;
var
  R: TCmdRef;
begin
  R := CmdResolve('FILESAVE');
  AssertTrue(R.Kind = crkProgram);
  AssertEquals('FileSave', R.Name);
  AssertEquals('FileSave', R.Info.Name);
  AssertTrue('unknown', Resolve('NoSuchCommand') = crkUnknown);
  AssertTrue('empty', Resolve('') = crkUnknown);
  AssertTrue('of a module', Resolve('FileImport') = crkProgram);
end;

procedure TTestCmdNames.ItemCommand;
var
  R: TCmdRef;
begin
  // the name of a script file may contain dots
  Add('My.Command', 'ui', FAction);
  R := CmdResolve('MY.command');
  AssertTrue(R.Kind = crkItem);
  AssertSame(FAction, R.Item);
  AssertEquals('My.Command', R.Info.Name);
end;

procedure TTestCmdNames.TakenNames;
begin
  Add('MyCommand', 'ui', FAction);
  AssertFalse('program', CmdItemNames.IsFree('EDITUNDO'));
  AssertFalse('window', CmdItemNames.IsFree('TestWindow.TestSave'));
  AssertFalse('entry', CmdItemNames.IsFree('mycommand'));
  AssertTrue('free', CmdItemNames.IsFree('MyCommand2'));
  try
    Add('EditUndo', 'ui', FAction2);
  except
    on ECmdCatalog do
      Exit;
  end;
  Fail('EditUndo was given away');
end;

procedure TTestCmdNames.RemovedNameIsFree;
begin
  Add('MyCommand', 'ui', FAction);
  Add('MyCommand2', 'ui', FAction2);
  CmdItemNames.Remove(FAction);
  AssertTrue(Resolve('MyCommand') = crkUnknown);
  AssertTrue(Resolve('MyCommand2') = crkItem);
  AssertTrue(CmdItemNames.IsFree('MyCommand'));
end;

// an unknown window is no command, it does not mean the main window
procedure TTestCmdNames.WindowCommands;
var
  R: TCmdRef;
begin
  R := CmdResolve('testwindow.testsave');
  AssertTrue(R.Kind = crkWindow);
  AssertEquals('TestWindow', R.Window);
  AssertEquals('TestSave', R.Name);
  AssertEquals('Command CMD.TestWindow.TestSave: write a file "C:\x"',
    CmdAiQuestion('CMD.TestWindow.TestSave', ['C:\x']));
  AssertTrue(Resolve('TestWindow.EditUndo') = crkUnknown);
  AssertTrue(Resolve('Foo.EditUndo') = crkUnknown);
  AssertTrue(Resolve('TinyHexer1Main.EditUndo') = crkUnknown);
  AssertEquals('Command CMD.Foo.EditUndo', CmdAiQuestion('CMD.Foo.EditUndo', []));
end;

procedure TTestCmdNames.ItemAsksByEffect;
begin
  Add('MyCommand', 'ui, write-file?1', FAction);
  AssertEquals('', CmdAiQuestion('CMD.MyCommand', []));
  AssertEquals('Command CMD.MyCommand: write a file "C:\x"',
    CmdAiQuestion('CMD.MyCommand', ['C:\x']));
  // only possibly to the clipboard: the gate asks when it happens
  Add('MyExport', 'read-editor, write-file?=1, write-clipboard?', FAction2);
  AssertEquals('Command CMD.MyExport: write a file "C:\x"',
    CmdAiQuestion('CMD.MyExport', ['C:\x', '0']));
  AssertEquals('', CmdAiQuestion('CMD.MyExport', []));
  // the clipboard as target is no file
  AssertEquals('', CmdAiQuestion('CMD.MyExport', ['::clipboard', '0']));
  CmdItemNames.Remove(FAction2);
  // always to the clipboard: asked before
  Add('MyCopy', 'read-editor, write-clipboard', FAction2);
  AssertEquals('Command CMD.MyCopy: write to the clipboard', CmdAiQuestion('CMD.MyCopy', []));
end;

procedure TTestCmdNames.FunctionRisk;

  function Question(const Effects: string): string;
  var
    Info: TCmdInfo;
  begin
    Info := CmdDescribe(csFunction, 'F', 'script', 'Test.', Effects);
    Asked := '';
    PermitAsk := TestAsk;
    PushActor(akAi);
    try
      FuncPermit('Function F', Info.Always + Info.Possible);
    finally
      PopActor;
      PermitAsk := nil;
    end;
    Result := Asked;
  end;

begin
  AssertEquals('', Question('compute, ui'));
  AssertEquals('Function F: change the settings', Question('compute, settings'));
  // the gate asks for the file
  AssertEquals('', Question('compute, write-file?'));
end;

initialization
  CmdAddWindow('TestWindow', 'TestSave', 'file', 'Only for the test.', 'write-file=1');
  RegisterTest(TTestCmdNames);
end.
