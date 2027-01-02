(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
{ the folders that ai tools may read without a question }
unit tcSafeFolders;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, uCmdEffect, uCmdCatalog, uPermit, uSafeFolders;

type
  TTestSafeFolders = class(TTestCase)
  private
    FDir: string;
    FLink: Boolean;
    function Reads(const AName: string): TPermitAnswer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure EmptyListAsks;
    procedure InsideAllowed;
    procedure OnlyReading;
    procedure OutsideAsks;
    procedure DenyIsForTheRest;
    procedure JunctionAsks;
    procedure NetworkStaysDenied;
    procedure WithoutUser;
  end;

implementation

uses
  uConsoleExec, uPermitRules;

procedure TTestSafeFolders.SetUp;
begin
  FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'th_safe_' + IntToStr(GetProcessID) + '\';
  ForceDirectories(FDir + 'safe\sub');
  ForceDirectories(FDir + 'safe2');
  FLink := False;
  SetSafeFolders('');
  PushActor(akAi);
end;

procedure TTestSafeFolders.TearDown;
begin
  PopActor;
  SetSafeFolders('');
  // the junction first, without what it leads to
  if FLink then
    RemoveDir(FDir + 'safe\link');
  RemoveDir(FDir + 'safe\sub');
  RemoveDir(FDir + 'safe');
  RemoveDir(FDir + 'safe2');
  RemoveDir(FDir);
end;

function TTestSafeFolders.Reads(const AName: string): TPermitAnswer;
begin
  Result := PermitAnswer(CmdCall(ceFileRead, AName)[0]);
end;

procedure TTestSafeFolders.EmptyListAsks;
begin
  AssertTrue(Reads(FDir + 'safe\a.bin') = paAsk);
  SetSafeFolders(LineEnding + '  ' + LineEnding);
  AssertTrue('empty lines', Reads(FDir + 'safe\a.bin') = paAsk);
end;

procedure TTestSafeFolders.InsideAllowed;
begin
  SetSafeFolders('C:\th_none' + LineEnding + FDir + 'safe');
  AssertTrue('file', Reads(FDir + 'safe\a.bin') = paAllow);
  AssertTrue('below', Reads(FDir + 'safe\sub\a.bin') = paAllow);
  AssertTrue('case, slashes', Reads(StringReplace(UpperCase(FDir) + 'SAFE\A.BIN', '\', '/',
    [rfReplaceAll])) = paAllow);
end;

procedure TTestSafeFolders.OnlyReading;
begin
  SetSafeFolders(FDir + 'safe');
  AssertTrue('write', PermitAnswer(CmdCall(ceFileWrite, FDir + 'safe\a.bin')[0]) = paAsk);
  AssertTrue('delete', PermitAnswer(CmdCall(ceFileDelete, FDir + 'safe\a.bin')[0]) = paAsk);
  AssertTrue('drive', PermitAnswer(CmdCall(ceDriveRead, FDir + 'safe\a.bin')[0]) = paAsk);
end;

procedure TTestSafeFolders.OutsideAsks;
begin
  SetSafeFolders(FDir + 'safe');
  AssertTrue('longer name', Reads(FDir + 'safe2\a.bin') = paAsk);
  AssertTrue('up', Reads(FDir + 'safe\..\a.bin') = paAsk);
  AssertTrue('no name', Reads('') = paAsk);
  AssertTrue('not normalized', Reads('\\?\' + FDir + 'safe\..\a.bin') = paAsk);
end;

// the folders are exceptions from the table, also from "Deny"
procedure TTestSafeFolders.DenyIsForTheRest;
var
  O: TPermitOptions;
begin
  O := Default(TPermitOptions);
  O.Rules[raAi] := 'readfiles=deny';
  O.Folders := FDir + 'safe';
  SetPermitOptions(O);
  try
    AssertTrue('inside', Reads(FDir + 'safe\a.bin') = paAllow);
    AssertTrue('outside', Reads(FDir + 'safe2\a.bin') = paDeny);
  finally
    SetPermitOptions(Default(TPermitOptions));
  end;
end;

procedure TTestSafeFolders.JunctionAsks;
var
  S: string;
begin
  S := '';
  ExecConsoleApp(GetEnvironmentVariable('ComSpec'), '/c mklink /J "' + FDir + 'safe\link" "' +
    FDir + 'safe2"', nil, S);
  FLink := DirectoryExists(FDir + 'safe\link');
  AssertTrue('junction made: ' + S, FLink);
  SetSafeFolders(FDir + 'safe');
  AssertTrue('through it', Reads(FDir + 'safe\link\a.bin') = paAsk);
  AssertTrue('beside it', Reads(FDir + 'safe\a.bin') = paAllow);
  // the user has chosen the junction itself
  SetSafeFolders(FDir + 'safe\link');
  AssertTrue('as the folder', Reads(FDir + 'safe\link\a.bin') = paAllow);
end;

procedure TTestSafeFolders.NetworkStaysDenied;
begin
  SetSafeFolders('\\server\share');
  AssertTrue(Reads('\\server\share\a.bin') = paDeny);
end;

procedure TTestSafeFolders.WithoutUser;
begin
  SetSafeFolders(FDir + 'safe');
  PushActor(akAi, [rfNoUser]);
  try
    AssertTrue('inside', Reads(FDir + 'safe\a.bin') = paAllow);
    AssertTrue('outside', Reads(FDir + 'safe2\a.bin') = paDeny);
  finally
    PopActor;
  end;
end;

initialization
  RegisterTest(TTestSafeFolders);

end.
