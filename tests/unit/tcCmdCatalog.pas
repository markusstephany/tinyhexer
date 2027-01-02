(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the command catalog (uCmdCatalog): unique names per name space, complete
  entries only }
unit tcCmdCatalog;

{$mode delphi}

interface

uses
  SysUtils, fpcunit, testregistry, uCmdEffect, uCmdCatalog;

type
  TTestCmdCatalog = class(TTestCase)
  private
    FCat: TCmdCatalog;
    procedure AssertRefused(const Info: TCmdInfo; const Part: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure FindAnyCase;
    procedure NotFound;
    procedure SameNameInOtherSpace;
    procedure DuplicateRefused;
    procedure IncompleteRefused;
    procedure BadNameRefused;
    procedure EffectBothRefused;
    procedure ItemsInOrder;
    procedure BadRulesRefused;
    procedure CallsWithoutRules;
    procedure CallsWithTarget;
    procedure CallsIfGiven;
    procedure CallsInDialog;
  end;

implementation

function Cmd(ASpace: TCmdSpace; const AName: string): TCmdInfo;
begin
  Result.Space := ASpace;
  Result.Name := AName;
  Result.Category := ccFile;
  Result.Description := 'Does something.';
  Result.Always := [ceEditorRead];
  Result.Possible := [ceFileWrite];
  Result.Rules := nil;
end;

function WithRule(const R: TCmdRule): TCmdInfo;
begin
  Result := Cmd(csMenu, 'X');
  SetLength(Result.Rules, 1);
  Result.Rules[0] := R;
end;

// 'read editor data; write a file=C:\x'
function CallText(const Info: TCmdInfo; const Args: array of string): string;
var
  C: TCmdCall;
begin
  Result := '';
  for C in CmdCalls(Info, Args) do
  begin
    if Result <> '' then
      Result := Result + '; ';
    Result := Result + CMD_EFFECT_NAMES[C.Effect];
    if C.Target <> '' then
      Result := Result + '=' + C.Target;
  end;
end;

procedure TTestCmdCatalog.SetUp;
begin
  FCat := TCmdCatalog.Create;
end;

procedure TTestCmdCatalog.TearDown;
begin
  FreeAndNil(FCat);
end;

procedure TTestCmdCatalog.AssertRefused(const Info: TCmdInfo; const Part: string);
var
  Msg: string;
  n: Integer;
begin
  Msg := '';
  n := FCat.Count;
  try
    FCat.Add(Info);
  except
    on E: ECmdCatalog do
      Msg := E.Message;
  end;
  AssertTrue('refused with "' + Part + '": ' + Msg, Pos(Part, Msg) > 0);
  AssertEquals('catalog unchanged', n, FCat.Count);
end;

procedure TTestCmdCatalog.FindAnyCase;
var
  Info: TCmdInfo;
begin
  FCat.Add(Cmd(csMenu, 'FileStatistics'));
  AssertTrue(FCat.Find(csMenu, 'FILESTATISTICS', Info));
  AssertEquals('FileStatistics', Info.Name);
  AssertTrue('always', Info.Always = [ceEditorRead]);
  AssertTrue('possible', Info.Possible = [ceFileWrite]);
end;

procedure TTestCmdCatalog.NotFound;
var
  Info: TCmdInfo;
begin
  AssertFalse('empty catalog', FCat.Find(csMenu, 'FileOpen', Info));
  FCat.Add(Cmd(csMenu, 'FileOpen'));
  AssertFalse('other space', FCat.Find(csScript, 'FileOpen', Info));
  AssertFalse('part of the name', FCat.Find(csMenu, 'FileOpe', Info));
  AssertEquals('nothing returned', '', Info.Name);
end;

procedure TTestCmdCatalog.SameNameInOtherSpace;
begin
  FCat.Add(Cmd(csScript, 'FileOpen'));
  FCat.Add(Cmd(csFunction, 'FileOpen'));
  FCat.Add(Cmd(csMenu, 'FileOpen'));
  AssertEquals(3, FCat.Count);
end;

procedure TTestCmdCatalog.DuplicateRefused;
begin
  FCat.Add(Cmd(csMenu, 'FileOpen'));
  AssertRefused(Cmd(csMenu, 'FILEOPEN'), 'already used');
end;

procedure TTestCmdCatalog.IncompleteRefused;
var
  Info: TCmdInfo;
begin
  Info := Cmd(csMenu, 'X');
  Info.Category := ccNone;
  AssertRefused(Info, 'no category');
  Info := Cmd(csMenu, 'X');
  Info.Description := '  ';
  AssertRefused(Info, 'no description');
  Info := Cmd(csMenu, 'X');
  Info.Always := [];
  Info.Possible := [];
  AssertRefused(Info, 'no effects');
  // a command without other effects says so
  Info.Always := [ceCompute];
  FCat.Add(Info);
  AssertEquals(1, FCat.Count);
end;

procedure TTestCmdCatalog.BadNameRefused;
begin
  AssertRefused(Cmd(csMenu, ''), 'no name');
  AssertRefused(Cmd(csMenu, 'File Open'), 'blank or control character');
  AssertRefused(Cmd(csMenu, 'FileOpen'#10), 'blank or control character');
end;

procedure TTestCmdCatalog.EffectBothRefused;
var
  Info: TCmdInfo;
begin
  Info := Cmd(csMenu, 'X');
  Info.Possible := Info.Always;
  AssertRefused(Info, 'both certain and possible');
end;

procedure TTestCmdCatalog.ItemsInOrder;
var
  Raised: Boolean;
begin
  FCat.Add(Cmd(csMenu, 'B'));
  FCat.Add(Cmd(csMenu, 'A'));
  AssertEquals('B', FCat.Item(0).Name);
  AssertEquals('A', FCat.Item(1).Name);
  Raised := False;
  try
    FCat.Item(2);
  except
    on ECmdCatalog do
      Raised := True;
  end;
  AssertTrue('out of range', Raised);
end;

procedure TTestCmdCatalog.BadRulesRefused;
var
  Info: TCmdInfo;
begin
  AssertRefused(WithRule(CmdTarget(ceClipRead, 1)), 'it does not have');
  AssertRefused(WithRule(CmdIfGiven(ceEditorRead, 1)), 'condition for a certain effect');
  AssertRefused(WithRule(CmdInDialog(ceEditorRead)), 'condition for a certain effect');
  AssertRefused(WithRule(CmdTarget(ceFileWrite, 0)), 'wrong parameter number');
  Info := WithRule(CmdTarget(ceFileWrite, 1));
  SetLength(Info.Rules, 2);
  Info.Rules[1] := CmdIfGiven(ceFileWrite, 2);
  AssertRefused(Info, 'two rules');
end;

// an effect that is only possible counts, as long as no rule says when
procedure TTestCmdCatalog.CallsWithoutRules;
begin
  AssertEquals('read editor data; write a file', CallText(Cmd(csMenu, 'X'), []));
  AssertEquals('read editor data; write a file', CallText(Cmd(csMenu, 'X'), ['a']));
end;

procedure TTestCmdCatalog.CallsWithTarget;
var
  Info: TCmdInfo;
begin
  Info := WithRule(CmdTarget(ceFileWrite, 2));
  AssertEquals('given', 'read editor data; write a file=b', CallText(Info, ['a', 'b']));
  AssertEquals('missing', 'read editor data; write a file', CallText(Info, ['a']));
  AssertEquals('empty', 'read editor data; write a file', CallText(Info, ['a', '']));
  AssertEquals('lines', 'read editor data; write a file=b; write a file=c',
    CallText(Info, ['a', 'b'#13#10' c '#10]));
end;

procedure TTestCmdCatalog.CallsIfGiven;
var
  Info: TCmdInfo;
begin
  Info := WithRule(CmdIfGiven(ceFileWrite, 1));
  AssertEquals('given', 'read editor data; write a file=a', CallText(Info, ['a']));
  AssertEquals('missing', 'read editor data', CallText(Info, []));
  // given but empty: the command decides, so it counts
  AssertEquals('empty', 'read editor data; write a file', CallText(Info, ['']));
end;

procedure TTestCmdCatalog.CallsInDialog;
begin
  AssertEquals('read editor data', CallText(WithRule(CmdInDialog(ceFileWrite)), ['a']));
end;

initialization
  RegisterTest(TTestCmdCatalog);
end.
