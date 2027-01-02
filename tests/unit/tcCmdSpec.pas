(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ commands described in text (uCmdSpec), and that every window with commands for
  scripts describes all of them }
unit tcCmdSpec;

{$mode delphi}

interface

uses
  SysUtils, Classes, RegExpr, fpcunit, testregistry, uCmdEffect, uCmdCatalog, uCmdSpec;

type
  TTestCmdSpec = class(TTestCase)
  private
    function Describe(const Effects: string): TCmdInfo;
    procedure Refused(const Effects, Reason: string);
  published
    procedure Effects;
    procedure Rules;
    procedure UnknownIsRefused;
    procedure MissingIsRefused;
    procedure IdsUnique;
    procedure WindowsComplete;
  end;

implementation

function TTestCmdSpec.Describe(const Effects: string): TCmdInfo;
begin
  Result := CmdDescribe(csMenu, 'Test', 'file', 'A test.', Effects);
end;

procedure TTestCmdSpec.Refused(const Effects, Reason: string);
begin
  try
    Describe(Effects);
  except
    on E: ECmdCatalog do
    begin
      AssertTrue(Effects + ': ' + E.Message, Pos(Reason, E.Message) > 0);
      Exit;
    end;
  end;
  Fail('not refused: ' + Effects);
end;

procedure TTestCmdSpec.Effects;
var
  I: TCmdInfo;
begin
  I := Describe(' read-file,ui , write-clipboard? ');
  AssertTrue(I.Always = [ceFileRead, ceUiControl]);
  AssertTrue(I.Possible = [ceClipWrite]);
  AssertEquals(0, Length(I.Rules));
  AssertTrue(I.Category = ccFile);
end;

procedure TTestCmdSpec.Rules;
var
  I: TCmdInfo;

  procedure Check(Index: Integer; Effect: TCmdEffect; Kind: TCmdRuleKind; Param: Integer);
  begin
    AssertTrue(IntToStr(Index), (I.Rules[Index].Effect = Effect) and
      (I.Rules[Index].Kind = Kind) and (I.Rules[Index].Param = Param));
  end;

begin
  I := Describe('read-file=1, write-file?=2, delete-file?13, settings?dialog');
  AssertTrue(I.Always = [ceFileRead]);
  AssertTrue(I.Possible = [ceFileWrite, ceFileDelete, ceSettings]);
  AssertEquals(4, Length(I.Rules));
  Check(0, ceFileRead, crTarget, 1);
  Check(1, ceFileWrite, crTarget, 2);
  Check(2, ceFileDelete, crIfGiven, 13);
  Check(3, ceSettings, crInDialog, 0);
end;

procedure TTestCmdSpec.UnknownIsRefused;
begin
  Refused('compute, fly', 'unknown effect "fly"');
  Refused('Write-File', 'unknown effect');
  Refused('write-file1', 'unknown effect');
  Refused('write-file?x', 'parameter number');
  Refused('write-file?0', 'parameter number');
  Refused('write-file=', 'parameter number');
  Refused('write-file=-1', 'parameter number');
  Refused('compute,,ui', 'unknown effect ""');
  Refused('ui, ui?', 'twice');
end;

procedure TTestCmdSpec.MissingIsRefused;

  procedure Check(const Category, Description, Effects, Reason: string);
  begin
    try
      CmdDescribe(csMenu, 'Test', Category, Description, Effects);
    except
      on E: ECmdCatalog do
      begin
        AssertTrue(E.Message, Pos(Reason, E.Message) > 0);
        Exit;
      end;
    end;
    Fail('not refused: ' + Reason);
  end;

begin
  Check('', 'A test.', 'ui', 'no category');
  Check('foo', 'A test.', 'ui', 'unknown category');
  Check('file', '', 'ui', 'no description');
  Check('file', 'A test.', '', 'no effects');
end;

procedure TTestCmdSpec.IdsUnique;
var
  E, F: TCmdEffect;
  C, D: TCmdCategory;
begin
  for E := Low(E) to High(E) do
    for F := Low(F) to High(F) do
      AssertEquals(CMD_EFFECT_IDS[E], E = F, CMD_EFFECT_IDS[E] = CMD_EFFECT_IDS[F]);
  for C := Low(C) to High(C) do
    for D := Low(D) to High(D) do
      AssertEquals(CMD_CATEGORY_IDS[C], C = D, CMD_CATEGORY_IDS[C] = CMD_CATEGORY_IDS[D]);
end;

{ a unit of a window that calls CmdAddWindow does so for every action of its
  form and for nothing else, with the name of the form }
procedure TTestCmdSpec.WindowsComplete;
var
  F: TSearchRec;
  Pas, Lfm: TStringList;
  R, A: TRegExpr;
  Dir, Window: string;
  Windows, Added, Actions: Integer;
begin
  Dir := ExtractFilePath(ParamStr(0)) + '..\..\src\forms\';
  Windows := 0;
  Pas := TStringList.Create;
  Lfm := TStringList.Create;
  R := TRegExpr.Create('CmdAddWindow\(''(\w+)'', ''(\w+)''');
  A := TRegExpr.Create('object ac\w+: T\w*Action\b');
  try
    AssertEquals(0, FindFirst(Dir + '*.pas', faAnyFile, F));
    repeat
      Pas.LoadFromFile(Dir + F.Name);
      if not R.Exec(Pas.Text) then
        Continue;
      Inc(Windows);
      Window := R.Match[1];
      Lfm.LoadFromFile(Dir + ChangeFileExt(F.Name, '.lfm'));
      AssertTrue(F.Name, Pos('object fm' + Window + ':', Lfm.Text) = 1);
      Added := 0;
      repeat
        AssertEquals(F.Name, Window, R.Match[1]);
        AssertTrue(R.Match[2], Pos('object ac' + R.Match[2] + ': ', Lfm.Text) > 0);
        Inc(Added);
      until not R.ExecNext;
      Actions := 0;
      if A.Exec(Lfm.Text) then
        repeat
          Inc(Actions);
        until not A.ExecNext;
      AssertEquals(F.Name, Actions, Added);
    until FindNext(F) <> 0;
    SysUtils.FindClose(F);
  finally
    A.Free;
    R.Free;
    Lfm.Free;
    Pas.Free;
  end;
  AssertTrue('windows: ' + IntToStr(Windows), Windows >= 3);
end;

initialization
  RegisterTest(TTestCmdSpec);
end.
